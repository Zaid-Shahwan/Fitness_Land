# Membership-number sign-in (current workflow)

This supersedes the email-based member activation and activation-code registration designs. Administrators retain their existing verified Firebase email/password sign-in.

## Member workflow

1. Admin adds/imports a member. No member email or messaging service is required.
2. The member enters their membership number in both the ID and temporary-password fields.
3. The backend checks that the record exists and has not been activated. It returns only `setupRequired`, never an authenticated token at this stage.
4. The member must create and confirm a personal password (8–128 characters, different from their ID). Setup atomically writes the password credential and profile link. Repeated or concurrent setup cannot overwrite it.
5. Subsequent logins require membership number plus personal password. The membership number no longer works as a password.

The client explicitly accepted the possibility of someone who knows a member's ID claiming the account before its owner. This initial step proves knowledge of the ID, not ownership of a phone/email.

Passwords use salted scrypt hashes in the private `memberCredentials` collection. No plaintext passwords are stored. Firebase custom tokens are issued only after checking the personal password. Tokens carry a credential version checked against the trusted user profile by the backend and proposed Firestore/Storage rules. Membership suspension, expiry, future start dates and inactive profiles continue to block access. Request limits cover setup, login and reset.

## Password recovery and existing accounts

After checking the member's identity, an admin can issue a one-time reset code from member actions. It expires after one hour. Reset consumption and password replacement are atomic. Replacing the credential version invalidates old member sessions without depending on client logout. Reset codes are distinct from first-time setup and are never normal login passwords.

Existing accounts with a UID do not regain the temporary ID password. Older email/custom-token credentials are not automatically accepted by the new member login. An administrator must use the reset workflow to enroll those accounts in the new credential format after identity verification. No live migration was performed.

## Member administration and sample import

The admin UI supports manual add, search, edit, renewal, suspension, deletion and reset-code issuance. Manual creation does not require email or plan. Deletion first marks a member inaccessible, deletes their Firebase identity, then removes the member, credential and reset records. A failure can be retried; `deleting` records cannot be restored, renewed or updated. Administrative renewal/audit history is retained; this is not the automatic three-month deletion policy.

The known gym CSV schema is adapted on the backend: BARCODE is kept as text, full name combines FIRSTNAME/MIDDLENAME/LASTNAME, dates are explicitly DD/MM/YYYY, TERMINATED becomes expired, and OK becomes active (or pending account setup for a new member). Short IDs are allowed. CUSTOMER_CUSTOM_TYPE is retained as member category, not assumed to be a plan. No email or plan is invented. Generic spreadsheets still use column mapping and ISO date validation. Import no longer generates activation codes.

## Rollout and checks

Deploy backend, app, Firestore rules, Storage rules and required indexes together before production use. No cloud deployment, live deletion or live import has been performed. Configure service-account permissions for Firebase custom-token signing and HTTPS for the release backend. Private credential/reset/setup collections must remain inaccessible to clients.

Targeted local tests cover initial setup gating, replay/concurrency, wrong credentials, partial provisioning recovery, password reset, stale sessions and the admin/import UI. Full emulator rules validation, live Firebase integration and real-device file dialogs remain pending.

Commands: `flutter analyze --no-pub`, `flutter test --no-pub`, `npm --prefix backend test`.

Local phase checkpoint (2026-11-09): analysis passed with no issues; 14 Flutter tests and 29 backend tests passed. Admin coverage checks verified-email and active-role enforcement, strict bearer parsing, revocation checking, and refreshing backend access after email verification even without another auth-stream event. Email verification confirms the admin address once; it is not a per-login email OTP. Live email delivery and end-to-end Firebase checks remain pending for the final testing phase.
