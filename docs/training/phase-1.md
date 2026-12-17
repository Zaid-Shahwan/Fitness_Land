# Training foundation — Phase 1

Scope: local reference transcription, typed contracts, catalog/registry structures,
default reference, unpublished Arabic drafts, ambiguity register and validation.
No UI, routes, authentication changes, Firebase writes, deployment or runtime
assignment behavior is introduced. Phase 2 requires separate user approval.

## Files created

| File | Purpose |
|---|---|
| `backend/data/training/sources.v1.json` | Five source filenames, authority and SHA-256 fingerprints |
| `backend/data/training/exercise-catalog.v1.json` | 30 canonical entries, including all nine existing IDs |
| `backend/data/training/equipment-registry.v1.json` | 37 actually observed equipment identifiers and row provenance |
| `backend/data/training/default-template.v1.json` | Official English reference: 25 placements, seven day slots, eight weeks |
| `backend/data/training/arabic-template-drafts.v1.json` | Four unpublished drafts, 123 rows including unprescribed abdominal rows |
| `backend/data/training/ambiguity-register.v1.json` | 34 open review issues, grouped where one issue affects many rows |
| `backend/services/training/reference-validation.js` | Pure bundle, template and prescription validators |
| `lib/features/training/domain/training_models.dart` | Typed Dart reference, equipment, program and performance contracts |
| `backend/test/training-references.test.js` | Backend reference and validation regression tests |
| `test/training_models_test.dart` | Cross-language contract parsing and malformed prescription tests |
| `docs/training/reference-transcription.md` | Human-readable source-row review tables |
| `docs/training/phase-1.md` | Scope, decisions, verification and migration/rollback strategy |

All twelve files are new. Existing source, routes, permissions, dependencies,
accounts and legacy workout records are untouched by this phase.

## Data semantics

- The backend JSON is the canonical reference data; Dart tests parse those same
  files. No duplicate client-side seed catalog is shipped. Data is not yet
  exposed through an API or bundled into the member app.
- `schemaVersion` is the format version; `revision` is the immutable content
  revision. `occurrenceId` distinguishes repeated uses of a catalog exercise.
- `approvedReference` means the user approved the English source. It does **not**
  mean deployed, published to members, medically individualized or assigned.
  All Arabic records are `reviewDraft`; publication validation rejects them.
- English sets and ranges are transcribed as printed. Rest stays a 60–120 second
  range. No exact rest default, target load, intensity, or equipment ID is invented.
  Pull-up/pulldown is one occurrence with two options and no implicit selection.
  Source instructions and all other printed guidance remain in `guidance`.
- Day 6/7 in English retain the choice of rest or active recovery. Day 4 in each
  Arabic sheet is OFF. Arabic days 6/7 are unspecified, not invented rest days.
- Arabic `sourceReps` preserves the printed left-to-right sequence. Executable
  `reps.kind` remains `unresolved` until execution direction is confirmed. Blank
  sets/repetitions stay null; the four-set/three-value forearm mismatch is preserved.
- Each Arabic source label and grouping stays on its row. Canonical exercise IDs
  are deliberately unresolved instead of creating duplicates for unverified local
  aliases. Catalog `aliases` supports their later reviewed mapping.
- Numeric equipment IDs are strings, entirely separate from nullable numeric
  `targetWeightKg` and actual performance. Clear readings have provenance in the
  registry, but `observed` is not a verified machine association. Catalog machine
  associations remain empty. Multiple IDs are supported by arrays.
- Uncertain handwritten digits remain in `equipmentAnnotation`, with
  `equipmentReadingStatus: uncertain`; they do not enter the registry. `31-10`
  remains `unresolvedMultiple`. No range of equipment IDs is generated.
- Superset descriptions remain intact in their source rows; they are not split
  into invented executable pairs. The general schema supports multiple occurrences
  with a shared `supersetId`; validation requires at least two on the same day.
- Fixed/range/per-set prescriptions, timed/distance targets, nullable weight,
  intensity, rest ranges and tracking capabilities support later selector UIs.
  A pyramid uses explicit per-set values; count must match sets.
