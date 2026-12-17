<p align="center"><img src="docs/icon.png" width="128" alt="Walletify app icon"></p>

<h1 align="center">Walletify</h1>

An offline money manager for Android. Your data stays on your device.

## Screenshots

| Home | Add an expense | Categories |
| --- | --- | --- |
| <img src="docs/screenshots/01-home.png" width="240" alt="Walletify home"> | <img src="docs/screenshots/02-add-expense.png" width="240" alt="Adding an expense"> | <img src="docs/screenshots/03-categories.png" width="240" alt="Categories"> |
| **Settings** | **Quick access** | |
| <img src="docs/screenshots/04-settings.png" width="240" alt="Walletify settings"> | <img src="docs/screenshots/05-quick-access.png" width="240" alt="Quick access"> | |

## Features
- No Firebase, no crash reporting, no telemetry, no polls. The only network use is the optional exchange-rate download.
- About section in Settings: Check updates, Source code, Report issue, Contact developer.
- Error log (Copy and Clear), redacted, also records crashes. It appears in Settings only when Developer options are on. Nothing is sent anywhere.
- Its own application id (`com.ctmhod.walletify`), so it installs beside any other app.
- One APK for every device (arm64-v8a, armeabi-v7a and x86_64 inside).
- Silver ribbon launcher icon with Android themed-icon (monochrome) support; black launch screen with the icon centered.

## Download
Requires Android 10 (API 29) or newer.
Open the [latest release](https://github.com/ctmhod/Walletify/releases/latest) and download [Walletify.apk](https://github.com/ctmhod/Walletify/releases/latest/download/Walletify.apk). The file is always named `Walletify.apk` and it works on every device.

## Build
Releases are built by GitHub Actions (`.github/workflows/release.yml`). `.github/workflows/test.yml` builds a debug APK and checks that it launches on an Android emulator, with a screenshot as evidence.

## License
GPL-3.0, see [LICENSE](LICENSE). Third-party credits: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Privacy
Walletify sends none of your data anywhere: no accounts, analytics, ads or crash reporting (exchange rates are downloaded on request). Everything is stored locally on your device.

## Developer
Telegram: [@ctmhod](https://t.me/ctmhod)
