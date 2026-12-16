import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/trainer/workout_builder.dart';
import 'package:fitness_land/features/trainer/workout_validation.dart';
import 'package:fitness_land/features/workouts/assigned_program_view.dart';
import 'training_library_ui_test.dart' as support;
import 'workout_assignment_ui_test.dart' show WorkflowFake, row;

void main() {
  test(
    'group-only days count as training; other groups and blank days retain validation',
    () {
      for (final groups in [
        ['forearms'],
        ['abs'],
        ['forearms', 'abs'],
      ]) {
        final days = List.generate(
          7,
          (i) => <String, dynamic>{
            'day': i + 1,
            'kind': 'training',
            'muscleGroups': i == 0 ? groups : <String>[],
            'entries': <Map<String, dynamic>>[],
          },
        );
        expect(workoutIssues(days), isEmpty);
        expect(normalizedWorkoutDays(days).first['kind'], 'training');
        expect(
          normalizedWorkoutDays(days).skip(1).every((d) => d['kind'] == 'rest'),
          true,
        );
        days[0]['muscleGroups'] = [...groups, 'back'];
        expect(workoutIssues(days).single.group, 'back');
        days[0]['entries'] = [row()];
        expect(workoutIssues(days), isEmpty);
        days[0]['entries'][0]['repetitions'] = [];
        expect(workoutIssues(days).single.en, contains('repetitions'));
      }
    },
  );

  for (final locale in ['en', 'ar']) {
    testWidgets('group-only selection survives days and Save & Send $locale', (
      tester,
    ) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(
        tester,
        api,
        WorkoutBuilder(key: key),
        locale: locale,
        dark: locale == 'ar',
      );
      key.currentState!.selectMember({
        'uid': 'member',
        'fullName': 'Member',
        'membershipNumber': 'FL001',
        'activeProgramId': null,
      });
      await tester.pumpAndSettle();
      for (final label
          in locale == 'ar' ? ['سواعد', 'معدة'] : ['Forearms', 'Abs']) {
        final chip = find.widgetWithText(FilterChip, label);
        await support.reveal(tester, chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(key.currentState!.validate(), isNull);
      final day = locale == 'ar' ? 'اليوم' : 'Day';
      key.currentState!.scrollController.jumpTo(0);
      await tester.pumpAndSettle();
      await support.reveal(tester, find.widgetWithText(ChoiceChip, '$day 2'));
      await tester.tap(find.widgetWithText(ChoiceChip, '$day 2'));
      await tester.pumpAndSettle();
      expect(key.currentState!.selectedDay, 2);
      await support.reveal(tester, find.widgetWithText(ChoiceChip, '$day 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '$day 1'));
      await tester.pumpAndSettle();
      expect(key.currentState!.selectedDay, 1);
      expect(key.currentState!.days[0]['muscleGroups'], ['forearms', 'abs']);
      final sending = key.currentState!.send();
      await tester.pumpAndSettle();
      await tester.tap(find.text(locale == 'ar' ? 'تأكيد' : 'Confirm'));
      await tester.pumpAndSettle();
      await sending;
      expect(api.assignments, 1);
      expect(api.saved!['days'][0]['kind'], 'training');
      expect(api.saved!['days'][0]['entries'], isEmpty);
      expect(api.saved!['days'][0]['muscleGroups'], ['forearms', 'abs']);
    });

    for (final preview in [true, false]) {
      testWidgets(
        'preview/member rendering shows groups without fake rows $locale $preview',
        (tester) async {
          await support.pump(
            tester,
            WorkflowFake(),
            SingleChildScrollView(
              child: AssignedProgramView(
                preview: preview,
                program: {
                  'kind': 'personalized',
                  'title': {'en': 'Program', 'ar': 'برنامج'},
                  'startDate': '2026-12-02',
                  'durationWeeks': 8,
                  'snapshot': {
                    'days': [
                      {
                        'day': 1,
                        'kind': 'training',
                        'muscleGroups': ['forearms', 'abs'],
                        'entries': [],
                      },
                    ],
                  },
                },
              ),
            ),
            locale: locale,
            dark: locale == 'ar',
            scale: 1.6,
          );
          expect(
            find.text(locale == 'ar' ? 'سواعد' : 'Forearms'),
            findsOneWidget,
          );
          expect(find.text(locale == 'ar' ? 'معدة' : 'Abs'), findsOneWidget);
          expect(
            find.text(
              locale == 'ar' ? 'مجموعة عضلية فقط' : 'Muscle group only',
            ),
            findsNWidgets(2),
          );
          expect(
            find.textContaining(locale == 'ar' ? 'الجولات:' : 'Sets:'),
            findsNothing,
          );
          expect(
            find.text(locale == 'ar' ? 'يوم راحة' : 'Rest day'),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
