# DentalFlow

Offline-first practice management for dentists. Flutter for Android, iOS, Windows, macOS and Linux, with Supabase.

Documentation: [docs/README.md](docs/README.md). Current state: [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md).

## Start

Flutter 3.50.4 or later.

```sh
cp config/example.json config/dev.json   # then fill in the development project
flutter pub get
flutter gen-l10n
dart run build_runner build
flutter run --dart-define-from-file=config/dev.json
```

Checks: `flutter analyze`, `flutter test`, `supabase/tests/run_local.sh`.

> In development. Do not enter real patient data.
