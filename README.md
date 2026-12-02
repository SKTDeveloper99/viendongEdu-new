# viendongedu2_flutter

The Viễn Đông school app for students, teachers and staff (Flutter, Android and
iOS). Current version is in `pubspec.yaml`. It talks to the school CRM and EMS
APIs and uses Firebase (messaging, Crashlytics).

## Run, test, analyze

```
flutter pub get
flutter run
flutter analyze
flutter test
```

## Version

`./bump.sh` raises the build number (6.0.11+1 -> 6.0.11+2); `./bump.sh 6.0.12`
sets a new version with build 1.

## Build

```
flutter build ipa          # iOS (needs Xcode signing)
flutter build appbundle    # Android
```

Release steps and the test checklist: `docs/weekend-release-checklist.md`.

## Where the rules live

- `docs/ARCHITECTURE.md`: MVVM layering and the code rules, enforced by
  `test/architecture_guard_test.dart`.
- `docs/CRASHLYTICS.md`: crash reporting and its privacy rule.
- `docs/HISTORY.md`: how to read retired docs from Git.
