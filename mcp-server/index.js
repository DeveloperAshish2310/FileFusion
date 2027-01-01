#!/usr/bin/env node
/**
 * FileFusion MCP Server
 * ---------------------
 * A thin, stateless bridge between the Model Context Protocol (stdio) and the
 * FileFusion REST API v1 (routes/api.php). Every tool maps to exactly one REST
 * endpoint and authenticates with the user's Personal Access Token, so all of
 * FileFusion's own guarantees still apply server-side: token ability scopes,
 * canUseApi() admin approval, encrypted resource IDs, quota checks, and
 * just-in-time vault decryption.
 *
 * Environment:
 *   FILEFUSION_URL        Base URL of the FileFusion install, e.g. https://files.example.com
 *                         (FILEFUSION_BASE_URL is accepted too; a trailing /api/v1 is optional)
 *   FILEFUSION_API_TOKEN  Personal Access Token (ff_live_...) from Settings -> API Tokens
 *   FILEFUSION_TIMEOUT_MS Optional request timeout (default 60000)
 */
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";
import { readFile, writeFile, stat } from "node:fs/promises";
import path from "node:path";

const VERSION = "1.0.0";

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------
const RAW_URL = (process.env.FILEFUSION_URL || process.env.FILEFUSION_BASE_URL || "").trim();
const TOKEN = (process.env.FILEFUSION_API_TOKEN || "").trim();
const TIMEOUT_MS = Number(process.env.FILEFUSION_TIMEOUT_MS) || 60000;

function apiBase(raw) {
  if (!raw) return "";
  let u = raw.replace(/\/+$/, "");
  if (!/\/api\/v1$/i.test(u)) u += "/api/v1";
  return u;
}
const API_BASE = apiBase(RAW_URL);

// ---------------------------------------------------------------------------
// HTTP helpers
// ---------------------------------------------------------------------------
class FileFusionError extends Error {}

function configError() {
  const missing = [];
  if (!API_BASE) missing.push("FILEFUSION_URL");
  if (!TOKEN) missing.push("FILEFUSION_API_TOKEN");
  return missing.length
    ? `FileFusion MCP server is not configured: missing ${missing.join(" and ")}. ` +
        `Set them in the "env" block of your MCP client config. Create a token in FileFusion under Settings -> API Tokens.`
    : null;
}

function buildUrl(p, query) {
  const url = new URL(API_BASE + p);
  if (query) {
    for (const [k, v] of Object.entries(query)) {
      if (v === undefined || v === null || v === "") continue;
      url.searchParams.set(k, typeof v === "boolean" ? (v ? "1" : "0") : String(v));
    }
  }
  return url;
}

const STATUS_HINTS = {
  401: "The API token is missing, invalid or expired. Generate a new one in FileFusion Settings -> API Tokens.",
  403: "Forbidden: API access may be disabled for this account by an admin, or the token lacks the required scope.",
  404: "Not found, or the resource belongs to another user.",
  413: "Payload too large: storage quota reached or the file exceeds the server limit.",
  422: "Validation failed.",
  429: "Rate limited. Wait a moment and retry.",
};

async function request(method, p, { query, json, form, raw = false } = {}) {
  const cfg = configError();
  if (cfg) throw new FileFusionError(cfg);

  const headers = {
    Authorization: `Bearer ${TOKEN}`,
    Accept: "application/json",
    "User-Agent": `filefusion-mcp-server/${VERSION}`,
  };
  let body;
  if (json !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(stripUndefined(json));
  } else if (form) {
    body = form; // fetch sets the multipart boundary itself
  }

  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), TIMEOUT_MS);
  let res;
  try {
    res = await fetch(buildUrl(p, query), { method, headers, body, signal: ctrl.signal, redirect: "follow" });
  } catch (e) {
    const why = e.name === "AbortError" ? `timed out after ${TIMEOUT_MS}ms` : e.message;
    throw new FileFusionError(`Could not reach FileFusion at ${API_BASE} (${why}).`);
  } finally {
    clearTimeout(timer);
  }

  if (raw && res.ok) return res;

  const text = await res.text();
  let data;
  try {
    data = text ? JSON.parse(text) : {};
  } catch {
    data = { raw: text.slice(0, 2000) };
  }

  if (!res.ok) {
    let msg = (data && data.message) || `HTTP ${res.status}`;
    if (data && data.errors) {
      msg += " " + Object.entries(data.errors).map(([f, errs]) => `${f}: ${[].concat(errs).join(", ")}`).join("; ");
    }
    const hint = STATUS_HINTS[res.status];
    throw new FileFusionError(`FileFusion API ${method} ${p} failed (${res.status}): ${msg}${hint && !msg.includes(hint) ? ` - ${hint}` : ""}`);
  }
  return data;
}

