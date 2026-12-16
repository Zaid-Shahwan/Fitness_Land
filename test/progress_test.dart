import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/data/member_auth_api.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/progress/progress_page.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProgressApi extends Fake implements MemberAuthApi {
  Map<String, dynamic>? saved;
  @override
  Future<Map<String, dynamic>> progress({String? start, String? end}) async => {
    'start': '2026-11-01',
    'end': '2026-11-12',
    'today': '2026-11-12',
    'measurements': [
      {
        'date': '2026-11-01',
        'version': 1,
        'data': {'weightKg': 72},
      },
      {
        'date': '2026-11-12',
        'version': 3,
        'data': {'weightKg': 70},
      },
    ],
    'sessions': [
      {
        'date': '2026-11-04',
        'title': 'Gym day',
        'performance': {
          'row': {'maxKg': 15, 'reps': 20},
        },
      },
    ],
    'exercises': [
      {'id': 'row', 'name': 'Seated row', 'nameAr': 'سحب'},
    ],
    'goals': {
      'version': 1,
      'data': ['Train regularly'],
    },
  };
  @override
  Future<Map<String, dynamic>> saveMeasurement(
    Map<String, dynamic> entry,
  ) async {
    saved = entry;
    return {'version': 4};
  }
}

void main() {
  testWidgets(
    'compare measurements and edit an existing date using its version',
    (tester) async {
      final api = _ProgressApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream.value(const AuthUser(uid: 'owner')),
            ),
            accountAccessProvider.overrideWith(
              (ref) async => {'allowed': true, 'role': 'member'},
            ),
            memberAuthApiProvider.overrideWithValue(api),
          ],
          child: const MaterialApp(home: LegacyProgressPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compare dates'));
      await tester.pumpAndSettle();
      expect(find.text('72 → 70'), findsOneWidget);
      expect(find.text('-2'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Measurement history'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Measurement history'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Edit').first);
      await tester.tap(find.byTooltip('Edit').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '70.5');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(api.saved, {
        'date': '2026-11-12',
        'version': 3,
        'values': {'weightKg': 70.5},
      });
    },
  );
}
