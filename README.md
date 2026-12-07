# Walletify

<p align="center">
  <img src="docs/icon.png" width="128" alt="Walletify icon">
</p>

An offline money manager for Android. Your data stays on your device.

## Features
- No Firebase, no crash reporting, no telemetry, no polls. The only network use is the optional exchange-rate download.
- About section in Settings: Check updates, Source code, Report issue, Contact developer.
- Error log (Copy and Clear), redacted, also records crashes. It appears in Settings only when Developer options are on. Nothing is sent anywhere.
- Its own application id (`com.ctmhod.walletify`), so it installs beside any other app.
- Release APKs are split per CPU architecture: arm64-v8a, armeabi-v7a and x86_64.
- Silver ribbon launcher icon with Android themed-icon (monochrome) support; black launch screen with the icon centered.

## Download
Requires Android 10 (API 29) or newer.
Open the [latest release](https://github.com/ctmhod/Walletify/releases/latest) and download `Walletify-vX.Y.Z-arm64-v8a.apk`. It fits most phones and tablets made from about 2017 onward, so start there.
Other builds: `armeabi-v7a` (older 32-bit devices) and `x86_64` (64-bit x86 devices and emulators).
There is no universal APK and no 32-bit x86 build any more.

## License
GPL-3.0, see [LICENSE](LICENSE). Third-party credits: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Privacy
Walletify sends none of your data anywhere: no accounts, analytics, ads or crash reporting (exchange rates are downloaded on request). Everything is stored locally on your device.

## Developer
Telegram: [@ctmhod](https://t.me/ctmhod)
