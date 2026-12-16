# Simplified trainer workflow and workout assignment

Implementation report — 2 December 2026. Scope is the latest approved workout-assignment request, including its limited workout notification functionality. No deployment, production account creation, live migration, or live notification sending was performed.

## Implemented behavior

- Trainer navigation now has Home, Members, Workout Builder and Profile. Existing library/template records and internal services remain intact. Home uses authorized backend counts and recent assignments; counts distinguish all eligible members from the current trainer's programs.
- Member search is debounced 350 ms and scans bounded pages of 50 records, returning only identity and current-program fields. A search can require Load more to reach later matches; there is no full member collection download.
- The builder selects a real member, duration (1–12 weeks), goal and start date, then configures seven training/rest days. Training-day count is derived from the selected days. Each day supports multiple original muscle groups and approved catalog selections, sets (1–20), individual reps (1–50), explicit presets, optional rest and supersets, editing, removal, ordering and day duplication. Only notes and search queries require typing.
- The 56 approved exercise options are cached and locally filtered. Stable IDs, excluded/default-only exercises, source records, templates and equipment registry remain preserved. Equipment selection requires a verified association; red source numbers are never treated as weights or guessed.
- Preview uses the same read-only day/group tables as member display. Returning preserves edits. Save & Send confirms the member and replacement, retains the form on error and reuses an idempotency key for unchanged retries. Main-form back navigation and sign-out require discard confirmation.
- Assignment is an authorized Firestore transaction that rechecks current trainer/member status, membership linkage, catalog and equipment state. It writes a versioned prescription snapshot, trainer/date/status fields, member pointer and durable notification together. Replacement marks the prior assignment superseded without deleting its snapshot/history. Concurrent edits require the expected current assignment to match.
- Successful member activation creates the official eight-week default once in the same final transaction. Login and renewal do not reassign it. Expiry awaits trainer review. The original English image remains the only default-plan presentation; personalized plans use digital tables, not source photographs.
- Members can read only their own assignments and notifications. Workouts refreshes on entry and inbox/resume changes. Notification taps open the referenced owned program, including preserved older assignments.
- Android FCM permission, token registration/refresh, owner checks, sign-out cleanup, foreground refresh and notification-open handling are implemented. Inbox events remain available when permission is denied or push fails. FCM acceptance is recorded as `accepted_by_fcm`, never device delivery. Automatic push claims prevent duplicate retry sends.

## Validation

- Final Flutter analyze: **No issues found**, after three brace-only formatting fixes.
- Full Flutter suite: **99 passed**.
- Full backend suite: **81 passed**, including authorization, provisioning/deactivation regressions, assignment retry/concurrency/replacement, member isolation, prescription validation, default fixture preservation, notification ownership/read state and push failure behavior.
- New local Auth + Firestore integration smoke: activation/default assignment, real authenticated endpoints, retry, replacement/history, renewal preservation, dashboard, inbox isolation, migration safeguards, disabled and unverified trainer rejection.
- Android debug APK builds successfully. No APK installation or physical-device interaction was performed in this change.
- Original image SHA-256 remains `3c503b25422df60b4fabdb6e1449e851e6234eda59bb7f7708ad302841243d2e`.
- Narrow English/Arabic layouts at large text sizes, read-only tables, builder selection/presets, preview preservation, duplicate-submit prevention, navigation/account switching and denied/granted notification permission are covered by Flutter tests.
- No physical performance benchmark or real FCM delivery measurement is claimed. Caching, bounded pages, lazy lists, retained form state and debounce reduce unnecessary work.

## Files changed for this scope

This workspace already contains extensive earlier uncommitted work. The following list identifies this scope's edits, not every dirty file in Git.

Backend:

- `backend/services/training/coaching.js`
- `backend/services/training/assignments.js`
- `backend/services/training/workout-notifications.js`
- `backend/services/activation.js`
- `backend/routes/training.js`
- `backend/routes/workouts.js`
- `backend/routes/workout-notifications.js`
- `backend/routes/member-account.js`
- `backend/server.js`
- `backend/scripts/default-program-migration.js`
- `backend/scripts/workout-assignment-smoke.js`
- `backend/test/helpers/training-memory.js`
- `backend/test/coaching.test.js`
- `backend/test/assignments.test.js`
- `backend/test/workout-notifications.test.js`

