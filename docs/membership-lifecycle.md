# Phase 4 — membership lifecycle

The current member authentication requirements remain unchanged: membership number and personal password, no member email or SMS. Admin accounts require verified email/password.

## Implemented

- Member Membership tab shows number, name, plan, status, activation state, start/end dates, remaining days and record timestamps in English/Arabic. In-app notices cover upcoming expiry, expiration, suspension/cancellation and future starts.
- Expired members can sign in and see their own safe subscription summary and a contact-the-gym renewal notice, while protected routes and database access remain blocked. Credential version, ownership and active-profile checks still apply before returning the summary.
- The client refreshes authorization once a minute while watched; background refresh keeps the current route until the updated access decision is available. Backend/rules enforce the actual expiration timestamp.
- Admins can configure up to 100 membership plans (ID, name, 1–366 days, enabled state) through the toolbar. Plan changes affect future renewals, never existing subscription dates. Legacy free-text plan IDs remain supported.
- Renewal accepts a configured plan or custom duration, snapshots the plan name, extends from the later of current expiry and now, and restarts an expired period from now. It preserves suspension/cancellation. A transaction writes renewal history and prevents the same request applying twice, including concurrent retries. Reusing a request with different details is rejected.
- Admin member actions display paginated renewal history and support cancellation/restoration. Date changes through generic PATCH are rejected; use the audited renewal action. Explicit spreadsheet updates retain their separate preview/confirmation/import audit workflow.
- Expiration reconciliation rereads every member in a transaction, marks expiration and calculates cleanup-review eligibility after **three UTC calendar months**, clamping month-end dates (November 30 → February 28/29). It never deletes accounts. Renewal clears eligibility; the worker rereads the latest dates before each write. Deleting records cannot be renewed or restored.

Dates follow the existing backend UTC convention. Imported expiration dates include that entire UTC date; `expiresAt` is the exclusive end timestamp. A remaining partial day rounds up. Admin details show cleanup-review eligibility; eligibility does not mean a scheduled deletion date.

## Files and dependencies

Backend additions: `services/membership-lifecycle.js`, `routes/plans.js`, `scripts/membership-lifecycle.js`, and lifecycle tests. Updated admin/member routes, access summaries, import plan-name handling, server registration and package scripts.

Flutter additions: `features/membership/membership_page.dart`, admin plan editor, renewal-history dialog and membership widget tests. Updated routing, access refresh, admin actions/strings and API methods. No new packages or security-rule permissions were introduced. Plan and renewal writes remain behind verified active-admin authorization; clients have no direct collection access.

## Safe scheduled job

Run from the backend directory using trusted application-default Firebase credentials:

```powershell
npm run membership:preview
npm run membership:reconcile
```

Preview is read-only. Reconcile marks expiry/eligibility and writes audit events; it does not call Firebase Authentication or permanently delete any data. The script uses bounded pages of 200 records and reports only aggregate counts. A trusted host scheduler can run reconcile daily after deployment and integration validation. Neither command was run against live Firebase, and no scheduler was installed during development.

Automatic permanent cleanup is deliberately deferred under the master prompt requirement: “Do not implement automatic permanent deletion until this phase is explicitly approved and tested.” Before enabling it, validate against Firebase emulators/staging, review retention requirements, and approve the concrete deletion workflow. Members remain recoverable through renewal in the meantime. The existing explicit admin delete action is separate.

## Local verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
npm --prefix backend test
```

Checks cover expiry boundaries, early/late renewal, duplicate/concurrent requests, plan validation, suspended and cancelled access, leap-year grace dates, renewed-record protection, private summary access, Arabic narrow-screen layout, plan editing and expired-member routing. Live Firebase integration, deployment, scheduling and full end-to-end testing remain for rollout/final testing. Out-of-app notifications belong to the later notifications phase; this phase uses in-app notices.

2026-11-09 local result: Flutter analysis reported no issues; all 17 Flutter tests and all 38 backend tests passed. Backend route/job syntax checks passed. No live Firebase data was changed.
