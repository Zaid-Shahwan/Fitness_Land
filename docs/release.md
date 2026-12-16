# Fitness Land release

## Local checks

From the project root, run `flutter analyze --no-pub`, `flutter test --no-pub`, `npm --prefix backend test`, and `npm --prefix backend audit --omit=dev`. Use `firebase emulators:exec --project demo-fitness-land --only auth,firestore,storage "node backend/scripts/release-smoke.js"` for the account lifecycle and rules checks. The script requires loopback emulators and the named demo project. It creates synthetic records in an ephemeral database.

## Backend and Firebase

Use Node 22 or newer. The Docker build context is the backend directory: `docker build -t fitness-land-api backend`. The image runs as the node user on `PORT` (8080 by default). Supply a managed Firebase service identity using application-default credentials. Configure its Firebase project and grant the permissions used for Firestore, Authentication user management and custom-token signing. Keep credentials outside the source tree and image. Terminate TLS at the hosting service.

Set `NODE_ENV=production` and `WEB_ORIGINS` to the comma-separated HTTPS origins hosting the Flutter app. Native apps can call the API directly. For a reverse proxy, configure `TRUSTED_PROXY_CIDRS` only with the deployment's actual proxy addresses and ensure the proxy overwrites forwarded headers. Verify client-IP rate limiting from behind that proxy.

Enable email/password for administrators, configure Firebase authorized domains and the verification-email template, and provision the first administrator through a trusted account-management process. Verify Storage availability for private profile pictures. Deploy the checked-in Firestore rules, indexes and Storage rules with the matching app and API. Verify the required indexes are ready.

## Client builds

- Android: configure the owner's upload keystore in the ignored `android/key.properties` using `storeFile` (absolute or relative to android), `storePassword`, `keyAlias`, and `keyPassword`. Run `flutter build appbundle --release --dart-define=API_BASE_URL=https://YOUR-API-HOST`. Without upload credentials the release bundle is unsigned. Verify the certificate against the Play Console upload certificate before submitting.
- Web: run `flutter build web --release --dart-define=API_BASE_URL=https://YOUR-API-HOST`. Firebase Hosting configuration serves `build/web` with Flutter route fallback. Rebuild with the real HTTPS endpoint before publishing.
- iOS: on macOS, select the signing team for Runner, confirm the Firebase registration for `com.FitnessLand.fitnessLand`, run `flutter build ipa --release --dart-define=API_BASE_URL=https://YOUR-API-HOST`, then install through TestFlight for device validation.

The local compilation check uses the reserved address `https://verification.invalid`. Those artifacts are for build verification only. Run signed-device and browser checks against staging, including administrator verification mail, private photo upload/download, imports, member password recovery and renewal.

## Operations and recovery

Monitor the public `/health` endpoint and backend HTTP 5xx rate and latency. `/firebase-health` checks database access and requires a verified administrator. Backend failures emit route, status and duration without request bodies. Configure hosting alerts for repeated failures and job errors. Review request volume, Firestore usage and rate-limit rejections after launch.

Before a release or bulk import, save the prior app/backend revision and deployed rules/index configuration. Configure restricted-access Firestore backups, Firebase Auth exports and Storage recovery appropriate to the gym's retention period. Treat credential hashes, reset records and health measurements as sensitive. Rehearse a restore into a separate staging project, checking profile UID links, credential versions, renewals and private files before changing production data. Roll back app, API and rules as a compatible set.

Schedule `npm run membership:preview` first. After validating counts in staging, the existing `membership:reconcile` job can mark eligibility. Permanent automatic deletion requires a separate tested and approved workflow.