Flutter/configuration:

- `lib/features/trainer/coaching_views.dart`
- `lib/features/trainer/workout_builder.dart`
- `lib/features/trainer/trainer_page.dart`
- `lib/features/trainer/trainer_strings.dart`
- `lib/features/workouts/assigned_program_view.dart`
- `lib/features/workouts/workout_notifications.dart`
- `lib/features/workouts/workouts_page.dart`
- `lib/features/training/training_labels.dart`
- `lib/features/authentication/data/member_auth_api.dart`
- `lib/features/authentication/data/firebase_auth_repository.dart`
- `lib/features/profile/member_account_panel.dart`
- `lib/features/shell/main_shell.dart`
- `test/workout_assignment_ui_test.dart`
- `test/trainer_auth_test.dart`
- `test/training_library_ui_test.dart`
- `test/navigation_layout_test.dart`
- `android/app/src/main/AndroidManifest.xml`
- `macos/Flutter/GeneratedPluginRegistrant.swift` (generated registration)
- `pubspec.yaml`, `pubspec.lock` (Firebase Messaging; compatible Firebase Core resolution)
- `firestore.indexes.json`
- `docs/training/workout-assignment.md`

## Configuration and future deployment

All database access for these features is through the existing Express backend. Existing Firestore default-deny rules already deny direct client access to assignments, device tokens and notifications. No new client permission or Storage rule is required. Existing rules should remain in place; their deployed state was not queried.

`firestore.indexes.json` adds the following collection-scope composites; deploy only during a separately approved rollout and wait for indexes to become ready:

| Collection | Fields in order |
| --- | --- |
| users | role ASC, isActive ASC, activeProgramEnd ASC |
| assignedPrograms | trainerUid ASC, superseded ASC, endAt ASC |
| assignedPrograms | trainerUid ASC, assignedAt DESC |
| assignedPrograms | trainerUid ASC, superseded ASC, startDate ASC, endAt ASC |
| notifications | kind ASC, createdAt DESC |
| notifications | kind ASC, readAt ASC |

Retain the existing members status/expiresAt index and default single-field indexes. Emulator success does not establish that production composites have been deployed.

