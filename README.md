# Fitness Land

Gym management platform: a Flutter member app (Android/iOS) and a web admin
dashboard, backed by Firebase. Built in phases.

## Status

| Phase | Scope | State |
|-------|-------|-------|
| 1 | Foundation: theme, localization (EN/AR), routing, shell | In progress |
| 2 | Firebase and authentication | Not started |
| 3 | Member app features | Not started |
| 4 | Web admin dashboard | Not started |
| 5 | Security rules tests and reliability | Not started |
| 6 | Final validation | Not started |

Out of scope for the initial release: bookings, online payments, AI assistant.

## Requirements

- Flutter 3.38.x (Dart 3.10.x)
- Android Studio with the Flutter and Dart plugins

## Run

```bash
flutter pub get
flutter run            # pick an Android emulator or device
flutter run -d chrome  # web
flutter test
flutter analyze
```

## Structure

```text
lib/
  main.dart, app.dart
  core/       theme (design tokens), routing, settings
  shared/     reusable widgets
  features/   splash, shell (bottom navigation), profile, ...
  l10n/       app_en.arb, app_ar.arb (generated localizations land here)
```

## Branding

Place the transparent logo at `assets/branding/logo.png`. Until then a marked
placeholder is shown. Brand colors live in `lib/core/theme/app_colors.dart`.

## Localization

English and Arabic (RTL). Add strings to both `.arb` files, then run
`flutter gen-l10n` (also runs automatically on `flutter run`).