function stripUndefined(obj) {
  return Object.fromEntries(Object.entries(obj).filter(([, v]) => v !== undefined));
}

function ok(data) {
  return { content: [{ type: "text", text: typeof data === "string" ? data : JSON.stringify(data, null, 2) }] };
}

function fail(err) {
  return { isError: true, content: [{ type: "text", text: err instanceof Error ? err.message : String(err) }] };
}

/** Wrap a handler so API errors become tool errors the model can read and act on. */
const run = (fn) => async (args) => {
  try {
    return ok(await fn(args ?? {}));
  } catch (e) {
    return fail(e);
  }
};

const enc = encodeURIComponent;

// ---------------------------------------------------------------------------
// Shared schema fragments
// ---------------------------------------------------------------------------
const id = (what) => z.string().min(1).describe(`Encrypted ${what} ID as returned by FileFusion list/create calls`);
const page = z.number().int().min(1).optional().describe("Page number (default 1)");
const perPage = z.number().int().min(1).max(100).optional().describe("Items per page (max 100)");
const search = z.string().optional().describe("Case-insensitive search text");
const includeHidden = z.boolean().optional().describe("Also include items stored in the private vault (hidden)");
const onlyHidden = z.boolean().optional().describe("Return ONLY private-vault (hidden) items");
const force = z.boolean().optional().describe("true = permanently delete; false/omitted = move to trash");

const RO = { readOnlyHint: true, openWorldHint: true };
const WRITE = { readOnlyHint: false, destructiveHint: false, openWorldHint: true };
const UPDATE = { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: true };
const DELETE = { readOnlyHint: false, destructiveHint: true, openWorldHint: true };

// ---------------------------------------------------------------------------
// Server & tools
// ---------------------------------------------------------------------------
const server = new McpServer(
  { name: "filefusion", version: VERSION },
  {
    instructions:
      "Tools for the user's FileFusion account: encrypted files, bookmarks (links), password vault, categories, " +
      "shares and to-dos. Resource IDs are opaque encrypted strings - always take them from a list/get result, never invent them. " +
      "Private-vault ('hidden') items are excluded from lists unless include_hidden/only_hidden is set. " +
      "Vault list results are masked; only call vault_reveal_password when the user explicitly asks to see a specific password, " +
      "and never repeat revealed secrets beyond what the user asked for. Call whoami first to see which scopes the token has.",
  }
);

function tool(name, title, description, inputSchema, annotations, handler) {
  server.registerTool(name, { title, description, inputSchema, annotations: { title, ...annotations } }, run(handler));
}

// ---- Identity -------------------------------------------------------------
tool("whoami", "Who am I", "Get the authenticated FileFusion user, account role, and the scopes granted to this API token.", {}, RO,
  () => request("GET", "/auth/me"));

// ---- Files ----------------------------------------------------------------
tool("files_list", "List files",
  "List the user's encrypted files with name, size, type and dates.",
  { search, type: z.string().optional().describe("Filter by file extension/type, e.g. pdf, png"), include_hidden: includeHidden, only_hidden: onlyHidden, page, per_page: perPage },
  RO, (a) => request("GET", "/files", { query: a }));

tool("files_get", "Get file metadata", "Get metadata for one file.", { id: id("file") }, RO,
  ({ id }) => request("GET", `/files/${enc(id)}/metadata`));

