import 'package:fitness_land/features/authentication/data/member_auth_api.dart';
import 'dart:async';
import 'package:fitness_land/features/trainer/workout_validation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/trainer/workout_builder.dart';
import 'package:fitness_land/features/workouts/assigned_program_view.dart';
import 'package:fitness_land/features/workouts/workout_notifications.dart';
import 'package:fitness_land/features/workouts/official_gym_plan_image.dart';
import 'training_library_ui_test.dart' as support;

class WorkflowFake extends support.TrainingFake {
  int assignments = 0;
  Completer<Map<String, dynamic>>? pending;
  @override
  Future<Map<String, dynamic>> trainingRequest(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    if (path == 'workflow/assign') {
      assignments++;
      saved = body;
      return pending?.future ?? Future.value({'id': 'assigned-one'});
    }
    if (path == 'workflow/members') {
      return {
        'items': [
          {
            'uid': 'member',
            'fullName': 'Member One',
            'membershipNumber': 'FL001',
            'activeProgramId': null,
          },
        ],
        'nextCursor': null,
      };
    }
    if (path == 'exercises') {
      return {
        'items': catalog
            .where(
              (e) => eligibility.any(
                (a) => a['exerciseId'] == e['id'] && a['status'] == 'supported',
              ),
            )
            .map(
              (e) => <String, dynamic>{
                ...e,
                'trainerEligible': true,
                'gymCategory': eligibility.firstWhere(
                  (a) =>
                      a['exerciseId'] == e['id'] && a['status'] == 'supported',
                )['category'],
                'equipmentOptions': [],
              },
            )
            .toList(),
        'nextCursor': null,
      };
    }
    return super.trainingRequest(method, path, query: query, body: body);
  }
}

Map<String, dynamic> row() => {
  'exerciseId': 'deadlift',
  'name': {'en': 'Deadlift', 'ar': 'رفعة ميتة'},
  'muscleGroup': 'back',
  'equipmentId': null,
  'sets': 4,
  'repetitions': [12, 10, 8, 6],
  'restSeconds': 60,
  'superset': null,
};

class PushApiFake extends Fake implements MemberAuthApi {
  final registered = <String>[], removed = <String>[];
  @override
  Future<Map<String, dynamic>> registerNotificationDevice(
    String token,
    String locale,
  ) async {
    registered.add(token);
    return {};
  }

  @override
  Future<Map<String, dynamic>> removeNotificationDevice(String token) async {
    removed.add(token);
    return {};
  }
}

