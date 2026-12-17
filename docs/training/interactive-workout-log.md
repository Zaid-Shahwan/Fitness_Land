# Interactive workout log correction — 2026-12-01

The supplied EXERCISE LOG image is a layout reference, not a displayed asset. Personalized template editing and preview remain structured Flutter UI. The earlier exact-image requirement for the official English GYM PLAN remains intact; Arabic source photos remain optional reference previews, not the personalized workout interface.

## Behavior

In Trainer → Program Templates, create or edit a template. Set each day to Training, then choose any combination of the ten approved muscle groups (for example Chest and Back). Add exercise opens the restricted source-backed catalog filtered to those groups. An empty group selection browses all approved exercises. Existing exercises are retained when changing the focus; changing a focus does not silently delete prescriptions. Day focus is descriptive and does not automatically make exercises a superset.

Edit each exercise to set rounds and repetitions, including a different repetition count for every set. The log displays separate wrapping cells for total sets, each set's reps, and prescribed rest. Fixed and range prescriptions display their per-set value. Controls use the existing brand/theme and Arabic/English labels, with wrapping layouts for narrow screens and large text. No new exercise names or equipment associations are invented.

## Compatibility

Optional `days[].muscleGroups` contains unique approved category identifiers. Old templates without it load as an empty list. The backend rejects non-arrays, duplicates, and unknown groups. Existing prescriptions, source evidence, source IDs, immutable revisions, and trainer eligibility remain in effect. No production writes, deployments, rules/index changes, or member assignment feature were introduced. Work remains before Phase 4.

## Files changed for this request

- lib/features/training/workout_log_widgets.dart (new shared focus selector and prescription summary)
- lib/features/training/training_editor.dart (multi-group selection and filtered exercise picker)
- lib/features/training/training_library_page.dart (picker filtering and structured preview)
- lib/features/training/domain/training_models.dart (backward-compatible optional groups)
- backend/services/training/reference-validation.js (group validation)
- test/training_library_ui_test.dart (multi-group save and responsive bilingual tests)
- backend/test/training-references.test.js (group validation regression)
- docs/training/interactive-workout-log.md

## Validation

Full Flutter suite: 93 passed. Backend suite: 71 passed. Flutter analyzer: no issues found after correcting a brace-style warning. The Flutter suite includes an existing nonfatal hit-test warning in workouts_test.dart:106; all assertions pass. No physical-device visual verification performed in this change.

## Manual checks (local/emulator only)

1. Sign in as a test trainer; open Program Templates and create/edit a draft.
2. Set Day 1 to Training, select Chest and Back, then Add exercise. Check that the catalog only offers approved exercises from these groups (load more if needed).
3. Add one exercise of each group. Set four rounds with 6, 8, 10, 12 repetitions, apply, save, and reopen. Check both focus selections and every per-set count.
4. Try a sequence shorter than the number of sets: Apply must stay disabled until corrected.
5. Reorder/remove an exercise and save a new revision. Verify other days and prior source evidence are preserved.
6. Repeat in Arabic RTL and English LTR, dark/light themes, and large system text on a narrow phone.
7. Open the official GYM PLAN: its exact original asset should remain unchanged.

Remaining scope: member assignment and the complete Workout Builder workflow have not been started. This change is accessible through Program Templates; the Builder foundation remains unchanged.
