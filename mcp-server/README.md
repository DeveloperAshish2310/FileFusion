# FileFusion MCP Server

Connect AI agents (Claude Desktop, Claude Code, Cursor, Windsurf, Antigravity, VS Code, …) to your FileFusion account through the [Model Context Protocol](https://modelcontextprotocol.io).

It is a thin bridge over the FileFusion REST API v1: every tool calls one endpoint with your Personal Access Token, so FileFusion's token scopes, admin API approval, encrypted IDs, quotas and just-in-time vault decryption are all still enforced by the server.

## 1. Get a token

FileFusion → **Settings → API Tokens → Create token**. Grant only the scopes your agent needs (e.g. `links:read links:write todos:*`). Your account must be approved for API access by an admin.

## 2. Install

```bash
cd mcp-server
npm install
```

Requires Node.js 18.17+.

## 3. Connect your agent

**Claude Code**

```bash
claude mcp add filefusion \
  -e FILEFUSION_URL=https://files.example.com \
  -e FILEFUSION_API_TOKEN=ff_live_xxxxxxxx \
  -- node "/absolute/path/to/mcp-server/index.js"
```

**Claude Desktop / Cursor / Windsurf / Antigravity** (`claude_desktop_config.json`, `.cursor/mcp.json`, `mcp_config.json`):

```json
{
  "mcpServers": {
    "filefusion": {
      "command": "node",
      "args": ["/absolute/path/to/mcp-server/index.js"],
      "env": {
        "FILEFUSION_URL": "https://files.example.com",
        "FILEFUSION_API_TOKEN": "ff_live_xxxxxxxx"
      }
    }
  }
}
```

On Windows use escaped paths, e.g. `"D:\\path\\to\\mcp-server\\index.js"`.

| Variable | Required | Description |
|---|---|---|
| `FILEFUSION_URL` | yes | Your FileFusion URL. `/api/v1` is appended automatically. `FILEFUSION_BASE_URL` also works. |
| `FILEFUSION_API_TOKEN` | yes | Personal Access Token (`ff_live_…`). |
| `FILEFUSION_TIMEOUT_MS` | no | Request timeout, default `60000`. |

## Tools

| Area | Tools | Token scopes |
|---|---|---|
| Identity | `whoami` | any |
| Files | `files_list`, `files_get`, `files_upload`, `files_download`, `files_share_link`, `files_delete` | `files:read` / `files:write` / `files:delete` |
| Shares | `shares_list`, `shares_get`, `shares_create`, `shares_update`, `shares_delete` | `files:*` |
| Bookmarks | `links_list`, `links_get`, `links_create`, `links_update`, `links_delete` | `links:*` |
| Password vault | `vault_list` (masked), `vault_reveal_password`, `vault_create`, `vault_update`, `vault_delete` | `vault:read` / `vault:reveal` / `vault:write` / `vault:delete` |
| Categories | `categories_list`, `categories_get`, `categories_create`, `categories_update`, `categories_delete` | `categories:*` |
| To-dos | `todos_list`, `todos_get`, `todos_create`, `todos_update`, `todos_delete` | `todos:*` |
| Admin | `admin_users_list`, `admin_users_create`, `admin_system_health` | `admin:users` / `admin:system` |

Tools are annotated read-only / destructive so clients can ask for confirmation before deletes.

`files_upload` and `files_download` read/write files on the machine running the MCP server.

## Security notes

- Private-vault (hidden) items are excluded unless the agent passes `include_hidden` / `only_hidden`.
- Vault listings are masked. Leave `vault:reveal` off the token if the agent should never see cleartext passwords.
- Revoke the token in FileFusion at any time to cut off the agent instantly.
- Encrypted resource IDs are URL-encoded. On Apache, IDs containing `/` need `AllowEncodedSlashes NoDecode`.
