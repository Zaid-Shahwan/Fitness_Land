# Phase 2 — Trainer accounts and administrator management

Phase 2 adds independent trainer access and administrator trainer management. It does not implement the workout builder, exercise management, program assignment, or any other Phase 3 work. No production data, accounts, rules, billing settings, or deployed application were changed.

## Files changed in this phase

Existing files modified (other unrelated working-tree changes were preserved):

- `backend/server.js`: mounts administrator trainer routes and the trainer API.
- `backend/services/access.js`: recognizes active, verified trainer sessions.
- `backend/middleware/admin.js`: preserves admin checks while removing raw provider error-message logging.
- `lib/core/routing/app_routes.dart`: trainer route constant.
- `lib/core/routing/app_router.dart`: role-directed routing and navigator disposal on UID changes.
- `lib/shared/models/user_profile.dart`: independent trainer role.
- `lib/services/firebase/admin_api_service.dart`: trainer management and trainer-profile requests.
- `lib/features/authentication/application/auth_providers.dart`: ties access responses to the requesting UID.
- `lib/features/authentication/presentation/sign_in_page.dart`: one shared email-or-membership-number form, unchanged member credential flow, email flow for trainers/admins.
- `lib/features/admin/admin_page.dart`: fifth section, Trainers, loaded on demand.
- `test/widget_test.dart`: scrolls the authentication form before submitting on short viewports; existing authentication assertions remain.

New files:

- `backend/services/trainers.js`: provisioning, status operations, allowlisted account views and setup email sender.
- `backend/middleware/trainer.js`: current trainer authorization on every protected request.
- `backend/routes/trainers.js`: admin list/search/create/details/activation/setup-email endpoints and trainer profile endpoint.
- `backend/test/trainers.test.js`: provisioning, interruption, role isolation, deactivation, verification and email tests.
- `backend/scripts/trainer-smoke.js`: strictly local Auth/Firestore emulator integration check.
- `lib/features/admin/admin_trainers_panel.dart`: trainer search, creation, details, secure setup email and confirmation dialogs.
- `lib/features/trainer/trainer_page.dart`: protected six-section shell, profile, settings and sign-out.
- `lib/features/trainer/trainer_strings.dart`: English and Arabic labels/messages using the existing lightweight admin localization pattern.
- `test/trainer_auth_test.dart`: responsive UI, trainer management, routing and account-switch tests.
- `docs/training/phase-2.md`: this report and verification guide.

## Implemented behavior

The shared login has one identifier field, password and Sign in button, with no role selector or role-specific sign-in screen. An identifier containing @ uses Firebase email/password; other identifiers use member authentication. This selects credential transport only. The backend decides the authenticated role and access, and the router automatically selects the authorized dashboard. Member activation remains available. Enter an email before choosing Forgot password for email recovery; a membership number (or blank identifier) opens the existing member recovery flow.

Verified administrators can search trainers by name/email, create them, inspect their details and verification state, activate/deactivate them and send password setup instructions. Deactivation requires UI confirmation. There is no delete or role-change endpoint. Results are read in bounded pages of 50; a search page can be empty while Load more remains available.

Statuses are Pending setup, Pending email verification, Active, and Disabled. Pending setup means the backend has not yet received the first authenticated password session. A person who has reset their password but not yet signed in remains Pending setup. Verification and account activation are separate fields.

Trainer navigation contains Dashboard, Members, Workout Builder, Exercise Library, Program Templates and Profile. Dashboard/Profile show the authenticated trainer's details. Unfinished sections clearly say they will arrive later. Narrow layouts use a drawer; sufficiently tall wide layouts use a rail. Enlarged text and short tablets retain the scrollable drawer. Theme/language controls and sign-out are available in Profile; sign-out is also in the app bar.

## Secure setup and authorization

Creation reserves a normalized email hash and random UID in `trainerProvisioning/{hash}`. Only the reserved UID may be resumed. Existing Firebase accounts are never adopted, reset, changed into trainers or deleted. The role profile is created with a create-only transaction. If Firebase Auth succeeds but Firestore fails, retrying Create with the same name/email resumes the operation without another account.

A cryptographically random initial password is generated only in memory and never shown, returned or stored by this backend. The administrator UI requests a Firebase password-reset email after successful creation. The trainer chooses their password through Firebase's hosted action handler, signs in, and completes the existing email-verification flow. The backend does not generate or expose reset URLs. A durable setup marker is recorded only after a signed password-provider session reaches the backend; creation-time Auth metadata is not used as evidence of completed setup. See the [Firebase Auth REST email API](https://firebase.google.com/docs/reference/rest/auth/#section-send-password-reset-email).