void main() {
  test(
    'denied notification permission never requests or registers a token; refresh replaces binding',
    () async {
      final api = PushApiFake();
      var requests = 0;
      WorkoutPushRegistration.detaching = false;
      WorkoutPushRegistration.token = null;
      Future<String?> token() async {
        requests++;
        return 'new-token';
      }

      expect(
        await WorkoutPushRegistration.registerIfPermitted(
          api,
          'ar',
          permission: () async => false,
          tokenSource: token,
        ),
        false,
      );
      expect(requests, 0);
      expect(api.registered, isEmpty);
      WorkoutPushRegistration.token = 'old-token';
      expect(
        await WorkoutPushRegistration.registerIfPermitted(
          api,
          'ar',
          permission: () async => true,
          tokenSource: token,
        ),
        true,
      );
      expect(api.registered, ['new-token']);
      expect(api.removed, ['old-token']);
      WorkoutPushRegistration.detaching = true;
      expect(
        await WorkoutPushRegistration.registerIfPermitted(
          api,
          'ar',
          permission: () async => true,
          tokenSource: token,
        ),
        false,
      );
      expect(requests, 1);
      WorkoutPushRegistration.detaching = false;
      WorkoutPushRegistration.token = null;
    },
  );
  testWidgets(
    'builder selects a real member, keeps preview state and prevents duplicate send',
    (tester) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(tester, api, WorkoutBuilder(key: key));
      await tester.tap(find.text('Member One'));
      await tester.pumpAndSettle();
      expect(key.currentState!.member!['uid'], 'member');
      // Load an already edited day to exercise preview, validation, and real submission controls.
      key.currentState!.days[0] = {
        'day': 1,
        'kind': 'training',
        'muscleGroups': ['back', 'chest'],
        'entries': [
          row(),
          {
            ...row(),
            'exerciseId': 'chest-test',
            'muscleGroup': 'chest',
            'name': {'en': 'Chest exercise', 'ar': 'تمرين صدر'},
          },
        ],
      };
      await support.reveal(tester, find.text('Preview complete program'));
      await tester.tap(find.text('Preview complete program'));
      await tester.pumpAndSettle();
      expect(find.byType(AssignedProgramView), findsOneWidget);
      expect(find.text('Deadlift'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(key.currentState!.days[0]['entries'][0]['repetitions'], [
        12,
        10,
        8,
        6,
      ]);
      api.pending = Completer();
      await support.reveal(tester, find.text('Save & Send'));
      await tester.tap(find.text('Save & Send'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      expect(api.assignments, 1);
      expect(key.currentState!.busy, true);
      await key.currentState!.send();
      expect(api.assignments, 1);
      api.pending!.complete({'id': 'assigned-one'});
      await tester.pumpAndSettle();
      expect(key.currentState!.sent, true);
      await tester.pump(const Duration(seconds: 5));
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Sent'), findsOneWidget);
      expect(api.saved!['days'][0]['muscleGroups'], ['back', 'chest']);
      expect(api.saved!['days'][0]['entries'][0]['repetitions'], [
        12,
        10,
        8,
        6,
      ]);
    },
  );
  testWidgets(
    'builder selects catalog options and creates one repetition control per set',
    (tester) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(tester, api, WorkoutBuilder(key: key));
      key.currentState!.selectMember({
        'uid': 'member',
        'fullName': 'Member',
        'membershipNumber': 'FL001',
        'activeProgramId': null,
      });
      await tester.pumpAndSettle();
      await support.reveal(tester, find.widgetWithText(FilterChip, 'Back'));
      await tester.tap(find.widgetWithText(FilterChip, 'Back'));
      await tester.pumpAndSettle();
      expect(find.text('Add exercise'), findsNothing);
      await support.reveal(tester, find.byType(CheckboxListTile).first);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      await support.reveal(
        tester,
        find.widgetWithText(ActionChip, '10 / 12 / 15'),
      );
      await tester.tap(find.widgetWithText(ActionChip, '10 / 12 / 15'));
      await tester.pumpAndSettle();
      expect(find.text('Set 3 — reps'), findsOneWidget);
      expect(find.text('Set 4 — reps'), findsNothing);
      expect(key.currentState!.days[0]['entries'][0]['sets'], 3);
      expect(key.currentState!.days[0]['entries'][0]['repetitions'], [
        10,
        12,
        15,
      ]);
    },
  );
  test(
    'blank days normalize consistently; groups and invalid sets remain errors',
    () {
      final days = List.generate(
        7,
        (i) => <String, dynamic>{
          'day': i + 1,
          'kind': 'training',
          'muscleGroups': <String>[],
          'entries': <Map<String, dynamic>>[],
        },
      );
      expect(workoutIssues(days).single.en, contains('at least one'));
      for (final i in [0, 1, 2, 4]) {
        days[i]['muscleGroups'] = ['back'];
        days[i]['entries'] = [row()];
      }
      expect(workoutIssues(days), isEmpty);
      expect(
        normalizedWorkoutDays(
          days,
        ).where((d) => d['kind'] == 'rest').map((d) => d['day']),
        [4, 6, 7],
      );
      days[3]['muscleGroups'] = ['chest'];
      expect(workoutIssues(days).single.day, 4);
      expect(workoutIssues(days).single.group, 'chest');
      days[3]['muscleGroups'] = <String>[];
      days[0]['entries'][0]['repetitions'] = [12];
      expect(workoutIssues(days).single.group, 'back');
      expect(workoutIssues(days).single.en, contains('repetitions'));
      days[0]['kind'] = 'rest';
      expect(workoutIssues(days).first.en, contains('still contains'));
      expect(normalizedWorkoutDays(days)[0]['entries'], isNotEmpty);
    },
  );

  testWidgets(
    'four training days and three untouched days preview and send as rest',
    (tester) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(tester, api, WorkoutBuilder(key: key));
      key.currentState!.selectMember({
        'uid': 'member',
        'fullName': 'Member',
        'membershipNumber': 'FL001',
        'activeProgramId': null,
      });
      for (final i in [0, 1, 2, 4]) {
        key.currentState!.days[i]['muscleGroups'] = ['back'];
        key.currentState!.days[i]['entries'] = [row()];
      }
      await tester.pumpAndSettle();
      expect(key.currentState!.validate(), isNull);
      expect(
        (key.currentState!.preview['snapshot']['days'] as List)
            .where((d) => d['kind'] == 'rest')
            .length,
        3,
      );
      final sending = key.currentState!.send();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await sending;
      expect(api.assignments, 1);
      expect(
        (api.saved!['days'] as List)
            .where((d) => d['kind'] == 'rest')
            .map((d) => d['day']),
        [4, 6, 7],
      );
    },
  );

  testWidgets(
    'inline multiple groups keep selections across days and collapse; errors clear on correction',
    (tester) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(tester, api, WorkoutBuilder(key: key));
      key.currentState!.selectMember({
        'uid': 'member',
        'fullName': 'Member',
        'membershipNumber': 'FL001',
        'activeProgramId': null,
      });
      await tester.pumpAndSettle();
      for (final group in ['Back', 'Chest']) {
        await support.reveal(tester, find.widgetWithText(FilterChip, group));
        await tester.tap(find.widgetWithText(FilterChip, group));
        await tester.pumpAndSettle();
      }
      expect(key.currentState!.days[0]['muscleGroups'], ['back', 'chest']);
      expect(key.currentState!.validate(), contains('Day 1'));
      key.currentState!.checkForm();
      await tester.pumpAndSettle();
      await support.reveal(tester, find.byType(CheckboxListTile).first);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      final configured = key.currentState!.days[0]['entries'][0]['exerciseId'];
      expect(key.currentState!.issues.where((i) => i.group == 'back'), isEmpty);
      expect(key.currentState!.issues.single.group, 'chest');
      key.currentState!.scrollController.jumpTo(0);
      await tester.pumpAndSettle();
      await support.reveal(tester, find.widgetWithText(ChoiceChip, 'Day 2'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Day 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Day 1'));
      await tester.pumpAndSettle();
      expect(key.currentState!.days[0]['entries'][0]['exerciseId'], configured);
      await support.reveal(tester, find.widgetWithText(ExpansionTile, 'Back'));
      await tester.tap(
        find
            .descendant(
              of: find.widgetWithText(ExpansionTile, 'Back'),
              matching: find.text('Back'),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(key.currentState!.days[0]['entries'][0]['repetitions'], [
        12,
        10,
        8,
        6,
      ]);
      expect(key.currentState!.collapsed, contains('1-back'));
      await tester.tap(
        find
            .descendant(
              of: find.widgetWithText(ExpansionTile, 'Back'),
              matching: find.text('Back'),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(key.currentState!.collapsed, isNot(contains('1-back')));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty program cannot send and populated rest conversion requires confirmation',
    (tester) async {
      final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
      await support.pump(tester, api, WorkoutBuilder(key: key));
      key.currentState!.selectMember({
        'uid': 'member',
        'fullName': 'Member',
        'membershipNumber': 'FL001',
        'activeProgramId': null,
      });
      await tester.pumpAndSettle();
      await key.currentState!.send();
      await tester.pumpAndSettle();
      expect(api.assignments, 0);
      expect(key.currentState!.issues.single.en, contains('at least one'));
      key.currentState!.days[0]['muscleGroups'] = ['back'];
      key.currentState!.days[0]['entries'] = [row()];
      await support.reveal(tester, find.byType(SwitchListTile));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(key.currentState!.days[0]['entries'], hasLength(1));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(key.currentState!.days[0]['kind'], 'rest');
      expect(key.currentState!.days[0]['entries'], isEmpty);
    },
  );
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'inline builder fits narrow large text and edits per-set reps $locale',
      (tester) async {
        final api = WorkflowFake(), key = GlobalKey<WorkoutBuilderState>();
        await support.pump(
          tester,
          api,
          WorkoutBuilder(key: key),
          locale: locale,
          dark: locale == 'ar',
          scale: 1.6,
        );
        key.currentState!.selectMember({
          'uid': 'member',
          'fullName': 'Member',
          'membershipNumber': 'FL001',
          'activeProgramId': null,
        });
        await tester.pumpAndSettle();
        final group = locale == 'ar' ? 'ظهر' : 'Back';
        await support.reveal(tester, find.widgetWithText(FilterChip, group));
        await tester.tap(find.widgetWithText(FilterChip, group));
        await tester.pumpAndSettle();
        await support.reveal(tester, find.byType(CheckboxListTile).first);
        await tester.tap(find.byType(CheckboxListTile).first);
        await tester.pumpAndSettle();
        final repLabel = locale == 'ar' ? 'جولة 1 — العدّات' : 'Set 1 — reps';
        final selector = find.byWidgetPredicate(
          (w) =>
              w is DropdownButtonFormField &&
              w.decoration.labelText == repLabel,
        );
        await support.reveal(tester, selector);
        await tester.pumpAndSettle();
        for (
          var n = 0;
          n < 15 && selector.hitTestable().evaluate().isEmpty;
          n++
        ) {
          await tester.dragFrom(const Offset(4, 650), const Offset(0, -250));
          await tester.pumpAndSettle();
        }
        expect(selector.hitTestable(), findsOneWidget);
        await tester.tap(selector, warnIfMissed: true);
        await tester.pumpAndSettle();
        await tester.tap(find.text('14').hitTestable().last);
        await tester.pumpAndSettle();
        expect(key.currentState!.days[0]['entries'][0]['repetitions'], [
          14,
          10,
          8,
          6,
        ]);
        expect(find.text('Add exercise'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final locale in ['en', 'ar']) {
    testWidgets('read-only assigned tables fit narrow large text $locale', (
      tester,
    ) async {
      await support.pump(
        tester,
        WorkflowFake(),
        SingleChildScrollView(
          child: AssignedProgramView(
            preview: true,
            program: {
              'kind': 'personalized',
              'title': {'en': 'Program', 'ar': 'برنامج'},
              'trainerName': 'Coach',
              'startDate': '2026-12-01',
              'durationWeeks': 8,
              'status': 'active',
              'notes': 'Optional note',
              'snapshot': {
                'days': [
                  {
                    'day': 1,
                    'kind': 'training',
                    'muscleGroups': ['back'],
                    'entries': [row()],
                  },
                  {'day': 2, 'kind': 'rest', 'muscleGroups': [], 'entries': []},
                ],
              },
            },
          ),
        ),
        locale: locale,
        dark: locale == 'ar',
        scale: 2,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(OfficialGymPlanImage), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  test('push deep link accepts only current owner and valid program IDs', () {
    expect(
      acceptsWorkoutPush({
        'kind': 'workout_assigned',
        'ownerUid': 'one',
        'programId': 'program-one',
      }, 'one'),
      true,
    );
    expect(
      acceptsWorkoutPush({
        'kind': 'workout_assigned',
        'ownerUid': 'one',
        'programId': 'program-one',
      }, 'two'),
      false,
    );
    expect(
      acceptsWorkoutPush({
        'kind': 'workout_assigned',
        'ownerUid': 'one',
        'programId': '../private',
      }, 'one'),
      false,
    );
  });
}