tool("files_upload", "Upload file",
  "Upload a file from the local machine running this MCP server. FileFusion envelope-encrypts it at rest (AES-256-GCM).",
  {
    local_path: z.string().min(1).describe("Absolute path of the local file to upload"),
    filename: z.string().optional().describe("Name to store it under (defaults to the local file name)"),
    is_hidden: z.boolean().optional().describe("Store in the private vault"),
  },
  WRITE, async ({ local_path, filename, is_hidden }) => {
    const abs = path.resolve(local_path);
    const info = await stat(abs).catch(() => null);
    if (!info || !info.isFile()) throw new FileFusionError(`Local file not found: ${abs}`);
    if (info.size > 500 * 1024 * 1024) throw new FileFusionError("File exceeds FileFusion's 500 MB per-file API limit.");
    const form = new FormData();
    form.append("file", new Blob([await readFile(abs)]), filename || path.basename(abs));
    if (is_hidden !== undefined) form.append("is_hidden", is_hidden ? "1" : "0");
    return request("POST", "/files/upload", { form });
  });

tool("files_download", "Download file",
  "Download and decrypt a file, saving it to a path on the machine running this MCP server.",
  {
    id: id("file"),
    save_to: z.string().min(1).describe("Absolute destination path. If it is an existing directory, the server's filename is used."),
    overwrite: z.boolean().optional().describe("Overwrite if the destination file exists (default false)"),
  },
  WRITE, async ({ id, save_to, overwrite }) => {
    const res = await request("GET", `/files/${enc(id)}/download`, { raw: true });
    let dest = path.resolve(save_to);
    const destInfo = await stat(dest).catch(() => null);
    if (destInfo && destInfo.isDirectory()) {
      const cd = res.headers.get("content-disposition") || "";
      const m = cd.match(/filename\*=UTF-8''([^;]+)/i) || cd.match(/filename="?([^";]+)"?/i);
      const name = m ? path.basename(decodeURIComponent(m[1])) : `filefusion-${id.slice(0, 12)}`;
      dest = path.join(dest, name);
    }
    const buf = Buffer.from(await res.arrayBuffer());
    await writeFile(dest, buf, { flag: overwrite ? "w" : "wx" }).catch((e) => {
      if (e.code === "EEXIST") throw new FileFusionError(`Destination exists: ${dest} (pass overwrite: true to replace it)`);
      throw e;
    });
    return { saved_to: dest, bytes: buf.length, content_type: res.headers.get("content-type") };
  });

tool("files_share_link", "Create file share link",
  "Generate a public download link for a file, optionally one-time, expiring, or PIN-protected.",
  {
    id: id("file"),
    expires_in_minutes: z.number().int().min(1).max(525600).optional().describe("Link lifetime in minutes (max 1 year)"),
    max_downloads: z.number().int().min(1).max(100000).optional().describe("Download limit; 1 = single-use link"),
    password: z.string().min(4).max(50).optional().describe("Optional PIN/password required to download"),
    is_anonymous: z.boolean().optional().describe("Hide the owner's identity on the share page (default true)"),
  },
  WRITE, ({ id, ...body }) => request("POST", `/files/${enc(id)}/share`, { json: body }));

tool("files_delete", "Delete file", "Move a file to trash, or permanently delete it with force=true.",
  { id: id("file"), force }, DELETE,
  ({ id, force }) => request("DELETE", `/files/${enc(id)}`, { query: { force } }));

// ---- Shares ---------------------------------------------------------------
tool("shares_list", "List shares", "List the user's file shares.",
  { status: z.enum(["all", "active", "expired", "locked"]).optional(), page, per_page: perPage }, RO,
  (a) => request("GET", "/shares", { query: a }));

tool("shares_get", "Get share", "Get one share's settings and usage.", { id: id("share") }, RO,
  ({ id }) => request("GET", `/shares/${enc(id)}`));

const shareFields = {
  share_type: z.enum(["public_link", "private_user", "anonymous_qr"]).optional().describe("private_user requires recipient_email"),
  expires_in_minutes: z.number().int().min(0).max(525600).optional(),
  max_downloads: z.number().int().min(1).max(100000).optional(),
  password: z.string().min(4).max(50).optional(),
  is_anonymous: z.boolean().optional(),
  recipient_email: z.string().email().optional().describe("FileFusion user to share with (private_user)"),
};

tool("shares_create", "Create share", "Share a file as a public link, privately with another FileFusion user, or as an anonymous QR share.",
  { file_id: id("file"), ...shareFields }, WRITE,
  (a) => request("POST", "/shares", { json: a }));

tool("shares_update", "Update share", "Change a share's expiry, limits, password or recipient.",
  { id: id("share"), ...shareFields, reset_download_count: z.boolean().optional(), clear_password: z.boolean().optional() }, UPDATE,
  ({ id, ...body }) => request("PUT", `/shares/${enc(id)}`, { json: body }));