`POST /admin/trainers/:uid/setup-email` checks that the UID is an active trainer and that the Auth email matches its profile. A durable 60-second per-trainer cooldown includes failed attempts. Firebase remains responsible for email limits and delivery. Email failure leaves the created account intact and exposes a retry message, not a credential.

Trainer requests verify revoked tokens, the current Firestore role/active state, any pending account operation, and the current Firebase Auth disabled/verified state. Admin routes retain their existing verified-active-admin middleware. Member APIs retain their existing active-member middleware. No trainer route can renew subscriptions, change member passwords, manage payments, delete members or modify administrator roles.

Status changes first mark the profile inactive and pending, then update Firebase Auth and revoke refresh tokens, and finally commit the requested status. Partial failures remain inaccessible. A two-minute operation lease rejects concurrent operations; after interruption, refresh Details and retry the same requested state. Opposite changes are blocked until the pending operation finishes. Fresh Auth checks also protect against external Auth/profile inconsistencies.

Navigation is recreated on account UID changes, disposing old screens/dialogs and their local data. Session-access responses carry the requesting UID. The trainer profile provider is scoped to UID and automatically disposed. Previously displayed role data cannot become the next account's dashboard while access is reloading.

No Firestore or Storage rule changes are needed for this phase. Trainer reads go through the backend; existing deny-by-default rules continue to deny direct trainer access to profiles and management records. No Cloud Functions, paid APIs, SMS, Storage dependency, booking or payment feature was added.

## Configuration and limitations

Before an approved deployment, configure `FIREBASE_WEB_API_KEY` on the existing backend to the same Firebase project's Web API key. The Firebase Auth email/password provider and password-reset/verification email templates must be enabled/configured. This phase does not alter those live settings or expose any private credential values. A subsequent presence-only check of backend/.env and the inherited process environment found FIREBASE_WEB_API_KEY absent in both; the remotely hosted backend environment was not inspected. If email configuration is missing, creation remains recoverable and delivery reports an error.

The sender uses the loopback Auth emulator when `FIREBASE_AUTH_EMULATOR_HOST` is set; it rejects non-loopback emulator hosts. Unit tests inject a fake sender and make no outbound mail requests. Production setup emails require actual provider configuration and inbox testing after approval. No live email delivery, physical-device testing or production deployment is claimed.

Unfinished training sections remain placeholders. There is no trainer profile editing, deletion, role conversion, automatic migration, or change to Phase 1 fixtures. A durable backend marker determines setup completion from a signed password-provider session; the app does not claim to observe the precise instant a password reset completes. Searches use bounded scans rather than a paid search service.

## Manual testing instructions

Use an authorized isolated staging environment or local emulators; do not create live test accounts without separate approval.

1. Sign in as the existing verified administrator. Open Trainers and confirm loading, empty/search, retry, and Load more behavior. Try a duplicate admin/member email: it must be rejected without changing that account.
2. Create a synthetic trainer with full name/email. Confirm Pending setup and successful mail-request feedback. If delivery is disabled, confirm the account still appears and resend remains available. Rapid resend should show the one-minute cooldown.
3. In a test inbox or the local Auth emulator, follow the password setup action, choose a password and sign in under Trainer. An unverified account must go to the existing verification screen. Verify and refresh to reach the trainer shell.
4. Confirm all six navigation sections, the four feature placeholders, profile identity, language/theme controls and sign-out. Repeat in Arabic/English, dark/light, narrow width, enlarged text and tablet size.
5. Try choosing Administrator when signing in with trainer credentials: the backend still sends the account to the trainer dashboard. Try direct `/admin` navigation and administrator APIs with a trainer token: access must be denied/redirected. Test a member against trainer APIs too.
6. In administrator Trainer details, cancel Deactivate first; the account must remain active. Then confirm it: existing trainer requests and sign-in must be rejected. Reactivate, sign in again and confirm verification is still required if not previously completed.
7. Test interrupted status updates: access must stay blocked; refresh and retry the same pending action after the two-minute lease. Retry interrupted creation with the same exact name/email; there must be one UID/profile.
8. Sign out and switch between accounts. No prior trainer name, list, dialog or dashboard should remain. Recheck member activation/recovery, subscription renewal and existing workout records.

Local automated commands from the project root:

```text
flutter analyze --no-pub
flutter test --no-pub
npm --prefix backend test
firebase emulators:exec --project demo-fitness-land --only auth,firestore "node backend/scripts/trainer-smoke.js"
```

The emulator script refuses non-demo projects and non-loopback emulator hosts. It creates only synthetic data in ephemeral emulators, and its own diagnostics omit passwords, tokens and email action codes. The Auth emulator may write its own synthetic action links to local emulator logs; keep those logs local and discard them after testing.

## Validation results

- Full Flutter suite after unified-login correction: 75 tests passed, including shared member/trainer/admin sign-in, both recovery paths and existing authentication regressions.
- Full backend suite: 62 tests passed, including seven new trainer test groups.
- Flutter analyze: no issues.
- Auth/Firestore emulator integration passed: resumable provisioning, password setup email/reset, verification, role isolation, direct Firestore denial, deactivation/token revocation and reactivation. No real inbox or live delivery was tested.

### Role-based authorization tests

Passed HTTP checks for admin/trainer/member isolation, current-role changes, active status, unverified accounts, forbidden member workout APIs and unavailable trainer features. Emulator checks also verified that trainer tokens cannot read protected Firestore records directly.

### Trainer provisioning tests

Passed duplicate-email protection for existing administrator/member accounts, create-only role profiles, concurrent creation, recovery after an Auth-success/Firestore-failure interruption, extra-field rejection and secret-free responses. Local emulators exercised the real setup-email/reset path.

### Account deactivation tests

Passed fail-closed ordering before Auth updates, interrupted-operation recovery, conflicting-operation rejection, Auth disabling, refresh-token revocation and reactivation. UI tests require confirmation and verify that cancelling does not disable the account.

### Unverified trainer access tests

Passed backend denial, session verification-required state, frontend verification-screen routing, and the local emulator verification action before entering the trainer API.

### Account switching and routing tests

Passed selector-free email login with backend-directed administrator/trainer routing, trainer redirects away from admin/member routes, administrator exclusion from trainer routes, UID switches without prior profile leakage, and sign-out. English/Arabic tests cover 320-pixel mobile and short tablet layouts at double text scale.

### Existing authentication regression tests

The full suites include existing administrator verification, member first-time activation, wrong-password errors, member recovery, sign-in/sign-out, credential-version checks, subscription renewal and historical workout tests. These passed with Phase 1 reference fixtures intact.

## Decisions and rollback

Implementation choices not individually specified: setup status is based on the first backend-authenticated password session; list/search pages scan 50 profiles; resends have a 60-second cooldown; interrupted status operations have a two-minute lease; mobile uses a drawer for the six trainer sections; a separate public Web API key setting enables Firebase's mail sender. These choices do not expand trainer permissions or introduce paid services.

No migration or production writes ran. Future rollout is additive: new trainer profiles and reservation documents only. For rollback, disable newly introduced trainer routes/UI and retain profiles/reservations for recovery. Do not delete accounts or records, convert roles, undo member renewals, or revert unrelated existing working-tree changes. A live rollback or deployment still needs the user's separate approval.

Stop after Phase 2. Phase 3 is not authorized by this change.

## Unified login verification — 30 November 2026

The earlier Phase 2 role selector did not meet the clarified unified-login requirement and was removed. Only one SignInPage remains. Existing activation and recovery screens are not additional sign-in screens. No backend authorization logic or Firebase configuration was changed by this correction.

Additional modified files: lib/l10n/app_en.arb, lib/l10n/app_ar.arb, and generated lib/l10n/app_localizations.dart, app_localizations_en.dart, app_localizations_ar.dart. The sign-in page, test/widget_test.dart, test/trainer_auth_test.dart and this report were also updated. Identifier-format detection is an implementation decision, never a source of authorization.

### Backend API key check

FIREBASE_WEB_API_KEY is **not configured** in the local backend/.env or inherited process environment checked in this session. Only presence booleans were output, never its value. This does not establish whether a separately hosted backend has the variable. An authorized operator must configure the matching Firebase project's Web API key in the backend environment and restart that backend before real setup-email testing. No environment settings were changed here.

### Rules and indexes for an approved rollout