FCM uses the existing backend Admin SDK identity, matching Android Firebase configuration, Google Play services and the Firebase Cloud Messaging API. Credentials stay server-side. No paid API, Cloud Function, SMS or new Storage dependency was introduced. Real delivery is not testable with the Firebase emulators. Android 13+ permission is requested from the inbox Enable Notifications action. See the official [Flutter setup](https://firebase.google.com/docs/cloud-messaging/flutter/get-started), [message handling](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages), and [Admin messaging reference](https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.messaging).

## Physical Android manual test — requires separately approved test data

The app currently initializes its configured Firebase project. Changing `API_BASE_URL` changes Express only; it does not switch native Firebase Auth to emulators. Do not run these account-writing steps against production under the current restriction. Use a separately authorized test environment with matching Android Firebase options/native configuration, backend credentials and test accounts, or obtain explicit approval for designated live fixtures. An emulator-backed Android bootstrap was not added.

1. In the approved environment, configure the backend as described in `phase-2.md`, including the matching `FIREBASE_WEB_API_KEY` for trainer setup emails. Start it with `npm start` from `backend`. Do not expose credentials or setup links in logs/screenshots.
2. Enable USB debugging, connect the phone and approve its USB prompt. Run `adb devices` and `flutter devices`; substitute the observed serial below.
3. Run `adb -s DEVICE_SERIAL reverse tcp:3000 tcp:3000`, then `flutter run -d DEVICE_SERIAL --debug --dart-define=API_BASE_URL=http://127.0.0.1:3000`. Keep USB/backend running. Use the approved HTTPS URL instead for a hosted backend.
4. Use the shared login with an approved verified trainer. Confirm four persistent destinations, real dashboard metrics and member name/number search with pagination. If creating a trainer is necessary, follow the administrator creation, password setup and email verification steps in `phase-2.md` first.
5. Select a test member. Create seven days including chest + back on one day and rest days. Add approved exercises, choose unequal per-set repetitions, a valid superset, notes, and verified equipment where available. Check edit, order, remove and duplicate. Preview, return, verify preservation and cancel a discard prompt once.
6. Confirm Save & Send. Retry a simulated transient failure without editing and verify one assignment/inbox event. Assign another program with explicit replacement confirmation; verify the old assignment/history remains.
7. Sign out and sign in as that member. Open Workouts; verify trainer, dates, duration, day/group tables, reps in chosen order, rest days and notes. Confirm no prescription editing controls. Open the inbox, tap the event and check read/unread badges. Switch to another test member and confirm no prior program/inbox data.
8. On a new approved activation fixture, verify the original eight-week image and full-screen zoom. Login/renewal must preserve its assignment ID. Use local fixtures to test expiry rather than changing live dates.
9. Deny Android notification permission, assign a program and verify its durable inbox event. Then grant permission using Enable Notifications and assign a different program. Test foreground, background and terminated-app taps on an actual Play-services device. Verify the member-owned program opens. Confirm sign-out/token rebinding prevents the previous member's notifications opening in another account. Check actual device receipt separately; an Admin SDK success is not proof of receipt.
10. Repeat English/Arabic, RTL/LTR, light/dark, large text and narrow portrait checks. Regression-check administrator/member login, activation/recovery, renewal, Home/Membership/Profile and historical workouts. Stop the debug session and run `adb -s DEVICE_SERIAL reverse --remove tcp:3000`.

## Local validation and migration procedure

From the repository, run `flutter analyze`, `flutter test`; from `backend`, run `npm test`. Run the guarded integration script with:

```powershell
firebase emulators:exec --project demo-fitness-land --only auth,firestore "node backend/scripts/workout-assignment-smoke.js"
```

For a persistent local Firestore emulator, set `FIRESTORE_EMULATOR_HOST=127.0.0.1:8080` and review:

```powershell
node backend/scripts/default-program-migration.js --project=demo-fitness-land
node backend/scripts/default-program-migration.js --project=demo-fitness-land --apply --digest=REVIEWED_DIGEST
```

Use the actual configured emulator port. The preview identifies linked active members with no assignment pointer, initialization marker or program history. Apply recomputes the digest and rechecks each candidate transactionally. Never automatically backfill during login. Production requires separate approval, an explicit project and the script's additional production gate; the flag itself is not approval. Review a backup and candidate list first. No live migration ran.

## Decisions, limitations and rollback

- Form drafts survive tab changes, preview and failed submission in memory; process termination/restart does not restore drafts. Main-form navigation guards prevent ordinary accidental discards.
- Search is bounded page scanning, not a hosted full-text index. Large datasets can require more pages. No external paid search service is used.
- The base equipment registry remains observed rather than automatically verified. Unresolved source labels/associations remain unresolved; their original correction report still applies. Empty equipment options are intentional until reviewed registry data verifies them.
- Push dispatch is an at-most-once automatic claim. A process interruption after claim can leave `attempting`, and failed/partial sends do not automatically retry; the durable inbox remains correct. Operational reconciliation/retry scheduling is outside this narrow notification scope.
- No physical Android/FCM delivery or production index readiness was verified. The debug APK is a build artifact, not a release deployment.
- Defaults chosen without separate questions: seven-day recurring schedule, 1–12-week duration, start within 90 days, 30 exercises/day and 150/program backend limits, optional 0–300-second rest in 15-second steps, immutable revision-1 snapshots, 25-event inbox pages and 30-day device-token validity.
- No new performance logging/analytics, full notification suite, automatic program renewal or unrelated phase was started.
- Roll back the new entry points/client version and backend assignment routes together if needed; preserve assignedPrograms, notification records, initialization markers and old snapshots. Do not delete historical data, rewrite roles, reset member programs or revert unrelated dirty files. Any live rollback still needs authorization.