tool("shares_delete", "Revoke share", "Revoke a share so its link stops working.", { id: id("share") }, DELETE,
  ({ id }) => request("DELETE", `/shares/${enc(id)}`));

// ---- Links / bookmarks ----------------------------------------------------
tool("links_list", "List bookmarks", "Search and list saved bookmark links.",
  {
    search,
    tag: z.string().optional().describe("Filter by tag"),
    category_id: z.string().optional().describe("Filter by category ID"),
    starred_only: z.boolean().optional(),
    include_hidden: includeHidden, only_hidden: onlyHidden, page, per_page: perPage,
  },
  RO, (a) => request("GET", "/links", { query: a }));

tool("links_get", "Get bookmark", "Get one bookmark.", { id: id("link") }, RO,
  ({ id }) => request("GET", `/links/${enc(id)}`));

const linkFields = {
  title: z.string().max(255).optional().describe("Title (scraped from the page if omitted on create)"),
  description: z.string().optional(),
  tags: z.string().optional().describe("Comma-separated tags"),
  category_id: z.string().optional().describe("Category ID"),
  thumbnail: z.string().max(1000).optional().describe("Thumbnail image URL"),
  is_hidden: z.boolean().optional().describe("Store in the private vault"),
  is_starred: z.boolean().optional(),
};

tool("links_create", "Create bookmark", "Save a new bookmark. FileFusion scrapes the title, description and favicon automatically.",
  { url: z.string().url().max(2000), ...linkFields }, WRITE,
  (a) => request("POST", "/links", { json: a }));

tool("links_update", "Update bookmark", "Edit a bookmark. Only the fields you pass are changed.",
  { id: id("link"), url: z.string().url().max(2000).optional(), ...linkFields }, UPDATE,
  ({ id, ...body }) => request("PUT", `/links/${enc(id)}`, { json: body }));

tool("links_delete", "Delete bookmark", "Move a bookmark to trash, or permanently delete it with force=true.",
  { id: id("link"), force }, DELETE,
  ({ id, force }) => request("DELETE", `/links/${enc(id)}`, { query: { force } }));

// ---- Password vault -------------------------------------------------------
tool("vault_list", "List vault credentials", "List saved credentials. Passwords are masked; use vault_reveal_password to decrypt one.",
  { search, include_hidden: includeHidden, only_hidden: onlyHidden, page, per_page: perPage }, RO,
  (a) => request("GET", "/vault", { query: a }));

tool("vault_reveal_password", "Reveal password",
  "Just-in-time decrypt and return ONE credential's cleartext password. Requires the vault:reveal token scope. Use only when the user explicitly asks.",
  { id: id("credential") },
  { readOnlyHint: true, openWorldHint: true },
  ({ id }) => request("POST", `/vault/reveal/${enc(id)}`));

const vaultFields = {
  username: z.string().max(255).optional(),
  url: z.string().max(1000).optional().describe("Website/login URL"),
  notes: z.string().optional(),
  auth_fields: z.array(z.any()).optional().describe("Extra custom fields"),
  is_hidden: z.boolean().optional().describe("Store in the private vault"),
};

tool("vault_create", "Save credential", "Store a new encrypted credential in the vault.",
  { title: z.string().min(1).max(255), password: z.string().min(1).max(1000), ...vaultFields }, WRITE,
  (a) => request("POST", "/vault", { json: a }));

tool("vault_update", "Update credential", "Edit a stored credential. Only the fields you pass are changed.",
  { id: id("credential"), title: z.string().max(255).optional(), password: z.string().max(1000).optional(), ...vaultFields }, UPDATE,
  ({ id, ...body }) => request("PUT", `/vault/${enc(id)}`, { json: body }));

tool("vault_delete", "Delete credential", "Delete a credential from the vault.", { id: id("credential") }, DELETE,
  ({ id }) => request("DELETE", `/vault/${enc(id)}`));

// ---- Categories -----------------------------------------------------------
tool("categories_list", "List categories", "List categories (folders/tags used by links, passwords and tasks).",
  {
    search,
    type: z.string().optional().describe("Filter by category type"),
    all: z.boolean().optional().describe("Include hidden and visible categories"),
    include_hidden: includeHidden, only_hidden: onlyHidden, page, per_page: perPage,
  },
  RO, (a) => request("GET", "/categories", { query: a }));

