<p align="center">
  <img src="assets/banner.png" alt="PassPrint — 35 × 45 mm Passport Photos on A4 • Offline Android App" width="100%" />
</p>

# PassPrint

[![Build Android APK](https://github.com/Jnyananjan/PassPrint/actions/workflows/build-apk.yml/badge.svg)](https://github.com/Jnyananjan/PassPrint/actions/workflows/build-apk.yml)
[![Latest Release](https://img.shields.io/github/v/release/Jnyananjan/PassPrint?label=APK%20Release)](https://github.com/Jnyananjan/PassPrint/releases/latest)

Print exact **35 × 45 mm** (India passport size) photos on an **A4** sheet directly from your Android phone — 100% offline, with crisp cutting guides even for a single photo.

## Why PassPrint?

Printing passport photos at home usually means resizing images on a PC for every photo. PassPrint is built with large, simple controls so anyone (including parents) can:

1. **Choose or take one or more photos** and crop each to the locked `35:45` aspect ratio.
2. **Set copies per photo** (`1` to `100` each, defaulting to `1`, with quick presets `1, 4, 6, 8, 12`) — combine multiple people's photos on the same A4 sheet.
3. **Print Now** via Android's native print system, or **Save / Share PDF** as a high-resolution A4 PDF (`210 × 297 mm`, up to 25 photos per page).
4. **Cut accurately** using the dashed borders and corner crop marks drawn around every photo (including single-photo prints).

## Download APK

Download the latest Android APK directly from [GitHub Releases](https://github.com/Jnyananjan/PassPrint/releases/latest).

> **Print tip:** In Android's print dialog, select **A4** paper and **Actual size (100%)** so each photo prints at exact `35 × 45 mm`.

## Quickstart (Build from Source)

Prerequisites:
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable, tested with Flutter 3.50.2 / Dart 3.14.2)
- Android SDK & Java 21 (for building APKs)

```sh
git clone https://github.com/Jnyananjan/PassPrint.git
cd PassPrint
flutter pub get
flutter test
flutter run
```

To build a release APK:

```sh
flutter build apk --release
```

## Project Structure

- `lib/main.dart` — 3-step UI, locked `35:45` cropper (`image_picker` + `image_cropper`), live A4 preview, and print/PDF triggers (`printing`).
- `lib/sheet_pdf.dart` — Vector A4 PDF generator (`pdf`) placing exact `35 × 45 mm` cells with dashed cut borders and corner crop marks.
- `test/widget_test.dart` — Unit and widget tests for pagination, PDF generation, and main UI controls.
- `.github/workflows/build-apk.yml` — CI workflow that runs `flutter test`, builds `app-release.apk`, and publishes it to GitHub Releases.

## Privacy

PassPrint works **100% offline**. Photos are processed on-device only and are never uploaded or tracked.

## Contributing & Community

- [Contributing Guide](CONTRIBUTING.md)
- [Code of Conduct](CODE_OF_CONDUCT.md)
- [Security Policy](SECURITY.md)
- [Changelog](CHANGELOG.md)

## License

[MIT](LICENSE) © 2026 Jnyananjan Sarkar
