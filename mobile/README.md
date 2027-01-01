# FileFusion mobile app

Flutter app for Android. Works offline and syncs with the website. Design: `docs/superpowers/specs/2027-01-01-mobile-app-design.md`.

## Build
    flutter build apk --release

The APK is `build/app/outputs/flutter-apk/app-release.apk`. It uses https://files.ashishkumar.info; for another server add `--dart-define=SERVER=https://...`, or tap the server name on the login screen. Plain `http://` works only in debug and profile builds. Use `--profile` to try the app on a phone with a local server: debug builds are slow.

The server needs the `add_mobile_app_sync_columns` migration.

## Signing
Release builds are signed with this PC's debug key. Android only installs an update signed with the same key, so make a real key before giving the app to others or using the Play Store.

## Add your own feature
Write its screen, then add one line to `appTools` in `lib/screens/tools.dart`. It appears under App tools on Home.

## Where things are
- `lib/widgets/common.dart`: the website's look (colours from `resources/css/filefusion.css`, buttons, cards, forms)
- `lib/widgets/panel.dart`: top bar, side menu and tabs
- `lib/data/store.dart`: the encrypted phone database
- `lib/data/sync.dart`: sync and uploads
- `lib/data/phone.dart`: app lock, files, reminders, background sync
- `lib/screens/`: the screens

## Test
    flutter test --dart-define=SERVER=http://127.0.0.1:8123

Use a throwaway server and database: the tests create accounts. Without `SERVER` only the small tests run.
