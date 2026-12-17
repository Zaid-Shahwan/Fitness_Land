import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_land/features/workouts/workout_session_store.dart';
import 'package:fitness_land/features/authentication/data/member_auth_api.dart';

class SessionFake extends Fake implements MemberAuthApi {
  bool offline = false;
  final operations = <String>{};
  final Map<String, dynamic> value = {
    'id': 's',
    'programId': 'p',
    'programRevision': 1,
    'day': 1,
    'status': 'active',
    'version': 0,
    'startedAt': '2026-12-02T10:00:00Z',
    'actual': {
      'exercises': [
        {
          'occurrenceId': 'e',
          'sets': [
            {
              'setNumber': 1,
              'actualReps': null,
              'actualWeightKg': null,
              'completed': false,
            },
          ],
        },
      ],
      'groups': {'abs': false},
    },
  };
  @override
  Future<Map<String, dynamic>> trainingSession(
    String uid,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (offline) throw Exception('offline');
    if (path == 'current') return {'session': sessionCopy(value)};
    if (path.endsWith('/save')) {
      operations.add(body!['operationId']);
      value['version'] = body['version'] + 1;
      value['actual'] = body['actual'];
      value['status'] = body['status'];
    }
    return {'session': sessionCopy(value)};
  }
}

void main() {
  test(
    'offline sets survive restart, sync once and UID cache stays isolated',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance(), api = SessionFake();
      final store = WorkoutSessionStore('one', api, prefs);
      await store.load();
      api.offline = true;
      await store.updateSet(0, 0, reps: 9, weight: 12.5, completed: true);
      await store.updateGroup('abs', true);
      await store.sync();
      expect(store.failed, true);
      store.dispose();
      final restored = WorkoutSessionStore('one', api, prefs);
      await restored.load();
      expect(
        restored
            .session!['actual']['exercises'][0]['sets'][0]['actualWeightKg'],
        12.5,
      );
      final other = WorkoutSessionStore('two', api, prefs);
      await other.load();
      expect(other.session, isNull);
      api.offline = false;
      await restored.sync();
      await restored.sync();
      expect(api.operations.length, 1);
      expect(restored.unsynced, false);
      expect(restored.session!['actual']['groups']['abs'], true);
      restored.dispose();
      other.dispose();
    },
  );
}
