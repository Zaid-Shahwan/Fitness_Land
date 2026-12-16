# Workout Builder UX and validation corrections

2 December 2026. Focused corrections only; no deployment or live Firebase changes.

## Confirmed cause

The exact Arabic error `كل يوم تدريب يحتاج مجموعات عضلية وتمارين.` came from `WorkoutBuilderState.validate()`. It rejected any day whose `kind` was `training` and whose muscle groups or entries were empty. The previous UI initialized days as rest, but switching an unused day to training, or clearing its selections while retaining training mode, left a blank training day. Save & Send rejected that state before making an API call. Backend `validateInput()` independently rejected it as `empty_training_day`. Neither layer normalized blank training days to rest. This was a real validation mismatch with the intended workflow, not a cosmetic red-text problem. Astra reviewed the cause and implemented the backend correction.

## Corrections

- Removed the Add Exercise button, selection sheet and separate exercise editor from this builder. Selecting muscles immediately shows their approved exercises as compact checkbox rows. Selecting an exercise reveals its configuration inline. No new exercises or standalone library/template destinations were added.
- Per-exercise controls retain individual repetitions, presets in displayed order, sets, verified equipment, rest and superset choices. A single verified equipment number displays automatically; multiple choices use a selector; absent verification stays unspecified.
- Groups can collapse without losing rows. Day switching preserves all selections and configurations. Selected exercises retain within-group reorder controls. Deselecting a populated group requires confirmation before clearing its exercises; explicit rest conversion also requires confirmation for populated days.
- Unused days now remain immediately available for muscle selection and normalize to rest when both groups and exercises are empty. The same normalization is used for preview, submission and backend persistence. At least one configured training day is required. Explicit rest days containing selections are rejected rather than silently losing data.
- Selecting a muscle without selecting an exercise is incomplete, not rest. Messages identify its day and muscle. Invalid repetitions and supersets identify the exercise. Invalid day chips show an indicator; validation links navigate to the affected day/group and expand it. Errors are recomputed after edits and displayed next to the affected group.
- Backend validation errors include safe day/muscle/exercise identifiers. The API client preserves these details so stale equipment/catalog validation can point at the affected selection instead of only displaying an unspecific failure.
- Added 16-pixel group spacing, selected-row styling, lightweight expansion, and 14 pixels between Preview and Save & Send. Existing scroll-safe layout, themes, RTL/LTR and optional notes remain.

## Modified files

- `lib/features/trainer/workout_builder.dart`
- `lib/features/trainer/workout_validation.dart` (new normalization/validation helper)
- `lib/services/firebase/admin_api_service.dart`
- `backend/services/training/assignments.js`
- `backend/test/assignments.test.js`
- `test/workout_assignment_ui_test.dart`
- `docs/training/workout-builder-corrections.md`

Assignment transactions, idempotency keys, replacement/history, notification creation, default-image rendering and authorization remain in the existing architecture. No security rules/index changes are required for this correction.

## Automated validation results

- `flutter analyze --no-pub`: **No issues found**.
- Full `flutter test --no-pub`: **105 passed**.
- Full backend `npm test`: **83 passed**, no skipped tests.
- Focused builder suite: **12 passed**, covering inline selection, multiple groups, per-set editing, day/collapse preservation, blank/rest normalization, four configured days plus three blanks, empty-program rejection, precise incomplete-group/set errors, populated-rest confirmation, preview/send and duplicate-submit prevention, and narrow English/Arabic layouts at increased text scale.
- Backend tests verify normalized snapshots persist without mutating request input, retries produce only one inbox event, invalid group/set/rest states cause no assignment writes, and existing authorization/replacement/default-program/notification regressions continue passing.

## Manual Android checks

Use an already authorized testing environment; this procedure was not run against live accounts.

1. Open Workout Builder and select a member. Select Chest, Triceps and Forearms directly, without an Add Exercise action. Verify each approved list appears inline.
2. Select exercises; choose sets and change individual repetitions. Collapse/reopen groups and switch days; verify preservation. Check automatic equipment labels/options against reviewed registry data.
3. Configure Days 1, 2, 3 and 5; leave Days 4, 6 and 7 untouched. Preview must show those unused days as rest. Save & Send should succeed after confirmation.
4. Select a muscle in an otherwise unused day without an exercise. Preview/Save must identify that day and muscle; use the issue link, select an exercise and verify the error clears immediately. A wholly empty program must not save.
5. Convert a populated day to rest; cancel once to verify preservation, then confirm to clear. Check the same confirmation when removing a populated group.
6. Check Arabic/English, light/dark, large text, narrow portrait, and button visibility above bottom navigation. Confirm assigned member tables and one durable inbox event; retry must not create duplicates.

## Remaining limitations

- Drafts remain in memory; process termination does not persist them. This correction preserves the existing scope.
- Equipment availability depends on verified registry associations; unresolved source numbers remain unspecified.
- No physical Android or real push delivery check was performed in this correction. Automated tests exercise narrow layouts, RTL, the new controls and assignment boundaries.
- The UI uses explicit rest mode plus automatic normalization of wholly blank days. Groups without exercises are deliberately not normalized away.

Stop after these corrections; no next phase started.
