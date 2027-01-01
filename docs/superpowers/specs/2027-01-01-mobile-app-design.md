# FileFusion mobile app

**Why:** the current Android app is the website in a frame. It is slow and useless offline. This app is the main way to use FileFusion on a phone; the website stays for desktop and admin work.

## What it does
- Opens to its own Login / Register, then the 2FA code if it is on. Stays signed in; fingerprint opens it after that.
- Looks like the website on a phone: same colours, fonts, icons, cards and forms. Tabs: Home, Files, Links, Vault, Private. Tasks, categories and the rest are in the side menu. Light and dark mode.
- Everything works offline. Changes are saved on the phone and sent when the internet is back.
- Files: upload, preview, download, keep offline, share link, receive from other apps.
- Showing passwords and hidden items needs a fingerprint or the phone PIN; screenshots are blocked on them.
- App Tools on Home: features the website does not have. Starts with photo upload, password generator, offline files and sync status. New tools are one entry in `mobile/lib/screens/tools.dart`.
- Not included: admin console, landing page editor, backups, push from the server (needs a Firebase entry for the new app id).

## Approaches
- **Flutter (picked):** installed here, strong offline support, iPhone possible later.
- Kotlin: the most native, but Android only and slower to build.
- Improve the Capacitor app: cheapest, but still web pages and still needs internet.

## Sync
- One request, `POST /api/v1/app/sync`: sends queued changes and the version of every item the phone has; gets back results, changed items and removed ids.
- Items have a `uuid`, created by whichever side made the item. Retrying is harmless.
- A change carries the new value and the value it replaced, per field. The server applies it if its own value is still the old one. Otherwise it is a conflict and the user picks.
- Uploads go in 1 MB chunks with an offset, so they resume.
- The phone database is encrypted (SQLCipher); its key is in the Android Keystore.
- Signing in through the app works for every active user. Developer tokens still need admin approval.

## Server rules
- App tokens cannot use admin endpoints, expire after a year, and are listed with the other API tokens so they can be revoked.
