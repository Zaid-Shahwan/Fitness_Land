# Official plan and restricted library correction — 1 December 2026

This correction supersedes the generic trainer-selection policy in the Phase 3 report. It does not implement assignment or Phase 4.

## Catalog audit

- Existing records retained: **96**; no catalog record or historical ID deleted.
- Source-supported IDs eligible for trainer selection: **56**, provided the current record is active.
- Excluded IDs: **40**, including **17 official-default-only IDs** and 23 other records without a sufficiently precise Arabic source association.
- Four source schedules: **123 rows**, **94 distinct category/name combinations**. **38 combinations remain unmapped for review**, not invented or silently merged.
- Names displayed in Arabic are the exact associated source labels. Existing English translations are retained for supported matches.
- The conservative mapping deliberately does not equate a generic default exercise with a more specific local machine/grip variation. For example, a generic lat-pulldown remains internal while the explicitly sourced wide-grip variant is selectable. Generic “معدة”/“سواعد”, unclear machine descriptions and combined superset rows are not invented as single exercises.

See [the full audit](restricted-catalog-audit.json) for every eligible ID, exact Arabic label, English name, source occurrence, equipment observation, excluded ID and unresolved label. The policy lives in `backend/data/training/trainer-eligibility.v1.json`; source association changes require a reviewed code/content update, not a trainer-entered name or eligibility flag.

## Enforcement and preserved content

The backend restricts list/search results and every personalized-template save, including drafts and duplicates. Free-text exercise creation is forbidden; existing source identities cannot be renamed into unrelated movements. Custom template row labels derive from approved source names. Old custom catalog records remain stored but cannot become selectable. Client-submitted eligibility/source fields are not accepted. Inactive records are excluded and rejected on new template saves. Read-only access to historical/internal records remains available.

The official English source remains internally complete and read-only. Its exact bundled image is still the visual preview, without duplicate generated day cards. All four Arabic original images are bundled and available under “Original source image” on the corresponding template, including duplicates retaining that source. The image viewer supports full-screen pinch zoom and panning without cropping, theme tinting, translation or modification. SHA-256 tests verify all five assets against the original source manifest. Source data and revision history remain intact; cropped month headings remain unresolved.

Duplicating the English plan does not grant access to default-only exercises: unsupported rows must be replaced with eligible selections before saving a personalized copy. The four Arabic drafts can still be copied/saved with unresolved rows, but cannot be published until required review is complete.

## Equipment

All 37 registry entries remain. Bundled registry records are observed, **not verified**; therefore initially there are **zero verified selectable equipment associations**. No production registry was queried. Clear handwritten observations are candidate evidence only, never weights. The source-supported pair count is recorded below.

Registry review may verify only a source-supported exercise/number pair and requires a review note. Unsupported numbers/relationships are rejected on the backend. Once verified, exercise responses expose `equipmentOptions`: a single option autofills, multiple options use a dropdown, and no verified options leaves the number unspecified. Source annotations remain separately visible even if unclear or unverified. Equipment lookup has loading/retry states; selected options are revalidated when saving. No typed equipment number is needed in the prescription editor.

## Reusable selection components

The restricted Library doubles as the searchable exercise picker. Categories are صدر / ظهر / أكتاف / باي / تراي / ترابيس / سواعد / رجلين / بطات / معدة. Some categories intentionally have no resolved selectable record yet. Loaded 50-record pages are filtered locally; later pages load on demand. Search uses a short debounce, returning to a tab retains state, and explicit refresh or edits clear cached pages. Cache contents do not authorize writes; backend role/active/verified checks and reference revision validation remain authoritative.

Prescription editing uses set/repetition/rest selections. Added presets: 6×8×10×12, 8×10×12×15, 10×10×10×10, 10×12×15, 15×15×20, 15×15×15×15 and 10×10×10. A mismatch between set count and sequence length prevents applying the edit; changing set count does not silently rewrite a sequence. Original source strings and unresolved execution order remain for explicit review. These presets are choices, not automatic interpretation of printed sequences.

Scheduled builder work remains: member selection, assignment, complete program preview/workflow, intensity/target-weight handling and explicit superset composition. Reuse these exercise/equipment controls for that phase; standard workout values must be selections, with free text limited to appropriate notes/search. No assignment endpoint, activation mutation or complete builder was added.

## Validation

- Full Flutter suite: **90 passed**, including restricted-list UI, no creation action, single/multiple equipment choices, mismatched repetition presets, shared login, member workout logging and English/Arabic light/dark narrow layouts.
- Full backend suite: **70 passed**. Includes source/ID preservation, eligibility filtering, creation and rename rejection, default-only rejection, equipment evidence validation, publish restrictions, source-image hashes and existing authorization/member regressions.
- Local demo Firebase integration passed: restricted pagination, trainer setup/verification, current-role isolation, direct-Firestore denial, revisions/conflicts and deactivate/revoke/reactivate behavior.
- No production Firebase calls, imports or deployments. No new dependency, paid API, Storage service or billing change. Spark compatibility retained.
- Device UI/zoom testing was not performed in this correction; automated widget coverage and asset hashes are the available evidence.

## Modified files

Created:

