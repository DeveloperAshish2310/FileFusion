# FileFusion mobile app

Flutter app for Android. Works offline and syncs with the website. Design: `docs/superpowers/specs/2027-01-01-mobile-app-design.md`.

## Build
    flutter build apk --release --flavor live
    flutter build apk --release --flavor local --dart-define=SERVER=http://192.168.1.207:8096

Two apps that can be installed together: FileFusion (`io.filefusion.mobile`) and FileFusion Local (`io.filefusion.mobile.local`). If the local server's address changes, also change `android/app/src/local/res/xml/local_server.xml`. The server address has no `/panel` at the end.

The APKs are in `build/app/outputs/flutter-apk/`. The live one uses https://files.ashishkumar.info; for another server add `--dart-define=SERVER=https://...`, or tap the server name on the login screen. Plain `http://` works only in debug and profile builds. Use `--profile` to try the app on a phone with a local server: debug builds are slow.

The server needs the `add_mobile_app_sync_columns` migration.

## Notifications
- Task reminders are set on the phone, so they work offline.
- The Notifications page is filled by each sync (`lib/screens/notifications.dart`). The server needs the `create_user_notifications_table` migration for it.
- Sign-ins, vault unlocks, opened shares, storage and admin messages come from the website through Firebase. The build reads `../android/app/google-services.json` (not in git); without it only reminders work. The server needs `storage/app/firebase/firebase_credentials.json`.

## Signing
Release builds are signed with this PC's debug key. Android only installs an update signed with the same key, so make a real key before giving the app to others or using the Play Store.

## Add your own feature
Write its screen, then add one line to `appTools` in `lib/screens/tools.dart`. It appears under App tools on Home.

## Where things are
- `lib/widgets/common.dart`: the website's look (colours from `resources/css/filefusion.css`, buttons, cards, forms)
- `lib/widgets/panel.dart`: top bar, side menu and tabs
- `lib/data/store.dart`: the encrypted phone database
- `lib/data/sync.dart`: sync and uploads
- `lib/data/phone.dart`: app lock, files, reminders, notifications, background sync
- `lib/screens/`: the screens

## Test
    flutter test --dart-define=SERVER=http://127.0.0.1:8123

Use a throwaway server and database: the tests create accounts. Without `SERVER` only the small tests run.
