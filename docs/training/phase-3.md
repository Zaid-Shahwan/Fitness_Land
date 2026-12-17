# Phase 3 implementation and validation — 30 November 2026

## 1. Scope and implementation

Extended the existing Flutter/Riverpod application and Node/Express backend. Added a functional trainer Exercise Library, equipment review interface and versioned Program Templates, plus shared design, spacing and navigation improvements. The shared login and backend-directed account routing remain unchanged. No Phase 4 assignment, member activation changes, complete Workout Builder, account migration, deployment or live Firebase write was performed.

Stages A–F were implemented incrementally: code/baseline audit, navigation/design foundation, shared existing-screen improvements, library/templates, request/startup optimization, and regression/emulator/layout validation. Physical-device rendering and performance acceptance remain outstanding; automated checks are not evidence of 60 FPS.

## 2. Files created or modified by this scope

Paths below are relative to `C:/Users/MCC/AndroidStudioProjects/fitness_land`. The workspace already contained extensive uncommitted Phase 1/2 and member functionality. This list describes this task's edits, not every file in `git status`.

Created:

- `backend/data/training/exercise-catalog.v2.json` — expanded bilingual catalog; v1 remains intact.
- `backend/services/training/library.js` — bounded reads, validation, duplicate reservations, equipment review and immutable revisions.
- `backend/routes/training.js` — protected trainer library/template/equipment API.
- `backend/scripts/training-import.js` — offline preview and explicit insert-only import.
- `backend/scripts/training-import-smoke.js` — demo-only repeat-import verification.
- `backend/test/training-library.test.js` — six functional/security test groups.
- `lib/shared/widgets/workspace_design.dart` — navigation, motion, headings and skeletons.
- `lib/features/training/training_labels.dart` — English/Arabic interface labels.
- `lib/features/training/training_library_page.dart` — lists, search, filtering, detail, picker and revision history.
- `lib/features/training/training_editor.dart` — exercise, equipment and template editors.
- `test/training_library_ui_test.dart` — model compatibility, layout, request count and editing regressions.
- `docs/training/import-preview.json` — offline digest and intended document paths.
- `docs/training/screenshots/library-en.png`, `library-ar.png` — rendered widget-fixture previews.
- `docs/training/phase-3.md` — this report.

Modified (some existed as untracked files before this scope):

- `backend/server.js` — mount protected routes; bounded 256 KB training JSON payload, existing limits elsewhere retained.
- `backend/scripts/trainer-smoke.js` — real local Auth/Firestore Phase 3 integration and HTTP timings.
- `lib/core/theme/app_spacing.dart` — shared card/page/section spacing.
- `lib/core/theme/app_theme.dart` — surfaces, card gaps, dialogs, sheets, chips, snackbars and transitions.
- `lib/features/admin/admin_design.dart` — spacing and reduced-motion-aware real-data counters.
- `lib/features/admin/admin_page.dart` — lazy History request and retained visited panels.
- `lib/features/profile/profile_page.dart` — breathing space between profile sections.
- `lib/features/trainer/trainer_page.dart` — six direct bottom destinations and functional Library/Plans.
- `lib/main.dart` — independent preferences and Firebase initialization run concurrently.
- `lib/shared/widgets/brand_logo.dart` — device-pixel-aware image decode height.
- `lib/services/firebase/admin_api_service.dart` — training request adapter and 20-second read timeout; mutation timeout retained.
- `test/admin_test.dart` — lazy History regression.
- `test/trainer_auth_test.dart` — bottom navigation replaces rejected drawer assertions; existing authorization checks retained.

The original catalog, nine historical exercise IDs, Phase 1 models, source fixtures, transcription, ambiguity register and existing workout records were not rewritten.

## 3. Before/after interface changes

Previously: zero default card separation, crowded Profile sections, large trainer workspace header, drawer-only trainer navigation, and library/template placeholders. Now: shared 12 dp card gaps, 16 dp page padding, 24 dp section spacing, compact trainer branding, coherent light/dark surfaces, accessible loading/retry/empty states, filter controls, exercise details and visible source plans.

Shared theme improvements apply to existing administrator/member screens without replacing their business logic. Admin cards use the shared spacing and real-data counters; Profile has a distinct section gap. This is a shared visual refinement, not an independently redesigned layout for every legacy page.

Previews: [English light](screenshots/library-en.png), [Arabic dark](screenshots/library-ar.png). These were rendered from test fixtures at 320×740 logical pixels, not captured on Android. Test capture used a locally installed font substitute; actual device typography can differ. Both previews were visually inspected.

## 4. Navigation

Removed trainer drawer and hamburger. Home, Members, Builder, Library, Plans and Profile remain directly visible in a safe-area bottom bar; there is no More menu. Selected indicators use brand blue, labels are single-line, and controls have at least 48 dp touch height. Visited pages retain state in an IndexedStack; Library/Plans are created on first visit. Refresh, profile settings and sign-out remain available. Members and Builder remain clearly labelled future-phase placeholders.

