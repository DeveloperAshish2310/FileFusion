{{-- =========================================================================
     NATIVE MOBILE BOTTOM NAVIGATION BAR
     Ergonomic 5-tab floating bottom navigation with active pill indicators
     ========================================================================= --}}
<nav class="ff-bottom-nav" id="ffMobileBottomNav" aria-label="Mobile Navigation">
    <a href="{{ route('panel.dashboard') }}" 
       class="ff-bottom-nav-item {{ request()->routeIs('panel.dashboard') ? 'is-active' : '' }}" 
       data-tab="dashboard"
       title="Dashboard">
        <i data-lucide="layout-grid"></i>
        <span>Home</span>
    </a>

    <a href="{{ route('panel.filelist') }}" 
       class="ff-bottom-nav-item {{ (request()->routeIs('panel.filelist*') || request()->routeIs('panel.uploadfile*') || request()->routeIs('panel.newfile*')) ? 'is-active' : '' }}" 
       data-tab="files"
       title="Files">
        <i data-lucide="folder"></i>
        <span>Files</span>
    </a>

    <a href="{{ route('panel.linklist') }}" 
       class="ff-bottom-nav-item {{ (request()->routeIs('panel.linklist*') || request()->routeIs('panel.addlinkview*')) ? 'is-active' : '' }}" 
       data-tab="links"
       title="Bookmarks">
        <i data-lucide="bookmark"></i>
        <span>Links</span>
    </a>

    <a href="{{ route('panel.passwords') }}" 
       class="ff-bottom-nav-item {{ (request()->routeIs('panel.passwords*') || request()->routeIs('panel.addpasswordview*')) ? 'is-active' : '' }}" 
       data-tab="passwords"
       title="Passwords">
        <i data-lucide="key-round"></i>
        <span>Vault</span>
    </a>

    <a href="{{ route('panel.hiddenFiles') }}" 
       class="ff-bottom-nav-item {{ request()->routeIs('panel.hidden*') ? 'is-active' : '' }}" 
       data-tab="private_vault"
       title="Private Encrypted Vault">
        <i data-lucide="shield-check"></i>
        <span>Private</span>
    </a>
</nav>

{{-- =========================================================================
     NATIVE MOBILE BOTTOM SHEET DRAWER CONTAINER
     Slide-up drawer for 3-dot kebab menus and mobile quick actions
     ========================================================================= --}}
<div id="ffGlobalBottomSheetBackdrop" class="ff-bottom-sheet-backdrop" onclick="window.ff && window.ff.closeBottomSheet && window.ff.closeBottomSheet(event)">
    <div class="ff-bottom-sheet" id="ffGlobalBottomSheet" onclick="event.stopPropagation()">
        <div class="ff-bottom-sheet-handle"></div>
        <div class="ff-bottom-sheet-head">
            <div style="min-width:0; flex:1;">
                <div class="ff-bottom-sheet-title" id="ffBottomSheetTitle">Actions</div>
                <div class="ff-bottom-sheet-sub" id="ffBottomSheetSubtitle">Select an action</div>
            </div>
            <button type="button" class="ff-menu-btn" onclick="window.ff.closeBottomSheet()" style="background:transparent; border:none; color:var(--ff-muted); cursor:pointer; padding:4px;">
                <i data-lucide="x" style="width:20px; height:20px;"></i>
            </button>
        </div>
        <div class="ff-bottom-sheet-actions" id="ffBottomSheetActions">
            {{-- Dynamically injected actions --}}
        </div>
    </div>
</div>

{{-- =========================================================================
     IN-APP BROWSER / SANDBOXED PREVIEW MODAL
     Sleek Glassmorphic Companion In-App Browser for Bookmarks, Links & Credentials
     ========================================================================= --}}
<div id="ffInAppBrowserModal" class="ff-inapp-browser-backdrop" style="display:none;" onclick="if(event.target===this) window.ff && window.ff.closeInAppPreview && window.ff.closeInAppPreview()">
    <div class="ff-inapp-browser-window" id="ffInAppBrowserWindow">
        <div class="ff-inapp-browser-header">
            <div class="ff-inapp-browser-controls">
                <button type="button" class="ff-browser-dot is-close" onclick="window.ff.closeInAppPreview()" title="Close"></button>
                <button type="button" class="ff-browser-dot is-min" onclick="window.ff.closeInAppPreview()" title="Minimize"></button>
                <button type="button" class="ff-browser-dot is-max" onclick="window.ff.toggleInAppMaximize()" title="Toggle Fullscreen"></button>
            </div>
            <div class="ff-inapp-browser-addressbar">
                <i data-lucide="shield-check" class="w-3.5 h-3.5 ff-browser-lock"></i>
                <span id="ffInAppBrowserTitle" class="ff-browser-host-title">Web Preview</span>
                <span class="ff-browser-address-divider">|</span>
                <span id="ffInAppBrowserUrlText" class="ff-browser-url-text">https://...</span>
            </div>
            <div class="ff-inapp-browser-actions">
                <button type="button" class="ff-inapp-act-btn" onclick="window.ff.reloadInAppPreview()" title="Reload Frame">
                    <i data-lucide="rotate-cw" class="w-4 h-4"></i>
                </button>
                <button type="button" id="ffInAppBrowserCopyBtn" class="ff-inapp-act-btn js-copy-url-btn" title="Copy URL">
                    <i data-lucide="copy" class="w-4 h-4"></i>
                </button>
                <button type="button" id="ffInAppBrowserPrivateBtn" class="ff-inapp-act-btn js-open-private-window" title="Open in Private Mini-Window 🕶️">
                    <i data-lucide="shield" class="w-4 h-4"></i>
                </button>
                <a id="ffInAppBrowserExtBtn" href="#" target="_blank" rel="noopener noreferrer" class="ff-inapp-act-btn" title="Open in New Tab">
                    <i data-lucide="external-link" class="w-4 h-4"></i>
                </a>
                <button type="button" class="ff-inapp-act-btn is-close-btn" onclick="window.ff.closeInAppPreview()" title="Close">
                    <i data-lucide="x" class="w-4 h-4"></i>
                </button>
            </div>
        </div>
        <div class="ff-inapp-browser-body">
            <iframe id="ffInAppBrowserIframe" src="about:blank" sandbox="allow-scripts allow-forms allow-same-origin allow-popups allow-downloads" class="ff-inapp-browser-iframe" allowfullscreen loading="lazy"></iframe>
            <div class="ff-inapp-browser-notice">
                <span>🛡️ Sandboxed preview. If the external website restricts embedded display, open with <a href="javascript:void(0)" onclick="var b=document.getElementById('ffInAppBrowserPrivateBtn'); if(b) b.click();">Private Mini-Window 🕶️</a> or <a id="ffInAppNoticeExtLink" href="#" target="_blank" rel="noopener noreferrer">New Tab ↗</a></span>
            </div>
        </div>
    </div>
</div>