tool("categories_get", "Get category", "Get one category.", { id: id("category") }, RO,
  ({ id }) => request("GET", `/categories/${enc(id)}`));

const categoryFields = {
  description: z.string().max(1000).optional(),
  type: z.string().max(100).optional(),
  categories: z.array(z.string().max(100)).optional().describe("Sub-category tags"),
  is_hidden: z.boolean().optional(),
  thumbnail: z.string().max(255).optional(),
};

tool("categories_create", "Create category", "Create a category.",
  { title: z.string().min(1).max(255), ...categoryFields }, WRITE,
  (a) => request("POST", "/categories", { json: a }));

tool("categories_update", "Update category", "Edit a category. Only the fields you pass are changed.",
  { id: id("category"), title: z.string().max(255).optional(), ...categoryFields }, UPDATE,
  ({ id, ...body }) => request("PUT", `/categories/${enc(id)}`, { json: body }));

tool("categories_delete", "Delete category", "Delete a category.", { id: id("category") }, DELETE,
  ({ id }) => request("DELETE", `/categories/${enc(id)}`));

// ---- To-dos ---------------------------------------------------------------
tool("todos_list", "List tasks", "List to-do tasks.",
  {
    search,
    pending_only: z.boolean().optional(),
    completed_only: z.boolean().optional(),
    starred_only: z.boolean().optional(),
    collection_id: z.string().optional().describe("Filter by to-do collection ID"),
    include_hidden: includeHidden, only_hidden: onlyHidden, page, per_page: perPage,
  },
  RO, (a) => request("GET", "/todos", { query: a }));

tool("todos_get", "Get task", "Get one task with its details.", { id: id("task") }, RO,
  ({ id }) => request("GET", `/todos/${enc(id)}`));

const dueDate = z.string().optional().describe("Due date/time, e.g. 2026-11-20 or 2026-11-20 17:30");

tool("todos_create", "Create task", "Create a to-do task.",
  {
    title: z.string().min(1).max(255),
    notes: z.string().max(2000).optional(),
    due_date: dueDate,
    todo_collection_id: z.string().optional().describe("Collection to add it to"),
    is_starred: z.boolean().optional(),
    is_hidden: z.boolean().optional(),
  },
  WRITE, (a) => request("POST", "/todos", { json: a }));

tool("todos_update", "Update task", "Edit a task or mark it complete/incomplete. Only the fields you pass are changed.",
  {
    id: id("task"),
    title: z.string().max(255).optional(),
    notes: z.string().max(2000).optional(),
    is_completed: z.boolean().optional(),
    is_starred: z.boolean().optional(),
    due_date: dueDate,
    todo_collection_id: z.string().optional(),
  },
  UPDATE, ({ id, ...body }) => request("PUT", `/todos/${enc(id)}`, { json: body }));

tool("todos_delete", "Delete task", "Delete a task.", { id: id("task") }, DELETE,
  ({ id }) => request("DELETE", `/todos/${enc(id)}`));

// ---- Admin (admin / super admin tokens only) ------------------------------
tool("admin_users_list", "Admin: list users", "(Admin only) List and search user accounts.",
  { search, page, per_page: perPage }, RO,
  (a) => request("GET", "/admin/users", { query: a }));

tool("admin_users_create", "Admin: create user", "(Admin only) Provision a new user account.",
  {
    name: z.string().min(1).max(255),
    email: z.string().email(),
    password: z.string().min(8),
    role: z.enum(["super_admin", "admin", "manager", "pro_user", "user"]).optional(),
    storage_quota_gb: z.number().min(0.1).optional(),
  },
  WRITE, (a) => request("POST", "/admin/users", { json: a }));

tool("admin_system_health", "Admin: system health", "(Admin only) Server health, disk/storage pool and PHP telemetry.", {}, RO,
  () => request("GET", "/admin/system/health"));

// ---------------------------------------------------------------------------
// Start
// ---------------------------------------------------------------------------
const cfg = configError();
if (cfg) console.error(`[filefusion-mcp] WARNING: ${cfg}`);
else console.error(`[filefusion-mcp] v${VERSION} ready -> ${API_BASE}`);

await server.connect(new StdioServerTransport());