## 5. Motion

Added 220 ms content entrances and selection changes, shared fade route transitions, and animation of actual dashboard values. Reduced-motion preference disables the custom animations. Existing Material interaction/expansion/dialog behavior is retained. Skeletons deliberately use static blocks, avoiding perpetual shimmer/repaint work. Ordinary rebuilds do not restart entrance animation. No new animation dependency or long-list stagger was introduced.

## 6–7. Exercise Library and catalog size

96 exercises: the original 30 plus 66 additions covering every requested category and equipment type. All nine historical IDs remain intact. Records support bilingual names/instructions, aliases, primary/secondary muscles, equipment type, verified machine associations, difficulty, tracking, active status and review flags. The detail API is parsed through Phase 1 typed contracts.

Trainers can search, filter, inspect, create, edit and deactivate. Deactivation retains IDs and revisions. Bilingual normalized name plus equipment type reservations prevent concurrent exact duplicates; this is not semantic synonym detection. Distinct machine/grip variants are separate records. Aliases can be reviewed and added by trainers.

Illustrations use an explicitly labelled bundled Material equipment-icon fallback (Apache-2.0), not anatomical demonstrations or downloaded images. No paid APIs or new Storage dependency. Movement instructions are general cues; machine-specific details and flagged associations still require trainer review.

Lists scan at most 50 records per request. Search/filter applies to each bounded page; use Load more to search subsequent pages. This avoids downloading whole Firestore collections, but is not a server-wide full-text search index.

## 8. Equipment registry

All 37 observed gym equipment IDs are available in the registry with original evidence and review state. Trainers can supply bilingual labels, review notes and exercise associations and mark a machine verified. Unknown IDs and unverified exercise associations are rejected. Handwritten red numbers remain equipment identifiers, never inferred weights. Registry edits have immutable revisions.

## 9. Original schedules and templates

Plans lists the official English GYM PLAN and all four Arabic source drafts (123 rows), alongside subsequent trainer-created records. Cards expose known goal/duration, training/rest counts, exercise counts, draft/published state, Preview, Review and Duplicate. Unknown information stays unknown.

The official reference retains eight weeks, five training days, two rest/active recovery days, 25 placements, sets/ranges, pull-up/pulldown alternatives, warm-up/progression and 60–120-second guidance. No automatic assignment occurs.

Editors support predefined goals/splits/day types, exercise selection, sets, fixed/range/per-set repetitions, timed/distance targets, rest choices and row ordering. Trainers can create, duplicate and save new revisions. Original source labels, repetition strings, machine annotations and source revision remain accessible. Revision history shows the latest 20 saved revisions plus original source revision 1; older revisions remain addressable by API.

Publication is a separate explicit action. Unresolved flags, unspecified days, incomplete prescriptions, inactive/flagged exercises or unverified machine associations block publication. Exercise/equipment dependency revisions are checked again inside the transaction to prevent concurrent-change races. Publishing a template does not assign it or modify a member.

## 10. Remaining reference ambiguities

The original ambiguity register's 34 open review issues are preserved. See `backend/data/training/ambiguity-register.v1.json` and `docs/training/reference-transcription.md` for exact source locations. Missing/unclear month labels, handwritten readings, exercise variants, repetition order and unspecified days were not invented. The legacy bridge-ID/Bird Dog naming mismatch and generic equipment variants carry catalog review flags. All five source templates initially appear as unpublished drafts pending explicit review; the approved-reference source metadata is preserved separately from publication status.

## 11. Performance changes

- Preferences load concurrently with essential Firebase initialization; authentication checks still gate protected content.
- Admin History is deferred until its tab is opened.
- Trainer pages retain local tab state; returning to Library does not refetch it.
- Search is debounced 300 ms; stale responses are ignored; no automatic retry loop.
- Existing content remains visible during refresh; changed records invalidate their owning list.
- Details load on demand; template lists exclude large day arrays.
- Firestore reads are bounded and use batched getAll; no new real-time listeners.
- Independent referenced exercise/equipment lookups run concurrently.
- Logo decode dimensions match display size; equipment icons require no network image fetch.
- UI data is scoped to the current account's widget lifecycle; authorization always uses fresh backend checks.

## 12. Actual measurements and limits

Environment: Windows development host, Flutter 3.38.5/Dart SDK, Node v25.9.0, local loopback Auth/Firestore emulators. Timing varies with host load.

