# Original GYM PLAN image — 1 December 2026

Bundled `assets/workouts/gym-plan-original.jpg` is an unchanged copy of the supplied `IMG-20261129-WA0023.jpg`: 736 × 1104 pixels, 161,014 bytes. Both files have SHA-256 `3C503B25422DF60B4FABDB6E1449E851E6234EDA59BB7F7708AD302841243D2E`.

The shared image widget uses the local asset, aspect-preserving contain layout, no color filter, no RTL mirroring, no cropped/resized variant and no image overlay. Tapping the image or the full-screen button opens a dedicated viewer with pan/pinch zoom up to 8× and standard back navigation. UI controls are localized; image text stays unchanged in both languages/themes.

The official `gym-plan-default` trainer template preview now displays this image instead of generated day cards/guidance. The structured source and editing tools remain available internally/for trainer review. Personalized copies have different IDs and retain their structured presentation, even when derived from the official source.

The member Today view uses the same image when its workout record has `plan: gym-plan-default`, without also showing the generated exercise list. Other workout records, logging, Library and History retain existing behavior. There is no member assignment API for this template yet: this is a presentation condition, not a new assignment flow. No existing member was assigned/reassigned; Phase 4 remains untouched.

Changed files: `pubspec.yaml`, `lib/features/workouts/official_gym_plan_image.dart` (new), `lib/features/workouts/workouts_page.dart`, `lib/features/training/training_library_page.dart`, `test/workouts_test.dart`, `test/training_library_ui_test.dart`, the image asset and this note. No backend, rules, source fixtures or production data changed.

Manual acceptance: open the official template Preview, tap the image, pinch/pan and return. Repeat in Arabic and dark mode: pixels/text must stay unchanged. Inspect a personalized duplicate to confirm structured content remains. Member display is covered with an official-ID fixture; production assignment is intentionally not added. The image itself needs no network download; existing authenticated data-loading requirements are unchanged.

Validation: Flutter analyze reported no issues; full Flutter suite passed all 87 tests. Tests cover official-image selection, absence of duplicate structured content, dark-theme image properties, full-screen viewer/back navigation, preserved structured personalized programs and existing workout logging. Original and bundled SHA-256 hashes match. No physical-device testing or deployment was performed.
