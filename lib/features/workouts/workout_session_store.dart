import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../authentication/data/member_auth_api.dart';
import '../training/domain/training_models.dart';

String sessionRequestId() => List.generate(
  32,
  (_) => Random.secure().nextInt(16).toRadixString(16),
).join();
Map<String, dynamic> sessionCopy(Map<String, dynamic> value) =>
    (jsonDecode(jsonEncode(value)) as Map).cast<String, dynamic>();

/// UID-scoped durable outbox. Prescriptions are always validated against the server snapshot.
class WorkoutSessionStore extends ChangeNotifier {
  WorkoutSessionStore(this.uid, this.api, this.preferences);
  final String uid;
  final MemberAuthApi api;
  final SharedPreferences preferences;
  String get key => 'training-session-v2-$uid';
  Map<String, dynamic>? session, pending, starting;
  bool syncing = false,
      failed = false,
      conflict = false,
      closed = false,
      cacheCorrupt = false;
  int generation = 0, todayFinished = 0;
  Future<void> writes = Future.value();
  bool get unsynced =>
      pending != null || starting != null || session?['localDirty'] == true;
  Future<void> persist() {
    final value = jsonEncode({
      'session': session,
      'pending': pending,
      'starting': starting,
      'generation': generation,
      'todayFinished': todayFinished,
    });
    writes = writes.catchError((Object _) {}).then((_) async {
      if (!await preferences.setString(key, value)) {
        throw StateError('Local save failed');
      }
    });
    return writes;
  }

  void emit() {
    if (!closed) notifyListeners();
  }

  Future<void> load() async {
    final raw = preferences.getString(key);
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map;
        session = (data['session'] as Map?)?.cast<String, dynamic>();
        pending = (data['pending'] as Map?)?.cast<String, dynamic>();
        starting = (data['starting'] as Map?)?.cast<String, dynamic>();
        generation = data['generation'] ?? 0;
        todayFinished = data['todayFinished'] ?? 0;
        emit();
      } catch (_) {
        cacheCorrupt = true;
        failed = true;
        emit();
        return;
      }
    }
    if (unsynced) {
      await sync();
      return;
    }
    try {
      final result = await api.trainingSession(uid, 'current');
      if (closed) return;
      session = (result['session'] as Map?)?.cast<String, dynamic>();
      todayFinished = result['todayFinished'] ?? 0;
      await persist();
      failed = false;
    } catch (_) {
      failed = true;
    }
    emit();
  }

  Future<void> start(
    Map<String, dynamic> program,
    int day,
    Map<String, String> choices,
  ) async {
    if (syncing || starting != null || session?['status'] == 'active') return;
    starting = {
      'requestId': sessionRequestId(),
      'programId': program['id'],
      'programRevision': program['revision'],
      'day': day,
      'choices': choices,
    };
    try {
      await persist();
    } catch (_) {
      failed = true;
      emit();
      return;
    }
    await sync();
  }

  Future<void> updateSet(
    int exercise,
    int index, {
    int? reps,
    double? weight,
    bool? completed,
    bool clearWeight = false,
    bool clearReps = false,
  }) async {
    final row = session!['actual']['exercises'][exercise]['sets'][index] as Map;
    final typed = TrainingSetLog(
      setNumber: index + 1,
      actualReps: clearReps ? null : reps ?? row['actualReps'],
      actualWeightKg: clearWeight
          ? null
          : weight ?? (row['actualWeightKg'] as num?)?.toDouble(),
      completed: completed ?? row['completed'],
    );
    row.addAll(<String, dynamic>{
      'actualReps': typed.actualReps,
      'actualWeightKg': typed.actualWeightKg,
      'completed': typed.completed,
    });
    await dirty();
  }

  Future<void> updateGroup(String group, bool done) async {
    session!['actual']['groups'][group] = done;
    await dirty();
  }

  Future<void> dirty() async {
    if (session?['status'] != 'active') return;
    generation++;
    session!['localDirty'] = true;
    emit();
    try {
      await persist();
    } catch (_) {
      failed = true;
      emit();
    }
  }

  Future<void> finish(String status) async {
    if (session?['status'] != 'active') return;
    session!['requestedStatus'] = status;
    session!['requestedEnd'] = DateTime.now().toUtc().toIso8601String();
    await dirty();
    await sync();
  }

  Future<void> sync() async {
    if (closed || syncing || conflict || cacheCorrupt) return;
    syncing = true;
    failed = false;
    emit();
    try {
      await persist();
      if (starting != null) {
        final result = await api.trainingSession(uid, 'start', body: starting);
        if (closed) return;
        session = (result['session'] as Map).cast<String, dynamic>();
        starting = null;
        await persist();
      }
      if (session != null &&
          (pending != null || session!['localDirty'] == true)) {
        pending ??= {
          'operationId': sessionRequestId(),
          'version': session!['version'],
          'status': session!['requestedStatus'] ?? 'active',
          'endedAt': session!['requestedEnd'],
          'actual': sessionCopy(session!['actual']),
          'generation': generation,
        };
        await persist();
        final sentGeneration = pending!['generation'];
        final result = await api.trainingSession(
          uid,
          '${session!['id']}/save',
          body: {
            for (final entry in pending!.entries)
              if (entry.key != 'generation') entry.key: entry.value,
          },
        );
        if (closed) return;
        final remote = (result['session'] as Map).cast<String, dynamic>();
        if (generation != sentGeneration && remote['status'] == 'active') {
          session!['version'] = remote['version'];
        } else {
          session = remote;
        }
        pending = null;
        await persist();
      }
    } on WorkoutChanged {
      conflict = true;
      failed = true;
    } catch (_) {
      failed = true;
    } finally {
      syncing = false;
      emit();
    }
    if (!closed && !failed && unsynced) await sync();
  }

  /// Explicit user-confirmed discard of this device's conflicting draft.
  Future<void> useServer() async {
    if (syncing) return;
    pending = null;
    starting = null;
    session = null;
    conflict = false;
    cacheCorrupt = false;
    await persist();
    await load();
  }

  @override
  void dispose() {
    closed = true;
    super.dispose();
  }
}
