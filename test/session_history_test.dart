import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/workouts/session_history.dart';
import 'training_library_ui_test.dart' as support;

void main() {
  testWidgets('history loads bounded pages and opens preserved legacy detail', (
    tester,
  ) async {
    final queries = <Map<String, String>>[];
    await support.pump(
      tester,
      support.TrainingFake(),
      SessionHistory(
        load: (q) async {
          queries.add(q);
          return {
            'items': [
              {
                'id': 's${queries.length}',
                'date': '2026-12-02',
                'title': 'History ${queries.length}',
                'logs': {
                  'row': [
                    {'reps': 8, 'weightKg': 12.5},
                  ],
                },
              },
            ],
            'cursor': queries.length == 1 ? 'next' : null,
          };
        },
      ),
    );
    expect(queries.length, 1);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(queries.last['cursor'], 'next');
    await tester.tap(find.text('History 1'));
    await tester.pumpAndSettle();
    expect(find.text('12.5 kg × 8'), findsOneWidget);
    expect(queries.length, 2);
  });
}
