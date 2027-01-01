# Changelog

All notable changes to this project are documented here.

## getBible.Life 1.0.3

- Updated CHOC to forward keyboard focus to WebView2 on Windows and handle failed permission queries.
- Updated the Microsoft WebView2 SDK to 1.0.4443.33 and refreshed cached CHOC checkouts when the Windows build pin changes.
- Moved macOS navigation decisions to CHOC’s request callback while retaining the final URL check on redirects.
- Prevented WebKit’s default error page from replacing a Refresh after a failed Reset on Linux.
- Updated the build and release actions, enabled Pillow 13, and extended syntax validation to every Bash script.

## Template history

The entries below follow the original template’s version numbering.

### Included in the first desktop release

- Added native Refresh and confirmed Reset controls above every website, with cache-bypassing refresh and asynchronous website-data removal.
- Preserved active pages during temporary network loss and blocked external navigation without returning the whole application home.
- Added `app.persistent` to retain website data and persistent cookies across launches, with independent application profiles.
- Added `build-linux.sh --config FILE --install` and local uninstallation with GNOME launcher and icon registration.
- Resolved external-profile icons relative to their configuration file while preserving repository-relative paths.
- Added pull-request builds to verify all supported desktop packages.

### 2.2.0 — 2026-07-18

- Added automatic Linux, Snap, Windows, and macOS builds on every push to `main`.
- Added tag-driven GitHub Releases containing all four packages and SHA-256 checksums.
- Added optional Snap Store publication after the GitHub Release succeeds.
- Added repository-variable and repository-secret configuration for reusable forks.
- Kept GetBible as the default profile targeting `https://app.getbible.life/` with application ID `live.getbible.app`.
- Disabled the floating application menu by default.
- Added Windows MSIX and macOS DMG packaging, optional signing, and optional Apple notarization.
- Added configurable application identity, website metadata, offline content, support details, icons, and allowed origins.

### 2.1.0 — 2026-07-18

- Corrected all default GetBible URLs to `https://app.getbible.life/`.
- Added Windows and macOS build and packaging support.
- Disabled the web-overlay application menu by default.

### 2.0.0 — 2026-07-18

- Converted the GetBible-specific shell into a reusable website desktop application template.
- Added JSON configuration, environment overrides, generated metadata, and generated platform icons.

### 1.0.4 — 2026-07-18

- Added server-side and JavaScript detection for the desktop application.

### 1.0.3 — 2026-07-18

- Restricted top-level navigation to configured origins and disabled context-menu input.

### 1.0.2 — 2026-07-18

- Corrected the target domain to `getbible.life`.

### 1.0.1 — 2026-07-18

- Corrected Linux GTK include ordering.

### 1.0.0 — 2026-07-18

- Initial desktop shell based on upstream CHOC.
