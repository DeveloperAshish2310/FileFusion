# Graph Report - laravel  (2027-01-01)

## Corpus Check
- 280 files · ~289,056 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 41 file(s) not represented in the graph (top: (none) 19, .xml 12, .properties 2)

## Summary
- 2073 nodes · 3878 edges · 265 communities (82 shown, 183 thin omitted)
- Extraction: 92% EXTRACTED · 8% INFERRED · 0% AMBIGUOUS · INFERRED: 293 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9e459c64`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Vendor Alpine.js Internals
- KeyRotationService
- AdminController
- Vendor jQuery Internals
- REST API Docs & Storage Cleaner
- Illuminate\Support\Facades\Auth
- .decrypt
- Password Vault Controller
- Todos & Crypto-Shred
- User Model & Quotas
- API Tester Console
- WebsiteController Closures
- ApiPasswordController.php
- appShareUrl
- CronController
- Capacitor Dependencies
- Vendor QR/Alpine Helpers
- Core Schema Migrations
- gr
- ApiShareController.php
- Category Controller
- web.php
- Frontend Dev Dependencies
- Android Browser Launch
- Link Thumbnails & Link API
- Devices & Push Notifications
- Android Biometric Lifecycle
- FileController.php
- Illuminate\Support\Facades\DB
- .sendNotification
- Todo Tasks API
- Mobile app.js Bootstrap
- ApiToken
- Two-Factor Login Flow
- Audit Logger
- Feature Migrations (API/Devices)
- Android Share Intents & Channels
- Welcome Mail
- File & Share Migrations
- index.js
- Android Example Tests
- mcp-server/package.json
- Links
- TOTP Service & Reveal Auth
- Password
- Vendor Alpine Bindings
- UniversalShareController.php
- Illuminate\Support\Facades\Storage
- Todo Collections
- .decryptFileToString
- FileShare Model
- App Bootstrap
- Product Feature Overview
- Global Search Docs
- Vendor Alpine Scheduler
- Illuminate\Console\Command
- FileEncryptor
- App\Models\User
- Composer Metadata
- Firebase Push Setup Docs
- Logo Concepts
- CategoryShare Model
- LinkShare Model
- PasswordShare Model
- Composer Dev Deps
- Android Native Architecture
- Key Rotation Manual
- PasswordController.php
- Brand Raster Assets
- SettingsController
- Auth Controller
- Encryptor
- Composer Config
- Composer Runtime Deps
- Composer Scripts
- User Factory
- Android Native Downloads
- Composer Autoload
- Jobs Table Migration
- Universal Shares Migration
- Todos Migration
- Architecture Axioms
- Developer Gotchas
- FileFusion MCP Server
- TestCase
- Firebase JS Client
- ee
- Storage Quota Migration
- Links Trash Migration
- User Role Migration
- 2FA Columns Migration
- Email OTP Migration
- Session Lifetime Migration
- Items-Per-Page Migration
- Avatar Migration
- Vault Lifetime Migration
- Todo Cover Migration
- Todo Datetime Migration
- Vault Biometric Migration
- .encrypt
- Hidden Links View
- Links List View
- Trash View
- FileIcons.php
- Links Table Migration
- Visitors Migration
- Categories Migration
- Passwords Migration
- API Tokens Migration
- Category Type Migration
- API Security Docs
- File List View
- Hidden Files View
- Categories View
- Unit Tests
- Offline & Splash Pages
- request
- About Page
- Contact Page
- Features Page
- Landing Index Page
- Hidden Passwords View
- Passwords View
- Pricing Page
- AppServiceProvider.php
- Composer Dev Autoload
- Composer Extra
- Sharing Policies Docs
- Backend Layout
- NPM Scripts
- File Load Partial
- UI Icon SVGs
- Thumbnail Images
- Graphify Rules
- Developer Handover And Case Study.Md
- Package.Json
- Package.Json (2)
- Package.Json (3)
- Forgot Password
- Reset Password
- Verify Email
- 401
- 403
- 404
- 413
- 500
- 502
- Preview
- Login
- About
- Addlink
- Addlinkcategory
- Addpassword
- Activity Logs
- layout.backend
- Dashboard
- Email Settings
- Files
- Landing Page
- Links
- Notifications
- Settings
- Storage
- Users
- Hidden Links Card Load
- Links Card Load
- Blank
- Show
- Dashboard (2)
- Hidden Categories Login
- Hidden Files Login
- Hidden Links Login
- Hidden Passwords Login
- Newfile
- Settings (2)
- Shared With Me
- Calendar
- Index
- Uploadfile
- Register
- Developer Handover And Case Study.Md (2)
- Robots
- run
- .dispatchLoginAlert
- Illuminate\Http\JsonResponse
- FileModal
- SearchesEncryptedColumns
- EncryptedSearchTest

## God Nodes (most connected - your core abstractions)
1. `User` - 78 edges
2. `AdminController` - 39 edges
3. `FileEncryptor` - 37 edges
4. `Controller` - 36 edges
5. `WebsiteController` - 29 edges
6. `PasswordController` - 28 edges
7. `FileController` - 27 edges
8. `LinkController` - 26 edges
9. `CronController` - 23 edges
10. `FileModal` - 23 edges

## Surprising Connections (you probably didn't know these)
- `Master Encryption Key Rotation & Leak Recovery Manual` --semantically_similar_to--> `Zero-Downtime Master Key Rotation`  [INFERRED] [semantically similar]
  Manuals/MASTER_ENCRYPTION_KEY_ROTATION_MANUAL.md → DEVELOPER_HANDOVER_AND_CASE_STUDY.md
- `PWA App Icon 512x512` --semantically_similar_to--> `FileFusion Logo (art source)`  [INFERRED] [semantically similar]
  public/assets/icons/icon-512x512.png → art/logo.png
- `FileFusion Logo (public web)` --semantically_similar_to--> `FileFusion Logo (art source)`  [INFERRED] [semantically similar]
  public/logo.png → art/logo.png
- `Mobile App Splash / Loader Screen` --semantically_similar_to--> `PWA Offline Fallback Page`  [INFERRED] [semantically similar]
  public_mobile/index.html → public/offline.html
- `Encrypted Category ID in URL` --semantically_similar_to--> `Encrypted Resource Identifiers (Anti-IDOR)`  [INFERRED] [semantically similar]
  TESTING_GUIDE.md → api_documentation/API_DOCUMENTATION.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Android Native Bridge Layer** — developer_handover_and_case_study_mainactivity, developer_handover_and_case_study_haptic_engine, developer_handover_and_case_study_resilient_clipboard_engine, developer_handover_and_case_study_back_button_router, developer_handover_and_case_study_touch_hygiene [EXTRACTED 1.00]
- **FileFusion API v1 Resource Endpoints (scope-gated)** — api_documentation_api_documentation_file_management_api, api_documentation_api_documentation_universal_share_api, api_documentation_api_documentation_link_bookmark_api, api_documentation_api_documentation_category_tag_api, api_documentation_api_documentation_todos_api, api_documentation_api_documentation_password_vault_api, api_documentation_api_documentation_admin_system_health_api, api_documentation_api_documentation_token_ability_scopes [EXTRACTED 1.00]
- **Master Key Rotation Flow (CLI/UI, env key chain, envelope re-keying)** — manuals_master_encryption_key_rotation_manual_security_rotate_keys, manuals_master_encryption_key_rotation_manual_admin_settings_rotation_ui, manuals_master_encryption_key_rotation_manual_key_env_config, manuals_master_encryption_key_rotation_manual_dek_kek_envelope, manuals_master_encryption_key_rotation_manual_db_attribute_encryption [EXTRACTED 1.00]
- **Delete-then-reload CRUD pattern via apiRequest** — public_api_tester_deletefile, public_api_tester_deletelink, public_api_tester_deletecategory, public_api_tester_deletetodo, public_api_tester_deletevaultitem, public_api_tester_deleteshareapi, public_api_tester_apirequest [EXTRACTED 1.00]
- **Vault-scoped resource listings (is_hidden filter)** — public_api_tester_loadfiles, public_api_tester_loadlinks, public_api_tester_loadcategories, public_api_tester_vault_hidden_scope [EXTRACTED 1.00]
- **Storage Cleaner Cleanup Flow** — resources_views_panel_storage_cleaner_blade, storage_cleaner_docs_cleanstorage, storage_cleaner_docs_browsershot_directory, storage_cleaner_docs_orphaned_thumbnail_detection, storage_cleaner_docs_cleanup_json_response [EXTRACTED 1.00]
- **Links Search & Filter System** — visual_guide_search_filter_bar, visual_guide_filter_badges, testing_guide_search_debounce, testing_guide_url_filter_parameters, testing_guide_combined_filters, visual_guide_ctrl_k_shortcut [INFERRED 0.85]
- **Lucide UI Icon Assets** — public_assets_icons_filter, public_assets_icons_folder, public_assets_icons_grid [INFERRED 0.85]
- **Push Notification Stack (VAPID + FCM)** — readme_push_notifications, firebase_pushnotificationservice, firebase_firebase_credentials_json, firebase_google_services_json, readme_service_worker_sw_js, readme_user_devices_registry [INFERRED 0.85]
- **Thumbnail images (default + user-uploaded)** — public_default_thumbnail_default_thumbnail, public_thumbnails_categories_1786905676_hlljyhjwfqbj_category_thumbnail, public_thumbnails_links_1787073431_ltdlxqj22u1e_link_thumbnail [INFERRED 0.85]
- **Cross-platform brand icon set** — art_logo_filefusion_logo, public_logo_filefusion_logo, public_assets_icons_icon_512x512_app_icon, android_app_src_main_res_drawable_splash_splash_screen, android_app_src_main_res_mipmap_xxxhdpi_ic_launcher_foreground_launcher_icon, android_app_src_main_res_drawable_xxxhdpi_ic_notification_notification_icon [INFERRED 0.95]
- **FileFusion Logo Concept Set** — public_branding_logo_fusion_core, public_branding_logo_quantum_vault, public_branding_logo_infinity_node, public_branding_logo_horizontal, public_branding_favicon [INFERRED 0.95]

## Communities (265 total, 183 thin omitted)

### Community 0 - "Vendor Alpine.js Internals"
Cohesion: 0.04
Nodes (50): Ae(), bi(), ci(), cn(), d(), ei(), en(), ge() (+42 more)

### Community 2 - "AdminController"
Cohesion: 0.06
Nodes (6): SettingHelper, AdminController, LandingPageSetting, BackupService, RemoteStorageService, DatabaseSeeder

### Community 3 - "Vendor jQuery Internals"
Cohesion: 0.07
Nodes (32): fr(), ve(), Ye(), Ae(), B(), Be(), F(), fe() (+24 more)

### Community 4 - "REST API Docs & Storage Cleaner"
Cohesion: 0.06
Nodes (40): Admin & System Health API, GET /api/v1/auth/me, Category & Tag Classification API, Envelope Encryption (AES-256-CBC), API Error Handling & Status Codes, File Management API, FileFusion REST API v1, Just-In-Time Password Reveal (+32 more)

### Community 5 - "Illuminate\Support\Facades\Auth"
Cohesion: 0.22
Nodes (3): Auth, AuthenticateApiToken, SuperAdminMiddleware

### Community 7 - "Password Vault Controller"
Cohesion: 0.12
Nodes (3): AuditLogController, PasswordController, ResetPasswordController

### Community 8 - "Todos & Crypto-Shred"
Cohesion: 0.07
Nodes (3): BytetoSize(), FileController, TodoController

### Community 10 - "API Tester Console"
Cohesion: 0.12
Nodes (30): api-tester.html (FileFusion REST API Developer Console), AES-256-GCM Envelope Encryption on Upload, apiRequest(), Bearer API Token Authentication (ff_live_ tokens), connectApi(), copyText(), btnCreateLink click handler (POST /api/v1/links), deleteCategory() (+22 more)

### Community 12 - "WebsiteController Closures"
Cohesion: 0.08
Nodes (5): {closure#11}(), {closure#13}(), {closure#19}(), {closure#20}(), {closure#7}()

### Community 14 - "appShareUrl"
Cohesion: 0.16
Nodes (3): appShareUrl(), ShareController, UniversalShareController

### Community 15 - "CronController"
Cohesion: 0.18
Nodes (6): CronController, {closure#2}(), {closure#3}(), {closure#4}(), {closure#5}(), {closure#6}()

### Community 16 - "Capacitor Dependencies"
Cohesion: 0.12
Nodes (23): dependencies, @capacitor/android@^8.5.0, @capacitor/app@^8.1.1, @capacitor/cli@^8.5.0, @capacitor/filesystem@^8.1.3, @capacitor/haptics@^8.0.2, @capacitor/push-notifications@^8.1.2, @capacitor/share@^8.0.1 (+15 more)

### Community 17 - "Vendor QR/Alpine Helpers"
Cohesion: 0.17
Nodes (20): get(), ht(), Ne(), set(), c(), $e(), ne(), o() (+12 more)

### Community 19 - "Core Schema Migrations"
Cohesion: 0.14
Nodes (12): {closure#1}(), {closure#2}(), {closure#3}(), {closure#1}(), {closure#2}(), {closure#1}(), {closure#2}(), {closure#3}() (+4 more)

### Community 20 - "gr"
Cohesion: 0.10
Nodes (30): A(), ct(), dr(), dt(), E(), er(), Et(), gr() (+22 more)

### Community 24 - "Frontend Dev Dependencies"
Cohesion: 0.12
Nodes (17): devDependencies, autoprefixer@^10.4.21, axios@^1.8.2, concurrently@^9.0.1, laravel-vite-plugin@^1.2.0, postcss@^8.5.3, tailwindcss@^4.1.7, @tailwindcss/vite@^4.1.7 (+9 more)

### Community 25 - "Android Browser Launch"
Cohesion: 0.17
Nodes (7): Runnable, Object, Object, Object, Object, Object, Object

### Community 26 - "Link Thumbnails & Link API"
Cohesion: 0.18
Nodes (3): ThumbnailHelper, ApiLinkController, {closure#1}()

### Community 27 - "Devices & Push Notifications"
Cohesion: 0.19
Nodes (3): DeviceController, UserDevice, PushNotificationService

### Community 28 - "Android Biometric Lifecycle"
Cohesion: 0.14
Nodes (7): Runnable, Runnable, BiometricPrompt.AuthenticationCallback, Runnable, Runnable, Runnable, Runnable

### Community 34 - "Mobile app.js Bootstrap"
Cohesion: 0.18
Nodes (10): @capacitor/core@^8.5.0, @capacitor/core, detectDeviceName(), getAppUrl(), getDeviceUuid(), getSwUrl(), handleAndroidShareIntent(), NotificationTemplates (+2 more)

### Community 40 - "Feature Migrations (API/Devices)"
Cohesion: 0.14
Nodes (4): {closure#1}(), {closure#1}(), {closure#2}(), {closure#1}()

### Community 43 - "File & Share Migrations"
Cohesion: 0.15
Nodes (3): {closure#1}(), {closure#1}(), {closure#1}()

### Community 44 - "index.js"
Cohesion: 0.08
Nodes (21): API_BASE, categoryFields, cfg, DELETE, dueDate, force, includeHidden, linkFields (+13 more)

### Community 47 - "mcp-server/package.json"
Cohesion: 0.11
Nodes (19): bin, filefusion-mcp-server, dependencies, @modelcontextprotocol/sdk@1.32.2, zod@3.25.76, description, engines, node (+11 more)

### Community 48 - "Links"
Cohesion: 0.08
Nodes (5): {closure#1}(), {closure#5}(), CaptureLinkScreenshotJob, ProcessLinkSyncJob, Links

### Community 51 - "Vendor Alpine Bindings"
Cohesion: 0.18
Nodes (12): Bn(), Gi(), ke(), Ln(), Oe(), R(), Re(), _t() (+4 more)

### Community 52 - "UniversalShareController.php"
Cohesion: 0.20
Nodes (5): {closure#1}(), {closure#1}(), {closure#2}(), {closure#3}(), {closure#4}()

### Community 54 - "Todo Collections"
Cohesion: 0.19
Nodes (3): TodoCollection, TodoStep, Visitors

### Community 58 - "App Bootstrap"
Cohesion: 0.24
Nodes (3): {closure#1}(), {closure#2}(), {closure#3}()

### Community 59 - "Product Feature Overview"
Cohesion: 0.20
Nodes (9): BackupService (createDbBackup, createCodebaseBackup), Hidden Vault (Master PIN gated), Super Admin Console & CMS, Task & To-Do Workspace (TodoCollection, TodoTask, TodoStep), Backup, Export & Disaster Recovery (3 backup types, SFTP/FTP offsite), Dedicated HTTP Cron Endpoints (/cron/*, CRON_SECRET), Unified Master Cron Runner (cron_runner.php / cron:master), Unified Vault Mode Switcher (+1 more)

### Community 60 - "Global Search Docs"
Cohesion: 0.22
Nodes (9): FileModal Model, Global Search Future Enhancements (Scout full-text, pagination), Global Search Feature (/panel/search), Links Model, WebsiteController::globalSearch(), layout.backend, applyFilters() (debounced AJAX filtering in linklist.blade.php), Link List Search & Filter Features (+1 more)

### Community 61 - "Vendor Alpine Scheduler"
Cohesion: 0.24
Nodes (10): B(), Ce(), fe(), Fn(), jn(), k(), $n(), xt() (+2 more)

### Community 62 - "Illuminate\Console\Command"
Cohesion: 0.15
Nodes (6): EncryptDatabase, EncryptDbCategoriesAndLinksCommand, EncryptDbFileNamesCommand, RotateEncryptionKeysCommand, {closure#1}(), UpgradeFileEncryptionCommand

### Community 65 - "Composer Metadata"
Cohesion: 0.22
Nodes (8): description, keywords, license, minimum-stability, name, prefer-stable, $schema, type

### Community 66 - "Firebase Push Setup Docs"
Cohesion: 0.22
Nodes (9): firebase_credentials.json (Service Account), PushNotificationService (FCM HTTP v1, OAuth2 token caching), Admin Notification Testing Console (/panel/admin/notifications), Design Engine & Theming (accent palettes, dark mode), FileFusion, Multi-Platform Push Notifications (VAPID & FCM), Service Worker sw.js (VAPID Web Push), Two-Factor Authentication (TOTP, Email OTP, Recovery Codes) (+1 more)

### Community 67 - "Logo Concepts"
Cohesion: 0.28
Nodes (7): FileFusion Favicon (simplified Fusion Core monogram), Logo Concept 1: The Fusion Core (interlocking double-F ribbons with diamond spark), Horizontal Wordmark (emblem + 'FileFusion' + 'Encrypted Data & Sharing Vault'), Logo Concept 3: The Infinity Node (continuous gradient infinity ribbon), Logo Concept 2: The Quantum Vault (isometric prism shield with keyhole core), FileFusion Brand Identity & Logo Showcase Page, Official Brand Color Palette (Electric Indigo, Cyber Cyan, Astral Violet, Obsidian Base)

### Community 71 - "Composer Dev Deps"
Cohesion: 0.25
Nodes (8): require-dev, fakerphp/faker, laravel/pail, laravel/pint, laravel/sail, mockery/mockery, nunomaduro/collision, phpunit/phpunit

### Community 72 - "Android Native Architecture"
Cohesion: 0.25
Nodes (8): Native Android Capacitor Architecture, Universal Hardware Back-Button Router (app.js), 3-Layer Tactile Haptic Engine, MainActivity.java (Haptics & Clipboard JS Bridges), Resilient Clipboard Engine (window.ff.copy), Touch Hygiene & Zero-Latency Taps (filefusion.css), android/app/google-services.json, Android System Share Sheet Receiver

### Community 73 - "Key Rotation Manual"
Cohesion: 0.15
Nodes (11): config/field-encryption.php, Global Eloquent Event Field Encryption (saving/retrieved), Laravel encrypted Attribute Cast, Admin Settings Key Rotation UI (/panel/admin/settings), Database Attribute Encryption (Encryptor, APP_PREVIOUS_KEYS fallback), DEK/KEK Envelope Header Re-Keying, FileEncryptor (AES-256-GCM FF_ENC v2 Envelope), Key Env Config (APP_KEY, APP_PREVIOUS_KEYS, FILE_ENCRYPTION_KEY, FILE_KEY_VERSION, FILE_PREVIOUS_KEYS) (+3 more)

### Community 75 - "Brand Raster Assets"
Cohesion: 0.29
Nodes (7): Android Splash Screen, Android Notification Icon, Android Adaptive Launcher Icon Foreground, FileFusion Brand Identity, FileFusion Logo (art source), PWA App Icon 512x512, FileFusion Logo (public web)

### Community 76 - "SettingsController"
Cohesion: 0.14
Nodes (3): getInitials(), isFileEditable(), SettingsController

### Community 78 - "Encryptor"
Cohesion: 0.22
Nodes (3): Encryptor, {closure#1}(), {closure#2}()

### Community 79 - "Composer Config"
Cohesion: 0.29
Nodes (7): pestphp/pest-plugin, php-http/discovery, config, allow-plugins, optimize-autoloader, preferred-install, sort-packages

### Community 80 - "Composer Runtime Deps"
Cohesion: 0.29
Nodes (7): require, guzzlehttp/guzzle, laravel/framework, laravel/tinker, minishlink/web-push, php, spatie/browsershot

### Community 81 - "Composer Scripts"
Cohesion: 0.29
Nodes (7): scripts, dev, post-autoload-dump, post-create-project-cmd, post-root-package-install, post-update-cmd, test

### Community 84 - "Composer Autoload"
Cohesion: 0.33
Nodes (6): autoload, files, psr-4, App\\, Database\\Factories\\, Database\\Seeders\\

### Community 85 - "Jobs Table Migration"
Cohesion: 0.33
Nodes (3): {closure#1}(), {closure#2}(), {closure#3}()

### Community 86 - "Universal Shares Migration"
Cohesion: 0.33
Nodes (3): {closure#1}(), {closure#2}(), {closure#3}()

### Community 87 - "Todos Migration"
Cohesion: 0.33
Nodes (3): {closure#1}(), {closure#2}(), {closure#3}()

### Community 88 - "Architecture Axioms"
Cohesion: 0.33
Nodes (4): Anti-IDOR Encrypted Resource Identifiers, Chunked Streamed Decryption (StreamedResponse), File-Level Envelope Encryption (AES-256-CBC), FileFusion System Architecture

### Community 89 - "Developer Gotchas"
Cohesion: 0.40
Nodes (5): App\Helpers\Encryptor, Zero-Downtime Master Key Rotation, Storage Quotas, Orphan Cleaner & Soft Trash, Testing Harness (antigravity_testfiles/), File Upload & On-the-Fly Cipher Pipeline

### Community 90 - "FileFusion MCP Server"
Cohesion: 0.29
Nodes (6): 1. Get a token, 2. Install, 3. Connect your agent, FileFusion MCP Server, Security notes, Tools

### Community 91 - "TestCase"
Cohesion: 0.15
Nodes (5): ChunkedUploadTest, CronAccessTest, ExampleTest, RemoteBackupSettingsTest, TestCase

### Community 92 - "Firebase JS Client"
Cohesion: 0.33
Nodes (4): firebase@^12.18.0, firebase, analytics, app

### Community 93 - "ee"
Cohesion: 0.29
Nodes (7): br(), Gn(), Un(), wr(), y(), yr(), ee()

### Community 107 - ".encrypt"
Cohesion: 0.10
Nodes (22): {closure#1}(), {closure#3}(), {closure#1}(), {closure#2}(), {closure#3}(), {closure#4}(), {closure#5}(), {closure#6}() (+14 more)

### Community 108 - "Hidden Links View"
Cohesion: 0.40
Nodes (4): panel.ajax.hidden_links_card_load, layout.backend, panel.includes.links-import-export-modals, panel.includes.mode_switcher

### Community 109 - "Links List View"
Cohesion: 0.40
Nodes (4): panel.ajax.links_card_load, layout.backend, panel.includes.links-import-export-modals, panel.includes.mode_switcher

### Community 110 - "Trash View"
Cohesion: 0.40
Nodes (4): panel.ajax.trash_files, panel.ajax.trash_links, panel.ajax.trash_passwords, layout.backend

### Community 119 - "API Security Docs"
Cohesion: 0.50
Nodes (4): AuthenticateApiToken Middleware, Password Vault JIT (Just-In-Time) Decryption, Personal Access Token (ff_live_) Lifecycle & Ability Scopes, REST API v1

### Community 120 - "File List View"
Cohesion: 0.50
Nodes (3): panel.ajax.file_load, layout.backend, panel.includes.mode_switcher

### Community 121 - "Hidden Files View"
Cohesion: 0.50
Nodes (3): panel.ajax.hidden_files_load, layout.backend, panel.includes.mode_switcher

### Community 122 - "Categories View"
Cohesion: 0.50
Nodes (3): panel.ajax.partials.category_menu, layout.backend, panel.includes.mode_switcher

### Community 124 - "Offline & Splash Pages"
Cohesion: 0.50
Nodes (4): Mobile App Splash / Loader Screen, Shimmer Skeleton Loading Preview, PWA Offline Fallback Page, Retry Connection (window.location.reload)

### Community 125 - "request"
Cohesion: 0.25
Nodes (8): buildUrl(), configError(), FileFusionError, request(), stripUndefined(), openShareDB(), saveSharedFilesToDB(), STATIC_PRECACHE

### Community 126 - "About Page"
Cohesion: 0.50
Nodes (3): footer, layout.frontend, navbar

### Community 127 - "Contact Page"
Cohesion: 0.50
Nodes (3): footer, layout.frontend, navbar

### Community 128 - "Features Page"
Cohesion: 0.50
Nodes (3): footer, layout.frontend, navbar

### Community 129 - "Landing Index Page"
Cohesion: 0.50
Nodes (3): footer, layout.frontend, navbar

### Community 130 - "Hidden Passwords View"
Cohesion: 0.50
Nodes (3): layout.backend, panel.ajax.partials.password_menu, panel.includes.mode_switcher

### Community 131 - "Passwords View"
Cohesion: 0.50
Nodes (3): layout.backend, panel.ajax.partials.password_menu, panel.includes.mode_switcher

### Community 132 - "Pricing Page"
Cohesion: 0.50
Nodes (3): footer, layout.frontend, navbar

### Community 135 - "Composer Dev Autoload"
Cohesion: 0.67
Nodes (3): autoload-dev, psr-4, Tests\\

### Community 136 - "Composer Extra"
Cohesion: 0.67
Nodes (3): extra, laravel, dont-discover

### Community 137 - "Sharing Policies Docs"
Cohesion: 0.67
Nodes (3): Share Models (FileShare, CategoryShare, LinkShare, PasswordShare), Sharing Policies (1-Time, Expiring, PIN Gate, Delegation, Anonymous), Universal Multi-Resource Sharing Suite

### Community 140 - "NPM Scripts"
Cohesion: 0.67
Nodes (3): scripts, build, dev

### Community 142 - "UI Icon SVGs"
Cohesion: 0.67
Nodes (3): Filter Icon (Lucide sliders-horizontal), Folder Icon (Lucide folder, amber), Grid View Icon (Lucide grid3x3)

### Community 143 - "Thumbnail Images"
Cohesion: 0.67
Nodes (3): Default Thumbnail (network router photo), Category Thumbnail (ocean wave), Link Thumbnail (Let's Talk / Bink's Sake illustration)

### Community 258 - "run"
Cohesion: 0.50
Nodes (4): fail(), ok(), run(), tool()

### Community 261 - "Illuminate\Http\JsonResponse"
Cohesion: 0.10
Nodes (9): ApiAdminController, {closure#2}(), ApiAuthController, ApiCategoryController, {closure#1}(), ApiFileController, {closure#1}(), ApiTodoController (+1 more)

### Community 262 - "FileModal"
Cohesion: 0.20
Nodes (3): {closure#1}(), {closure#2}(), FileModal

## Ambiguous Edges - Review These
- `public/Browsershot Thumbnail Directory` → `Link & Bookmark API`  [AMBIGUOUS]
  api_documentation/API_DOCUMENTATION.md · relation: conceptually_related_to
- `WebsiteController::globalSearch()` → `Encryption Considerations (search, key rotation, performance)`  [AMBIGUOUS]
  GLOBAL_SEARCH_DOCS.md · relation: conceptually_related_to
- `FileEncryptor (AES-256-GCM FF_ENC v2 Envelope)` → `File-Level Envelope Encryption (AES-256-CBC)`  [AMBIGUOUS]
  Manuals/MASTER_ENCRYPTION_KEY_ROTATION_MANUAL.md · relation: conceptually_related_to

## Knowledge Gaps
- **150 isolated node(s):** `layout.backend`, `panel.ajax.hidden_links_card_load`, `layout.backend`, `panel.includes.links-import-export-modals`, `panel.includes.mode_switcher` (+145 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 763 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **183 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `User` connect `User Model & Quotas` to `App\Models\User`, `TodoController Closures`, `AdminController`, `.dispatchLoginAlert`, `ApiToken`, `Illuminate\Http\JsonResponse`, `Two-Factor Login Flow`, `Audit Logger`, `Todos & Crypto-Shred`, `Illuminate\Support\Facades\Log`, `Welcome Mail`, `TOTP Service & Reveal Auth`, `AuditLogController.php`, `ApiShareController.php`, `Todo Collections`, `.getDefaultQuotaGbForRole`, `Illuminate\Support\Facades\DB`, `.sendNotification`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **What connects `layout.backend`, `panel.ajax.hidden_links_card_load`, `layout.backend` to the rest of the system?**
  _150 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Vendor Alpine.js Internals` be split into smaller, more focused modules?**
  _Cohesion score 0.04421052631578947 - nodes in this community are weakly interconnected._
- **Why does `Links` connect `Links` to `AdminController Closures`, `Illuminate\Http\JsonResponse`, `FileModal`, `SearchesEncryptedColumns`, `.encrypt`, `WebsiteController Closures`, `Todo Collections`, `Link Thumbnails & Link API`, `TestCase`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Should `AdminController` be split into smaller, more focused modules?**
  _Cohesion score 0.055533199195171024 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `public/Browsershot Thumbnail Directory` and `Link & Bookmark API`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `WebsiteController::globalSearch()` and `Encryption Considerations (search, key rotation, performance)`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._