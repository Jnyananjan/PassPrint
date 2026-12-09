# Contributing to PassPrint

Thank you for helping improve PassPrint!

## Before Opening a PR

- **Open an issue first** for new features or non-trivial changes so we can agree on scope.
- Keep the UI simple and parent-friendly: large touch targets, minimal steps, and zero clutter.
- Keep all photo processing **100% offline** (no analytics, tracking, or network uploads).

## Local Setup

1. Install [Flutter](https://docs.flutter.dev/get-started/install) (stable) and Android SDK / Java 21.
2. Fork and clone the repository:
   ```sh
   git clone https://github.com/Jnyananjan/PassPrint.git
   cd PassPrint
   flutter pub get
   ```

## Checks & Tests

Run these before submitting a pull request:

```sh
flutter analyze
flutter test
```

If you change Android config (`AndroidManifest.xml`, `build.gradle.kts`, or native plugins), also verify:

```sh
flutter build apk --release
```

## Pull Request Process

1. Create a focused branch from `master`.
2. Add or update unit/widget tests in `test/` for any new logic.
3. Fill out the pull request template with what changed and the exact test output you observed.
