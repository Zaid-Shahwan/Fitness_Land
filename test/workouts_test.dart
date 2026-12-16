import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/data/member_auth_api.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/workouts/workouts_page.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _WorkoutApi extends Fake implements MemberAuthApi {
  Map<String, dynamic>? today;
  Map<String, dynamic>? entry;
  @override
  Future<Map<String, dynamic>> workouts() async => {
    'date': '2026-11-12',
    'today': today,
    'plans': {
      'beginner': ['row'],
    },
    'exercises': [
      {
        'id': 'row',
        'name': 'Seated row',
        'nameAr': 'سحب',
        'group': 'Back',
        'level': 'beginner',
        'description': 'Pull the handle.',
        'instructions': 'Sit upright.',
        'sets': 2,
        'reps': 10,
        'rest': 60,
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> startWorkout(
    Map<String, dynamic> selection,
  ) async {
    today = {
      'plan': selection['plan'],
      'title': 'Beginner workout',
      'exerciseIds': ['row'],
      'logs': <String, dynamic>{},
      'completedExercises': 0,
      'totalExercises': 1,
    };
    return {};
  }

  @override
  Future<Map<String, dynamic>> logExercise(Map<String, dynamic> input) async {
    entry = input;
    today!['logs']['row'] = input['sets'];
    today!['completedExercises'] = 1;
    return {};
  }

  @override
  Future<Map<String, dynamic>> workoutHistory([String? cursor]) async => {
    'items': [],
  };
}

void main() {
  for (final plan in ['gym-plan-default', 'custom']) {
    testWidgets('member presentation for $plan preserves plan distinction', (
      tester,
    ) async {
      final api = _WorkoutApi()
        ..today = {
          'plan': plan,
          'title': 'Personalized',
          'exerciseIds': ['row'],
          'completedExercises': 0,
          'totalExercises': 1,
          'logs': <String, dynamic>{},
        };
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
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const WorkoutsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (plan == 'gym-plan-default') {
        expect(find.text('Seated row'), findsNothing);
        final image = tester.widget<Image>(find.byType(Image));
        expect(
          (image.image as AssetImage).assetName,
          'assets/workouts/gym-plan-original.jpg',
        );
        expect(image.fit, BoxFit.contain);
        expect(image.color, isNull);
        expect(image.matchTextDirection, isFalse);
        await tester.tap(find.byType(Image));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(
          tester
              .widget<InteractiveViewer>(find.byType(InteractiveViewer))
              .maxScale,
          8,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);
      } else {
        expect(find.text('Seated row'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      }
      expect(find.text('Library'), findsNothing);
      expect(find.byType(Tab), findsNWidgets(2));
      expect(api.entry, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'member starts a plan and logs different reps and weight for each set',
    (tester) async {
      final api = _WorkoutApi();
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
          child: const MaterialApp(home: WorkoutsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beginner'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seated row'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log sets'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '4.5');
      await tester.enterText(fields.at(2), '8');
      await tester.tap(find.text('Complete exercise'));
      await tester.pumpAndSettle();
      expect(api.entry?['sets'], [
        {'reps': 10, 'weightKg': 4.5},
        {'reps': 8, 'weightKg': 0.0},
      ]);
      expect(find.text('1 / 1 exercises completed'), findsOneWidget);
    },
  );
}