| Measurement | Before | After / evidence |
| --- | --- | --- |
| Admin History requests on dashboard open | 1 eager request, source audit | 0; first History visit 1; return still 1, widget test |
| Library return-tab request overhead | No functional library existed | 0 additional requests after returning; refresh adds 1 |
| Three rapid search edits | No functional library existed | 1 request after debounce, widget test |
| Offline reference load | 11.6563 ms | Not directly comparable to HTTP library requests |
| Offline reference validation, 100 runs | median 0.1232 ms, p95 0.4862 ms | Functional validation retained; not app startup timing |
| Original complete reference payload | 109,256 bytes | Five template summaries 1,881 bytes; content differs, not a like-for-like speedup |
| New catalog HTTP endpoint, 11 requests | Not available | First 39.5007 ms; warm sample order-statistic median 40.5779 ms; maximum 46.7876 ms |
| First 50-exercise response | Not available | 50,448 bytes with bilingual instructions |
| Catalog overlay reads | Not available | First page 50 document lookups, second 46; additional auth/profile checks remain |

The reported warm value is the sorted warm sample at index 5 (the upper middle value for ten samples), not the mean of the two middle values. These are local end-to-end backend measurements, not production latency or Firestore billable-usage measurements.

No new physical Android profile session, Flutter DevTools frame trace, startup/time-to-first-usable measurement, auth-to-dashboard measurement, rebuild trace or memory profile was performed. A device was detected but the application still targets live Firebase; changing the API URL alone does not isolate client Auth. Therefore no 60 FPS, startup speedup, memory reduction or production quota claim is made. The user's prior physical Phase 2 success is acknowledged but is not Phase 3 device validation.

## 13. Validation results

- Flutter analyze: no issues (5.1 seconds in final run).
- Full Flutter suite: 85 passed, approximately 13 seconds; baseline 75 passed approximately 12 seconds. Test runtime is not application performance.
- Full backend suite: 68 passed, 0 failed, 5,799.6489 ms final run; baseline 62 passed, 3,692.7159 ms. Different test counts/workloads make this unsuitable as a performance comparison.
- Demo Auth/Firestore integration: passed provisioning/setup/verification, role isolation, protected direct-Firestore denial, library pagination, five source templates, immutable revisions/conflict handling, deactivation/token revocation and reactivation.
- Demo import integration: passed preview digest, insert-only behavior and second import inserting 0/skipping all 138 documents (96 + 37 + 5).
- Navigation/request tests: six direct destinations, retained Library state, debounce, refresh and lazy admin History passed.
- Layout/accessibility checks: English/Arabic, RTL/LTR, light/dark, 320-pixel width, double text scaling and minimum navigation target size passed. This is not a full TalkBack or WCAG audit.
- Existing authentication, member activation/recovery, subscription, account-switching, historical workout and Phase 1 validation tests remained passing.
- New backend cases cover malformed data/unsupported fields, concurrent duplicate reservations, source preservation, equipment verification, publication gating, revisions and trainer-only authorization.

Reproduce locally:

```powershell
flutter analyze --no-pub
flutter test --no-pub
npm --prefix backend test
firebase emulators:exec --project demo-fitness-land --only auth,firestore "node backend/scripts/trainer-smoke.js && node backend/scripts/training-import-smoke.js"
```

Use a compatible Java runtime for the emulators. Emulator Auth may produce synthetic action links in local logs; do not publish those logs.

## 14. Security and Firebase compatibility

Every training route uses existing current-role/active/verified trainer middleware and revoked-token verification. Administrators and members cannot use trainer endpoints. Payloads and fields are bounded/allowlisted; roles and ownership cannot be changed through library editors. There is no delete, subscription, credential-management, payment or member-assignment API in this scope. Mutation transactions use optimistic revisions and immutable history.

Firebase Spark remains unchanged. No Cloud Functions, paid APIs, SMS, member-email authentication or new Storage usage. Training data is private to Express/Admin SDK; client Firestore rules continue denying these collections. No secret, password or reset URL was added to application logs. Existing account-specific cache clearing is retained.

## 15. Physical Android manual acceptance

These steps have NOT been executed for Phase 3. The user reports prior Phase 2 device authentication success. Under the current no-live-write restriction, use local automated emulators; a complete emulator-backed Flutter bootstrap is not part of this change. Obtain separate authorization before testing writes against an approved Firebase project.

After that authorization:

