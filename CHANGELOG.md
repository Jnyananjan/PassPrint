# Changelog

All notable changes to PassPrint will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Multi-photo support: upload/take multiple photos and set independent copy counts (`1`–`100`) per photo on the same A4 sheet.
- 1280×640 repository banner (`assets/banner.png`) for README and GitHub social preview.

## [1.0.0] - 2026-12-09

### Added
- Flutter Android app for **35 × 45 mm** (India passport) photo printing on **A4** (`210 × 297 mm`).
- Locked `35:45` photo cropper from Gallery or Camera (`image_picker` + `image_cropper`).
- Photo count selector (`1`–`100`, default `1`) with quick presets (`1, 4, 6, 8, 12, 25`) and live A4 sheet preview.
- Vector A4 PDF generator (`pdf`) with dashed cut borders and corner crop marks around every photo (including 1 photo).
- Native Android **Print Now** and **Save / Share PDF** actions (`printing`).
- Custom **PassPrint** app icon and Android adaptive launcher icons.
- GitHub Actions CI workflow to test, build `app-release.apk`, and publish to GitHub Releases.
