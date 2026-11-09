> Superseded authentication details: see [current membership-number workflow](member-number-authentication.md). Members no longer require email or activation codes; import accepts the gym export schema and optional email/plan fields.

# Admin dashboard and member import

## Implemented locally

The admin route now has responsive overview, members, import and history sections in English and Arabic. It reuses the existing theme and settings. Statistics use Firestore count queries; recent members and memberships expiring within seven days are shown separately.

Member tools support name/email/membership-number search, status filtering, pagination, details, name/phone/plan edits, renewal, suspension/restoration, code reissue for pending accounts and CSV export. Renewal adds days to the later of the current expiry or now, records a renewal event and accepts a stable request ID to avoid doubling a retried request. Activation-code reissue refuses accounts already provisioned or with an activation reservation in progress; those require reconciliation.

The old DELETE endpoint is not exposed in the new UI. Full subscription lifecycle, deletion consistency, automatic cleanup and migration of legacy accounts are still separate work.

## Import workflow

1. Pick a `.xlsx` or UTF-8 `.csv` file. The original bytes are parsed on the backend, after administrator authentication.
2. Select a worksheet. The first nonempty row is the header. Map each required field to a different column: membership number, full name, email, plan identifier, start date, expiration date. Phone and status are optional. Sample rows are displayed before preview.
3. Dates must be real Excel date cells or `YYYY-MM-DD`; ambiguous slash-formatted dates and unformatted Excel serial numbers are rejected. Membership numbers and phone numbers should be stored as text to preserve leading zeros. Plan identifiers accept letters/digits/underscores/hyphens. Status values, when mapped, must be `active`, `expired`, `pending_activation`, `suspended` or `cancelled`.
4. Preview validates required fields, duplicate rows, existing members and Firebase email accounts. Duplicate email/membership-number rows are all invalidated rather than choosing an arbitrary winner. Existing members with different emails cannot be updated through import. A preview never changes members.
5. Confirmation skips existing members by default. Updating them requires the checkbox and confirmation dialog; mapped name, phone, plan and subscription dates are replaced. Status changes only when mapped. UID, credentials and activation secrets are preserved. Unmapped optional phone/status fields are preserved for existing members; explicitly mapping an empty phone cell clears the stored phone.
6. Confirmation rechecks Firestore uniqueness, latest member fingerprints and Firebase email accounts. Each row's member writes, email reservation, private activation hash and result are committed atomically. Processing is limited to 20 rows per request; repeated requests cannot duplicate members. Successful rows survive a later outage. Resume from the same panel or open the import in history with the initiating administrator account.
7. New members remain pending activation, except imported suspended/cancelled memberships. Existing active accounts never receive regenerated codes automatically. Codes expire after seven days.
8. Reports distinguish imported, updated, skipped, invalid and failed rows. Preview and final CSV reports are downloadable. New plaintext activation codes appear only in the authorized confirmation response and the current UI session, and have a separate export. Codes are not persisted in report/history documents or logs. A lost response cannot recover plaintext; use explicit reissue for eligible pending accounts. Formula-like exported values are neutralized.

Expiration dates are inclusive calendar dates interpreted in UTC: an imported November 30 expiry becomes a December 1 midnight access cutoff. The original date is retained for display. Future-start memberships are blocked by the backend and proposed Firestore/Storage access rules until their start.

## Limits and operational setup

- 5 MB upload; 1,000 data rows in a single-sheet file, up to 10 sheets with a shared approximately 1,000-row budget; 50 columns; 500 characters per cell; 650 KB normalized workbook payload. Split larger workbooks before importing.
- XLSX ZIP preflight reads and caps actual decompressed content at 20 MB and 1,000 entries; encrypted files, VBA and external workbook links are rejected. Parsing runs in a worker with a memory limit, a 15-second timeout and two concurrent parser slots per backend process. Formulas/hyperlinks are never evaluated and are rejected if mapped.
- Uploads and previews expire in 30 minutes. Confirmed imports have a two-hour processing window. Configure Firestore TTL on `importUploads.expiresAt`; expired uploads are rejected even before TTL deletion. Import history intentionally retains private row reports; choose its retention policy before production.
- Search uses bounded server-side scans of at most 200 documents per request and returns at most 50 matches. A sparse search may require loading further pages. This supports legacy records without a backfill; a dedicated search index is a future optimization for very large datasets. CSV export follows all pages, capped at 10,000 matching members per export.
- History displays the ten most recent imports; per-import reports contain up to 1,000 rows. The initiating administrator owns preview/confirmation/resume; authorized administrators can read history/report results. All these collections remain denied to direct clients.
- Deploy the new backend, updated Firestore/Storage rules and the `members(status, expiresAt)` index in `firestore.indexes.json` together. Index creation may take time. No deployment or live data import was performed during implementation.
- Use Node.js 22 or newer for the patched dependency chain. Added exact-version dependencies: ExcelJS 4.4.0, csv-parse 7.0.3 and yauzl 3.4.0. Targeted overrides use UUID 11.1.1 under ExcelJS and rimraf 6.1.4 under Firebase Admin to resolve reported advisories. No Flutter dependency changes were needed.

## Checks and remaining validation

Import history now shows committed outcome counts (imported, updated, skipped, invalid and failed) for new imports. Each count is written atomically with its row result, so retries do not double-count. Older jobs without stored summaries still show processed/total and retain their downloadable reports. Missing or malformed upload expiry timestamps are rejected; expiry is checked again inside each row transaction so a processing window cannot be extended by an already-running request.

Focused local checks cover parser limits, a real generated XLSX file, Arabic CSV, date validation, duplicate detection, preview nonmutation, confirmation ownership, idempotency, stale previews, preservation of existing credentials, CSV escaping and responsive admin layouts. They use synthetic files and fake database/auth services. The actual gym workbook, live Firestore indexes/rules, native file-picker save dialogs, production authentication and end-to-end imports still need validation in the final testing phase.

Commands from the project root:

    flutter analyze --no-pub
    flutter test --no-pub
    npm --prefix backend test
    npm --prefix backend audit

Parser references: https://github.com/exceljs/exceljs, https://csv.js.org/parse/options/, https://github.com/thejoshwolfe/yauzl