- `backend/data/training/trainer-eligibility.v1.json`
- `backend/services/training/eligibility.js`
- `lib/features/training/equipment_selection.dart`
- `assets/workouts/arabic-sheet-a.jpg`
- `assets/workouts/arabic-month-2.jpg`
- `assets/workouts/arabic-month-3.jpg`
- `assets/workouts/arabic-sheet-d.jpg`
- `docs/training/restricted-catalog-audit.json`
- `docs/training/restricted-library-correction.md`

Modified:

- `backend/services/training/library.js`
- `backend/routes/training.js`
- `backend/test/training-library.test.js`
- `backend/scripts/trainer-smoke.js`
- `lib/features/training/training_library_page.dart`
- `lib/features/training/training_editor.dart`
- `lib/features/training/training_labels.dart`
- `lib/features/workouts/official_gym_plan_image.dart`
- `test/training_library_ui_test.dart`
- `pubspec.yaml`

The existing 96-record catalog, original reference JSON/transcription/ambiguity register, English asset and all member/authentication/subscription logic were not edited. Existing working-tree changes from earlier phases were preserved.

## Manual review and rollout

In an authorized test environment open Library: confirm only source-supported names appear, no Create exercise button, and all ten local categories. Search loaded pages without extra requests, Load more, then Refresh. Open each Arabic template, expand the original image, zoom/pan and compare names/annotations. Try an unresolved publication (must fail), a default-only ID in a custom template via API (must fail), and an unsupported equipment association (must fail). In local fixtures verify a supported association, select its exercise and confirm automatic equipment number. Change a four-set row to a three-value preset and confirm Apply stays disabled until explicitly corrected.

No data migration or deletion is required. A future approved rollout must deploy the updated backend and app together. No new rules/index deployment is required. Old 96-record imports remain insert-only internal catalogs; eligibility is enforced by server policy, not by deleting stored records. Production rollout/import requires separate approval. Resolve the 38 pending source labels through evidence review before extending the manifest. Do not guess translations, machines or cropped headings.

Clear source evidence supports **33 candidate exercise/equipment pairs** across **22 equipment IDs**; none is auto-verified.

## Default-only internal IDs (17)

`barbell-curl`, `barbell-row`, `calf-raise`, `chest-fly`, `compound-squat`, `dumbbell-shoulder-press`, `face-pull`, `lat-pulldown`, `leg-curl`, `overhead-shoulder-press`, `overhead-triceps-extension`, `pressdown`, `pull-up`, `rear-delt-fly`, `romanian-deadlift`, `row`, `straight-arm-pulldown`

## All excluded IDs (40)

`barbell-back-squat`, `barbell-curl`, `barbell-romanian-deadlift`, `barbell-row`, `bridge`, `burpee`, `cable-crunch`, `calf-raise`, `chest-fly`, `compound-squat`, `crunch`, `curl`, `dumbbell-kickback`, `dumbbell-shoulder-press`, `face-pull`, `hammer-chest-press`, `hip-thrust`, `lat-pulldown`, `leg-curl`, `lying-leg-curl`, `march`, `overhead-shoulder-press`, `overhead-triceps-extension`, `plank`, `pressdown`, `pull-up`, `pushup`, `rear-delt-fly`, `reverse-wrist-curl`, `romanian-deadlift`, `row`, `rowing-ergometer`, `seated-leg-curl`, `squat`, `standing-calf-bodyweight`, `stationary-bike`, `straight-arm-pulldown`, `thruster`, `treadmill-walk`, `wrist-curl`

## Pending source labels (38)

- صدر — همر مستوي (الجهاز الأحمر)
- صدر — همر جالس علوي
- صدر — همر جالس سفلي
- صدر — همر جالس مستوي
- تراي — همر خلف الراس
- تراي — مسطرة كيبل
- معدة — معدة
- ظهر — سحب همر واسع
- ظهر — ROW جالس
- ظهر — سحب همر عكسي وسط
- باي — بار واسع مستقيم
- باي — لاري سكوت
- اكتاف — همر نائم جانبي
- اكتاف — همر ضيق
- اكتاف — همر جالس واسع
- سواعد — سواعد
- رجلين — رفرفة خلفي
- صدر — همر فتح مائل
- تراي — طحن
- ظهر — سحب همر واسع جالس وسط
- اكتاف — همر واسع جالس
- اكتاف — سحب حبل خلفي
- رجلين — همر سكوات
- بطات — بطات واقف
- اكتاف — رفرفة همر امامي
- اكتاف — سحب بار امامي
- اكتاف — سحب بار خلفي
- ترابيس — سمث بار امامي
- رجلين — سكوات حر
- رجلين — دفاش V
- تراي — كيك باك
- ظهر — سحب V امامي
- باي — بار اعوج V * V
- اكتاف — ضغط دمبلز جانبي
- اكتاف — ضغط دمبلز خلفي
- رجلين — رفرفة امامي سوبر مع همر خارجي
- رجلين — رفرفة خلفي سوبر مع همر داخلي
- بطات — بطات واقف (V*V*V)

Flutter analyze: no issues in the final run. The original 34 grouped source-review issues also remain in the Phase 1 ambiguity register; these cover more than exercise names, including sequence order, unclear annotations and unspecified headings/days. The 38 unmapped label combinations above are a separate mapping audit, not a replacement for that register.
