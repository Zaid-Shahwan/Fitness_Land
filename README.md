# Fitness Land

Gym management platform: a Flutter member app (Android/iOS) and a web admin
dashboard, backed by Firebase. Built in phases.

## Status

| Phase | Scope | State |
|-------|-------|-------|
| 1 | Foundation: theme, localization (EN/AR), routing, shell | Done |
| 2 | Firebase and authentication, first security rules | In progress |
| 3 | Member app features | Not started |
| 4 | Web admin dashboard | Not started |
| 5 | Security rules tests and reliability | Not started |
| 6 | Final validation | Not started |

Out of scope for the initial release: bookings, online payments, AI assistant.

## Requirements

- Flutter 3.38.x (Dart 3.10.x), Android Studio with Flutter and Dart plugins
- Node.js, Firebase CLI (`npm install -g firebase-tools`), FlutterFire CLI
  (`dart pub global activate flutterfire_cli`)

## Run

```bash
flutter pub get
flutter run            # Android emulator or device
flutter run -d chrome  # web
flutter test
flutter analyze
```

## Firebase setup

1. Create a Firebase project and enable **Authentication > Email/Password**
   and a **Firestore** database.
2. Register the apps: `flutterfire configure --project=<project-id>`
   (generates `lib/firebase_options.dart`; it contains public client
   identifiers, not secrets).
3. Deploy the security rules (the database denies everything until you do):
   ```bash
   firebase deploy --only firestore:rules --project <project-id>
   ```
4. Cloud Storage: `storage.rules` is prepared, but Storage must be enabled
   in the console first (new buckets may require the Blaze plan; check the
   console). Deploy with `firebase deploy --only storage --project <project-id>`.

## Roles and the first administrator

Every sign-up creates `users/{uid}` with `role: "member"`. The rules reject
any other role on create, and members cannot change their own role.

To make the first administrator (a privileged, manual step):

1. Sign up in the app with the account that should be the admin.
2. Open the Firebase console > Firestore > `users` > that user's document.
3. Edit the `role` field to `admin` and save. (The console is a trusted
   channel and bypasses security rules.)

Later phases add an admin screen for assigning roles; rules already allow
only admins to do so.

## Structure

```text
lib/
  main.dart, app.dart, firebase_options.dart
  core/       theme, routing, settings, errors, utils
  services/   firebase providers
  shared/     models, reusable widgets
  features/   authentication, profile, splash, shell
  l10n/       app_en.arb, app_ar.arb
firestore.rules, storage.rules, firestore.indexes.json
```

## Branding

`assets/branding/logo.png` (light backgrounds) and `logo_dark.png` (dark
backgrounds). Colors live in `lib/core/theme/app_colors.dart`.

## Known limitations (Phase 2)

- Email verification is requested at sign-up but does not block access.
  The banner on the profile screen clears after the next sign-in.
- Account deletion and profile editing are added in Phase 3.
- Security rules tests are added in Phase 5.
