# NeighborBee mobile apps

Android and iOS apps for NeighborBee, built with Capacitor. The app opens https://neighborbee.in inside a native shell, so every website update reaches the apps straight away. Store updates are only needed for native changes (icons, permissions, plugins).

Builds run on GitHub Actions (Actions tab):
- **Android app**: builds a signed `.aab` for Google Play (and an `.apk` to test). Without the signing secrets it builds a test APK only.
- **iOS app**: archives and uploads to App Store Connect / TestFlight. Without the App Store secrets it only checks that the app compiles.

Repository secrets used (Settings → Secrets and variables → Actions):
- Android: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`
- iOS: `APPSTORE_API_KEY_P8` (base64 of the .p8 file), `APPSTORE_KEY_ID`, `APPSTORE_ISSUER_ID`, `APPLE_TEAM_ID`

`android/`, `ios/` and `assets/` are generated during each build (`npx cap add`, `scripts/native-setup.mjs`, `scripts/prepare-assets.mjs`), so they are not stored here.