- **No new trainer rules or composite indexes are required.** Trainers use the Express API; the local Firestore rules deliberately deny direct trainer database access. Admin SDK operations are authorized by Express middleware and bypass client rules.
- firestore.rules is the repository's required client-access baseline: active verified administrators and eligible members can access only their own permitted profile fields; other client collection access is denied. If the deployed rules differ, this file needs review and deployment in a separately approved rollout. The deployed version was not queried or changed.
- firestore.indexes.json contains the existing members collection composite index: status ASCENDING, expiresAt ASCENDING. Retain/deploy it if absent for existing membership queries. Trainer listing uses the normal role single-field index and document-ID ordering, with no new composite definition. Default single-field indexing must remain enabled for users.role.
- storage.rules has no Phase 2 changes or new trainer dependency; no Storage rule deployment is needed for this correction. Existing avatar rules belong to the existing application, not trainer onboarding.
- No Firebase rules, indexes, authentication settings, accounts or data were deployed/changed during this verification.

### Physical Android test procedure (requires separate authorization for Firebase writes)

This procedure is documented only; it was not executed. The current Android Firebase options target fitness-land-9c968. Changing API_BASE_URL does **not** redirect Firebase Auth to emulators. Therefore do not perform trainer creation/sign-in against this configuration under the current no-live-data restriction. Authentication itself can update Firebase account metadata. Use an explicitly approved test environment or obtain separate approval for a designated test trainer in this project. A fully emulator-backed Android bootstrap is not implemented; the existing backend emulator smoke test is the non-live integration alternative.

After that separate authorization:

1. Verify that the Android Firebase project, Node Admin SDK credentials and FIREBASE_WEB_API_KEY all refer to the same approved project. Ensure Email/Password authentication and password-reset/verification email templates are configured. Keep all service-account credentials on the computer/backend, never on the phone or in Flutter defines. Do not change billing or enable Storage for this test.
2. In backend/.env configure the API key securely, use the existing approved Admin SDK credential configuration, and start the updated local server from backend with `npm start`. It listens on port 3000 by default. Ensure no emulator host variables are accidentally inherited when testing the approved Firebase environment.
3. Enable Developer options and USB debugging on the physical Android device. Connect USB, accept the debugging authorization, and run `adb devices` and `flutter devices` from the project directory. Note the actual device serial.
4. Run `adb -s DEVICE_SERIAL reverse tcp:3000 tcp:3000`. Then run `flutter run -d DEVICE_SERIAL --debug --dart-define=API_BASE_URL=http://127.0.0.1:3000`. Replace DEVICE_SERIAL with the observed serial. The debug Android manifest permits local HTTP. The emulator address 10.0.2.2 does not work for this physical-device setup. Keep USB connected and the Node server running. For an already approved hosted backend, use its HTTPS URL instead and omit adb reverse.
5. On the shared login screen, enter the existing administrator email/password. Confirm automatic Admin Dashboard navigation, without a role control. Open Trainers, create a trainer with a unique controlled inbox and full name. Confirm Pending setup. If email delivery fails, retain the existing created trainer, fix the environment, and use Resend setup after the 60-second cooldown; do not create a replacement account.
6. Open the password-setup message in that inbox and set a new password. Do not copy its link into logs or screenshots. Sign out of the administrator in the app. On the same login screen enter the trainer email and new password. Confirm that an unverified trainer reaches the email-verification screen and cannot enter the dashboard.
7. Use Send verification email, open the verification email, and return to the app. Tap the verification-check action. Confirm automatic Trainer Dashboard navigation and profile name/email. Pending setup is cleared on the first backend-authenticated password session, so the administrator status may remain Pending setup until that first login; then Pending email verification until verified, then Active.
8. Check the six trainer navigation sections, labelled placeholders, Arabic/English, RTL/LTR, dark/light and small-screen layout. Confirm trainer access to administrator/member-management endpoints is denied (automated backend tests cover these permissions), and sign-out returns to the same shared login.
9. Sign in as administrator, search by name/email, open trainer details, cancel a deactivation once to confirm nothing changes, then confirm deactivation. Confirm Disabled status and trainer sign-in failure. For existing-session revocation testing use a second authorized client: deactivation must reject its next protected API request; an already painted screen may remain until a refresh. Reactivate if needed and require a fresh trainer sign-in. Never delete the trainer.
10. Regression-check an existing member using membership number/password and an existing administrator using email/password; confirm the correct dashboards and no previous account data after switching. Exercise member activation/recovery only with separately approved fixtures because those flows also write data. Finally stop the debug run/server and run `adb -s DEVICE_SERIAL reverse --remove tcp:3000`.

Physical-device behavior and real inbox delivery remain untested. Phase 3 has not started.