- Existing catalog instructions are retained. New illustrations/instructions are
  explicitly pending the library phase. The illustration contract requires a local
  asset path, author and license. No copied reference artwork, external image
  service, paid API or new Cloud Storage dependency was introduced.
- Program/session classes are future contracts only. They separate assignment
  revision, ownership, lifecycle and actual performance from catalog metadata.
  They do not compute dates, transition programs or estimate calories/1RM.

## Remaining review work

See the JSON ambiguity register and source-row tables for exact locations:

- Cropped month headings on sheets A and D (no assumed month 1 or 4).
- Execution direction of Arabic sequences; blank abdominal prescriptions;
  absent rest durations and unshown days 6/7.
- Forearms in month 2: printed four sets against `15X15X15`.
- Uncertain red digits (including 48/49 and 51-like readings); `31-10` meaning.
- Local machine/exercise translations and associations, including `دفاش`,
  machine variants, grip/stance V notation and two combined superset rows.
- No separate Exercise Log reference image could be identified among the latest
  four attachments: all four are Arabic workout-program sheets. This does not
  block these foundations; log fields follow the approved functional requirements.
- New exercise instructions and original/licensed illustrations remain for Phase 3.

## Implementation decisions not individually specified by the user

These are reversible local modeling choices, not new permissions or product scope:

- Stable ASCII IDs; neutral sheet A/D IDs where month headings are cropped.
- Reuse legacy `row`, `raise`, `pressdown` where the English source matches them.
  Keep `squat` as the existing bodyweight exercise and use `compound-squat` for
  the unspecified compound source squat; do not silently change historical meaning.
- Normalize English Barbell Rows / Bent Over Rows to one catalog entry with both
  aliases and distinct occurrences. Preserve both source labels and prescriptions.
- English names without a specified apparatus keep `equipmentType: unspecified`;
  bilingual canonical labels are editorial translations, not claims of local aliases.
- No Arabic duration is inferred from the word “month”. Duration remains null.
- New catalog entries carry pending content flags and nullable difficulty/media.
  Their active field describes the catalog concept, not readiness for a member UI.

## Security, migration and rollback

This phase is filesystem-only and imports no Firebase client/Admin SDK. Validators
are not authorization middleware; later endpoints must re-check active verified
trainer roles, ownership and revisions. Passing reference validation does not
authorize a write or bypass review/publication permissions.

No live migration exists or ran. No security rules were deployed. All existing
admin/member authentication, activation, permissions and renewal behavior remain
as they were. No credentials, member data, account emails or secrets are in fixtures.

For later approved integration:

1. Validate fixtures and content flags; review each Arabic issue before publishing.
2. Build a read-only preview with stable IDs/revisions and a manifest of intended
   inserts. Test on local emulators; never use overwrite/upsert on unknown live IDs.
3. After applicable deployment approval, insert new revisions idempotently with
   create-only preconditions and a migration manifest. Preserve existing IDs,
   catalog records, workout history, accounts and membership data.
4. Initial assignment belongs in the later atomic activation transaction, guarded
   by an initialization marker and any existing program/history. Renewal never
   calls assignment. Backfill requires a separately reviewed preview.
5. Rollback future rollout by disabling new readers/writers and restoring previous
   pointers with revision preconditions. Retain assignment/log revisions; do not
   delete history to roll back. Never remove an initializer marker on renewal.

Phase 1 rollback requires no database operation: remove only these twelve newly
introduced files if requested. Do not revert the unrelated existing working tree.

## Validation

- Full Flutter suite: 61 passing tests (including four new contract tests).
- Full backend suite: 55 passing tests (including seven new reference tests).
- Flutter static analysis: no issues. Two initial brace-style findings were corrected.
- Final focused recheck: four Dart contract tests and seven backend reference tests passed.
- Tests cover source invariants, legacy IDs, immutable lists, malformed ranges,
  per-set mismatch, alternatives, unknown/unverified equipment, duplicate
  occurrences, invalid supersets and refusal to publish unresolved drafts.
- No live Firebase, emulator integration, device or visual UI tests are claimed
  for this data-only phase. Authentication/rule integration belongs to later phases.
