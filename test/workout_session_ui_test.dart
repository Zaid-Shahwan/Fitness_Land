import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_land/features/workouts/workout_session_store.dart';
import 'package:fitness_land/features/workouts/workout_session_page.dart';
import 'workout_session_store_test.dart' show SessionFake;
import 'training_library_ui_test.dart' as support;

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'actual logging is separate from targets and supports group completion $locale',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final api = SessionFake();
        api.value.addAll({
          'programTitle': {'en': 'Plan', 'ar': 'برنامج'},
          'date': '2026-12-02',
          'prescription': {
            'entries': [
              {
                'occurrenceId': 'e',
                'name': {'en': 'Row', 'ar': 'سحب'},
                'sets': 1,
                'targets': [
                  {'min': 12, 'max': 12},
                ],
                'equipmentId': null,
              },
            ],
            'groups': ['abs'],
          },
        });
        final store = WorkoutSessionStore(
          'one',
          api,
          await SharedPreferences.getInstance(),
        );
        await store.load();
        await support.pump(
          tester,
          support.TrainingFake(),
          ActiveWorkoutPage(store: store),
          locale: locale,
          scale: 1.3,
        );
        await support.reveal(tester, find.byType(TextFormField).first);
        await tester.enterText(find.byType(TextFormField).first, '12.5');
        await tester.pump();
        await tester.enterText(find.byType(TextFormField).at(1), '9');
        await tester.pump();
        expect(
          store.session!['actual']['exercises'][0]['sets'][0]['actualReps'],
          9,
          reason: 'after entry',
        );
        await tester.pumpAndSettle();
        await support.reveal(tester, find.byType(Checkbox).first);
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();
        expect(
          store.session!['actual']['exercises'][0]['sets'][0]['actualReps'],
          9,
        );
        expect(
          store.session!['prescription']['entries'][0]['targets'][0]['min'],
          12,
        );
        expect(sessionTotals(store.session!)['percent'], 50);
        expect(sessionTotals(store.session!)['volume'], 112.5);
        await support.reveal(tester, find.byType(TextFormField).first);
        await tester.enterText(find.byType(TextFormField).first, '-5');
        await tester.pump();
        final finish = find.widgetWithText(
          FilledButton,
          locale == 'ar' ? 'إنهاء التمرين' : 'Finish Workout',
        );
        expect(tester.widget<FilledButton>(finish).onPressed, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
}