1. Confirm Android Firebase options, backend Admin credentials and backend Web API key target the same approved project. Never embed Admin credentials in Flutter. Start the updated backend with `npm --prefix backend start`.
2. Connect USB, enable USB debugging, authorize the host; run `adb devices` and `flutter devices`. Record the device serial.
3. Run `adb -s DEVICE_SERIAL reverse tcp:3000 tcp:3000`, then `flutter run -d DEVICE_SERIAL --debug --dart-define=API_BASE_URL=http://127.0.0.1:3000`. Replace the serial; retain USB. For an approved hosted backend use its HTTPS URL instead.
4. Sign in on the single shared screen as a verified active trainer. Confirm Home/Members/Builder/Library/Plans/Profile, no drawer or role selector; check refresh and sign-out.
5. Open Library, search English/Arabic names and aliases, filter muscles/equipment, load subsequent pages, inspect instructions/review flags. Create a synthetic exercise, attempt a duplicate, edit it, deactivate it and inspect its original revision. Use only separately approved test data.
6. Open Equipment; inspect source evidence. Verify an association only after checking the actual machine. A guessed number must not become a weight or a verified association.
7. Open all five source plans. Check the English 25 placements/eight weeks/alternatives/guidance and the Arabic source labels/repetition strings/red machine annotations. Duplicate a plan, reorder/edit rows, save and inspect the original revision. Confirm unresolved publication is rejected. Do not assign a plan.
8. Switch English/Arabic, dark/light, portrait/landscape and large text. Check keyboard scrolling, focus, TalkBack labels, dialogs, errors/retry and bottom safe areas. Return among tabs and confirm scroll/search state is retained.
9. Regression-check administrator Trainer Management, member number login, membership/subscription/profile/history. Switch accounts and verify previous account data disappears. Deactivation testing requires authorization and a second client; the next protected trainer request must fail.
10. For measured performance use an approved environment and profile build (`flutter run --profile -d DEVICE_SERIAL --dart-define=API_BASE_URL=APPROVED_HTTPS_URL`), connect DevTools, record multiple cold/warm startups, authenticated routing, frame timings while scrolling/switching, rebuilds and memory snapshots. Compare equivalent workloads/builds; capture HTTP counts separately. Do not assume the debug manifest's local HTTP allowance applies in profile/release.
11. Stop the run/server and remove USB forwarding with `adb -s DEVICE_SERIAL reverse --remove tcp:3000`.

## 16. Production rollout and preview-first import

All production actions require separate user approval. No action below ran against production.

1. Review this diff alongside existing Phase 1/2 changes and back up/export the relevant training collections before an authorized rollout. Preserve all user/member/workout collections.
2. Deploy the reviewed Node backend and Flutter build together through the existing process. Backend bundled references make the five plans/catalog visible without automatic Firestore seeding.
3. No new Phase 3 Firestore rules or composite indexes are required. Keep default indexing on `custom` and revision fields. Retain the existing `members(status ASC, expiresAt ASC)` composite index. If production client rules differ from the repository baseline, review/deploy separately; deployed rules were not queried. No Storage rule deployment is required by Phase 3.
4. Optional import: first run `node backend/scripts/training-import.js` offline and review its counts, paths and digest against `docs/training/import-preview.json`.
5. Only after explicit production import approval, use trusted operator credentials and the approved project: `node backend/scripts/training-import.js --apply --project=APPROVED_PROJECT --digest=EXACT_REVIEWED_DIGEST --approved-production-import`. The flag records operator intent; it does not substitute for approval. Keep credentials out of shell arguments/logs and ensure emulator variables are not accidentally mixed with production configuration.
6. The import creates missing documents only, skips existing IDs, never overwrites revisions and can be retried after interruption. It does not create accounts, alter activation, assign programs or publish drafts.

## 17. Known limitations

- Physical-device performance, TalkBack and final on-device visual acceptance remain outstanding.
- Equipment icons are fallbacks, not exercise-specific anatomical art.
- Source ambiguities need human trainer review; publication is intentionally blocked until resolved.
- Bounded search may require Load more; no full-text service or automatic background sync.
- Revision chooser exposes the latest 20 plus source; older revisions remain stored/API-addressable.
- No Phase 4 assignment/member-program migration; Members/Builder remain placeholders.
- Shared design improvements do not constitute bespoke redesigns or measured performance improvements for every legacy screen.

## 18. Rollback

Rollback only this reviewed deployment's UI/backend changes; do not reset the whole dirty working tree or revert unrelated member/Phase 1/2 work. Disable the new training route mount and restore the prior trainer UI/backend version as a matched release. Retain training documents, duplicate-key reservations and immutable revisions for forward recovery. No account, membership, subscription or workout deletion is needed. Restore a previous content state through a new reviewed revision, not destructive history deletion. Live rollback operations still require approval.

## 19. Implementation decisions made without separate confirmation

Routine choices within the approved scope: 96-record catalog; v2 additive fixture; 50-record scan pages; 300 ms search debounce; 220 ms custom motion; 20-second GET timeout; static skeletons; Material icon fallback; transaction-backed bilingual duplicate keys; optimistic revisions; latest-20 history chooser; all source plans initially unpublished; no automatic production import; document-backed custom records layered over bundled references. Existing `AppSpacing.md` stays 16 dp for compatibility, with a dedicated 12 dp card-gap token.

No Phase 4 work was started. Approval is required for production rollout/import and later phases, not inferred from passing tests.
