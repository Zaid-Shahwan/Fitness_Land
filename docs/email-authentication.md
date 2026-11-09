> Superseded authentication details: see [current membership-number workflow](member-number-authentication.md). Members no longer require email or activation codes; import accepts the gym export schema and optional email/plan fields.

# Email authentication implementation

## Local behavior

- Login and password reset use Firebase email/password authentication.
- Activation accepts registered email, the 32-character activation code, and a password (8–128 characters). The backend validates email/code, reserves a UID, provisions Firebase credentials, and atomically links the membership/profile and consumes the code. Passwords are never written to Firestore.
- A failed Firestore finalization keeps the reserved UID and code for retry. A crashed reservation unlocks after 60 seconds. Retry with the original password: retries do not reset a previously created password. After a lost successful response, use normal sign-in/password reset. If the code expires during a partial failure, an administrator must reconcile the reserved UID before reissuing a code. Do not delete/recreate accounts blindly.
- Existing pending members with legacy hashes in their member documents can activate. Duplicate normalized emails fail closed for administrator correction.
- Existing activated membership-number accounts are NOT automatically migrated. Their UIDs and records are preserved. A trusted migration must reconcile users, email ownership, member IDs, and existing Firebase accounts; do not turn legacy hashes into new plaintext passwords or automatically merge identities.
- New activation secrets live in private memberActivations documents. memberEmails reserves normalized emails using a SHA-256 document key. Activation counters use authRateLimits (30 attempts/IP and 10/email per 15 minutes), shared across backend instances. No proxy headers are trusted by default; configure a precise trusted proxy topology before deployment rather than trusting all forwarded addresses.
- Unverified users see verification/resend/sign-out controls. The 60-second resend UI/repository cooldown complements Firebase's own service quotas; it is not a cross-device security boundary.
- Verified accounts must pass GET /auth/session. Members need an active, unexpired linked membership with matching UID/email. Administrators need a trusted active admin profile. The response exposes only selected membership fields.
- Membership documents, legacy credentials, activation secrets, indexes and counters are denied to clients by the proposed Firestore rules. Profile data is read through the backend. Role changes are backend-only. Storage rules check verified email and active membership/profile.
- The legacy custom-token login and activation-check endpoints are removed. The obsolete phone verification page/route is removed. No SMS flow remains.

## Deployment prerequisites (not performed)

1. Enable Firebase Email/Password sign-in and verify email templates, authorized domains and the default hosted email action handler. Expired/invalid links are handled there; the app lets users request a replacement and recheck their status.
2. Back up and reconcile existing membership-number accounts and duplicate/mixed-case emails before rollout. Existing admin accounts must have verified emails and trusted users/{uid} role=admin, isActive=true.
3. Deploy the backend and rules together. firebase.json now names the local Firestore and Storage rules. Review Storage's cross-service Firestore permissions when enabling those rules. No rules or account changes have been deployed by this implementation.
4. Configure Firestore TTL for authRateLimits.expiresAt to clean expired counters. Time checks enforce limits without relying on immediate TTL deletion.
5. Use HTTPS for production: flutter build apk --dart-define=API_BASE_URL=https://YOUR_BACKEND. Release configuration rejects HTTP. Development defaults to Android emulator localhost routing (10.0.2.2:3000); physical devices and web need their own backend URL.
6. Reuse verified/member authorization for every future protected backend feature; UI redirects alone are insufficient. Membership renewal/deletion consistency and activation-code reissue management belong to subsequent admin/lifecycle work.

## Verification scope

Local targeted checks cover activation validation, duplicate emails, code consumption, retry recovery, membership expiry/suspension, email verification middleware and Flutter routing. They use fake services, not production Firebase. Full Firebase-emulator rule validation, real email delivery, live account migration, devices, upload flows and end-to-end testing remain for the final testing phase.

Commands from project root:

    flutter analyze --no-pub
    flutter test --no-pub
    npm --prefix backend test

References: https://firebase.google.com/docs/auth/admin/manage-users and https://firebase.google.com/docs/auth/flutter/manage-users
