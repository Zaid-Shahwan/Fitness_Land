# Forearms and Abs exceptions — 2 December 2026

Forearms (`forearms` / سواعد) and Abs (`abs` / معدة) now require only muscle-group selection. Their selected chips remain in the builder without exercise expansion, sets, repetitions or equipment controls. A day containing either/both alone is valid training. Completely empty days still normalize to rest; other muscle groups still require valid exercises and prescriptions.

Flutter and backend validation apply the same exception. Existing `muscleGroups` snapshot fields preserve selections during assignment, replacement and historical reads; no fake rows or new schema are introduced. Preview and member views show the group names with “Muscle group only”, without fabricated prescription values. Existing historical exercise rows are not deleted or rewritten.

Changed files:

- `lib/features/training/training_labels.dart`
- `lib/features/trainer/workout_validation.dart`
- `lib/features/trainer/workout_builder.dart`
- `lib/features/workouts/assigned_program_view.dart`
- `backend/services/training/assignments.js`
- `backend/test/assignments.test.js`
- `test/group_only_workouts_test.dart`
- This report.

Validation: Flutter analyze has no issues; full Flutter suite **112 passed**; full backend suite **85 passed**. Focused coverage includes Forearms alone, Abs alone, both together, mixed normal groups, blank/rest behavior, day switching, Save & Send, Arabic/English preview/member rendering, assignment replay with one notification, and preserved historical snapshots after replacement. Invalid normal-group prescriptions remain rejected.

No dashboard redesign, authentication/security changes, migration, deployment or live Firebase writes. No physical Android check was performed. Trainer corrections stop here; member tracking/progress implementation has not started.
