import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../authentication/data/member_auth_api.dart';
import '../training/training_labels.dart';
import 'workout_session_store.dart';
import 'rest_timer.dart';

Map<String, num> sessionTotals(Map<String, dynamic> session) {
  final prescription = session['prescription'], actual = session['actual'];
  int sets = 0, done = 0, exercises = 0, reps = 0;
  double volume = 0;
  for (final row in actual['exercises'] as List) {
    final list = row['sets'] as List;
    sets += list.length;
    if (list.every((s) => s['completed'] == true)) exercises++;
    for (final s in list.where((s) => s['completed'] == true)) {
      done++;
      reps += (s['actualReps'] as int? ?? 0);
      volume +=
          (s['actualReps'] as num? ?? 0) * (s['actualWeightKg'] as num? ?? 0);
    }
  }
  final groups = (actual['groups'] as Map).values
          .where((v) => v == true)
          .length,
      totalGroups = (prescription['groups'] as List).length;
  return {
    'sets': sets,
    'done': done,
    'exercises': exercises,
    'totalExercises': (actual['exercises'] as List).length,
    'groups': groups,
    'totalGroups': totalGroups,
    'reps': reps,
    'volume': volume,
    'percent': sets + totalGroups == 0
        ? 0
        : ((done + groups) / (sets + totalGroups) * 100).round(),
  };
}

class WorkoutSessionHub extends StatefulWidget {
  const WorkoutSessionHub({
    super.key,
    required this.uid,
    required this.api,
    required this.program,
    required this.onSaved,
  });
  final String uid;
  final MemberAuthApi api;
  final Map<String, dynamic> program;
  final VoidCallback onSaved;
  @override
  State<WorkoutSessionHub> createState() => _WorkoutSessionHubState();
}

class _WorkoutSessionHubState extends State<WorkoutSessionHub>
    with WidgetsBindingObserver {
  WorkoutSessionStore? store;
  Timer? syncTimer;
  int day = 1;
  bool opening = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    initialize();
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final value = WorkoutSessionStore(widget.uid, widget.api, prefs);
    store = value;
    value.addListener(changed);
    setState(() {});
    await value.load();
    if (!mounted) return;
    syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (value.unsynced) value.sync();
    });
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      store?.sync();
      syncTimer?.cancel();
      syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (store?.unsynced == true) {
          store?.sync();
        }
      });
    } else {
      syncTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    syncTimer?.cancel();
    store?.removeListener(changed);
    store?.dispose();
    super.dispose();
  }

  Future<void> open() async {
    if (opening || store == null) return;
    opening = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ActiveWorkoutPage(store: store!)),
      );
      if (mounted) widget.onSaved();
    } finally {
      opening = false;
    }
  }

  Future<void> start() async {
    final days = widget.program['snapshot']['days'] as List;
    final selected = days.firstWhere((d) => d['day'] == day);
    final choices = <String, String>{};
    final labels = TrainingLabels(context);
    for (final row in selected['entries'] as List) {
      if (row['exerciseOptions'] is List && row['selectedExerciseId'] == null) {
        final value = await showDialog<String>(
          context: context,
          builder: (c) => SimpleDialog(
            title: Text(
              labels.text(
                'Choose prescribed variation',
                'اختر نوع التمرين الموصوف',
              ),
            ),
            children: [
              for (final id in row['exerciseOptions'])
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, id),
                  child: Text(id.toString().replaceAll('-', ' ')),
                ),
            ],
          ),
        );
        if (value == null || !mounted) return;
        choices[row['occurrenceId']] = value;
      }
    }
    await store!.start(widget.program, day, choices);
    if (mounted && store!.session?['status'] == 'active') await open();
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), value = store;
    if (value == null) return const LinearProgressIndicator();
    final active = value.session?['status'] == 'active',
        days = widget.program['snapshot']['days'] as List;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (value.syncing) const LinearProgressIndicator(),
            if (value.todayFinished > 0)
              Text(
                '${s.text('Finished today', 'جلسات اليوم المنتهية')}: ${value.todayFinished}',
              ),
            if ((value.conflict || value.cacheCorrupt) && !active)
              TextButton(
                onPressed: value.useServer,
                child: Text(
                  s.text('Load active session', 'تحميل الجلسة الحالية'),
                ),
              ),
            if (value.failed)
              Text(
                s.text(
                  'Synchronization is incomplete. Keep this session and retry.',
                  'المزامنة غير مكتملة. احتفظ بالجلسة وأعد المحاولة.',
                ),
              ),
            if (value.conflict)
              Text(
                s.text(
                  'Another device changed this session. Open it to resolve the conflict.',
                  'عدّل جهاز آخر الجلسة. افتحها لمعالجة التعارض.',
                ),
              ),
            if (active)
              FilledButton.icon(
                onPressed: open,
                icon: const Icon(Icons.play_arrow),
                label: Text(s.text('Resume Workout', 'متابعة التمرين')),
              )
            else ...[
              if (value.session?['status'] == 'finished')
                Text(s.text('Workout completed', 'تم إنهاء التمرين')),
              DropdownButtonFormField<int>(
                initialValue: day,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s.text('Training day', 'يوم التدريب'),
                ),
                items: [
                  for (final d in days)
                    DropdownMenuItem(
                      value: d['day'] as int,
                      child: Text(
                        '${s.text('Day', 'اليوم')} ${d['day']} · ${d['kind'] == 'training' ? s.text('Training', 'تدريب') : s.text('Rest', 'راحة')}',
                      ),
                    ),
                ],
                onChanged: value.syncing
                    ? null
                    : (v) => setState(() => day = v!),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed:
                    value.syncing ||
                        !days.any(
                          (d) => d['day'] == day && d['kind'] == 'training',
                        ) ||
                        widget.program['status'] != 'active'
                    ? null
                    : start,
                icon: const Icon(Icons.play_arrow),
                label: Text(s.text('Start Workout', 'بدء التمرين')),
              ),
            ],
            if (value.failed && !value.conflict)
              TextButton(
                onPressed: value.syncing ? null : () => value.sync(),
                child: Text(s.text('Retry', 'إعادة المحاولة')),
              ),
          ],
        ),
      ),
    );
  }
}

class ActiveWorkoutPage extends StatefulWidget {
  const ActiveWorkoutPage({super.key, required this.store});
  final WorkoutSessionStore store;
  @override
  State<ActiveWorkoutPage> createState() => _ActiveWorkoutPageState();
}

class _ActiveWorkoutPageState extends State<ActiveWorkoutPage> {
  Timer? debounce;
  final restKey = GlobalKey<RestTimerPanelState>();
  final invalidFields = <String>{};
  @override
  void initState() {
    super.initState();
    widget.store.addListener(changed);
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    debounce?.cancel();
    widget.store.removeListener(changed);
    super.dispose();
  }

  void queue() {
    debounce?.cancel();
    debounce = Timer(
      const Duration(milliseconds: 700),
      () => widget.store.sync(),
    );
  }

  Future<void> complete(bool cancel) async {
    final s = TrainingLabels(context), value = widget.store.session!;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          cancel
              ? s.text('Cancel Workout?', 'إلغاء التمرين؟')
              : s.text('Review workout', 'مراجعة التمرين'),
        ),
        scrollable: true,
        content: cancel
            ? Text(
                s.text(
                  'This session will not count toward progress.',
                  'لن تُحسب هذه الجلسة ضمن التقدم.',
                ),
              )
            : WorkoutSummary(session: value),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.text('Back', 'رجوع')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.text('Confirm', 'تأكيد')),
          ),
        ],
      ),
    );
    if (accepted == true) {
      await widget.store.finish(cancel ? 'cancelled' : 'finished');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context),
        store = widget.store,
        session = store.session;
    if (session == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final editable =
        session['status'] == 'active' &&
        session['requestedStatus'] == null &&
        !store.conflict;
    final entries = session['prescription']['entries'] as List,
        totals = sessionTotals(session);
    return Scaffold(
      appBar: AppBar(title: Text(s.text('Workout session', 'جلسة التمرين'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.name(session['programTitle']),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              '${s.text('Day', 'اليوم')} ${session['day']} · ${session['date']}',
            ),
            if (editable) WorkoutElapsed(startedAt: session['startedAt']),
            LinearProgressIndicator(value: totals['percent']! / 100),
            Text(
              '${totals['percent']}% · ${totals['done']}/${totals['sets']} ${s.text('sets', 'جولات')} · ${totals['exercises']}/${totals['totalExercises']} ${s.text('exercises', 'تمارين')}',
            ),
            if (store.unsynced)
              Text(s.text('Pending synchronization', 'بانتظار المزامنة')),
            if (store.failed)
              TextButton(
                onPressed: store.syncing ? null : () => store.sync(),
                child: Text(s.text('Retry synchronization', 'إعادة المزامنة')),
              ),
            if (store.conflict)
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(
                        s.text(
                          'Discard this device’s conflicting edits?',
                          'تجاهل تعديلات هذا الجهاز المتعارضة؟',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: Text(s.text('Cancel', 'إلغاء')),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(
                            s.text('Load server session', 'تحميل جلسة الخادم'),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await store.useServer();
                },
                child: Text(s.text('Resolve conflict', 'معالجة التعارض')),
              ),
            for (var index = 0; index < entries.length; index++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.name(entries[index]['name']),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (entries[index]['equipmentId'] != null)
                        Text(
                          '${s.text('Equipment', 'الجهاز')}: ${entries[index]['equipmentId']}',
                        ),
                      for (var set = 0; set < entries[index]['sets']; set++)
                        performanceRow(index, set, entries[index], editable),
                    ],
                  ),
                ),
              ),
            for (final group in session['prescription']['groups'])
              CheckboxListTile(
                title: Text(s.label(group)),
                value: session['actual']['groups'][group],
                onChanged: editable
                    ? (v) async {
                        await store.updateGroup(group, v!);
                        queue();
                      }
                    : null,
              ),
            if (editable)
              RestTimerPanel(
                key: restKey,
                storageKey: 'rest-${store.uid}-${session['id']}',
                preferences: store.preferences,
              ),
            if (editable) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: invalidFields.isEmpty ? () => complete(false) : null,
                child: Text(s.text('Finish Workout', 'إنهاء التمرين')),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => complete(true),
                child: Text(s.text('Cancel Workout', 'إلغاء التمرين')),
              ),
            ],
            if (session['status'] == 'finished')
              WorkoutSummary(session: session),
            if (session['status'] == 'cancelled')
              Text(s.text('Workout cancelled', 'تم إلغاء التمرين')),
          ],
        ),
      ),
    );
  }

  Widget performanceRow(
    int exercise,
    int index,
    Map prescription,
    bool editable,
  ) {
    final s = TrainingLabels(context),
        store = widget.store,
        row =
            store.session!['actual']['exercises'][exercise]['sets'][index]
                as Map,
        target = prescription['targets'][index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s.text('Set', 'جولة')} ${index + 1} · ${s.text('Target', 'المطلوب')}: ${target['min']}${target['max'] != target['min'] ? '–${target['max']}' : ''}',
          ),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 110,
                child: TextFormField(
                  key: ValueKey(
                    '${store.session!['id']}-$exercise-$index-weight',
                  ),
                  initialValue: row['actualWeightKg']?.toString() ?? '',
                  enabled: editable,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: s.text('Weight (kg)', 'الوزن (كغ)'),
                    hintText: s.text('Optional', 'اختياري'),
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    final n = double.tryParse(v);
                    return n == null || !n.isFinite || n < 0 || n > 1000
                        ? '0–1000'
                        : null;
                  },
                  onChanged: (v) async {
                    final n = double.tryParse(v);
                    setState(() {
                      final key = '$exercise-$index-weight';
                      if (v.isNotEmpty &&
                          (n == null || !n.isFinite || n < 0 || n > 1000)) {
                        invalidFields.add(key);
                      } else {
                        invalidFields.remove(key);
                      }
                    });
                    if (v.isEmpty ||
                        (n != null && n.isFinite && n >= 0 && n <= 1000)) {
                      await store.updateSet(
                        exercise,
                        index,
                        weight: n,
                        clearWeight: v.isEmpty,
                      );
                      queue();
                    }
                  },
                ),
              ),
              SizedBox(
                width: 110,
                child: TextFormField(
                  key: ValueKey(
                    '${store.session!['id']}-$exercise-$index-reps',
                  ),
                  initialValue: row['actualReps']?.toString() ?? '',
                  enabled: editable,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s.text('Actual reps', 'العدّات الفعلية'),
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return v != null &&
                            v.isNotEmpty &&
                            (n == null || n < 1 || n > 1000)
                        ? '1–1000'
                        : null;
                  },
                  onChanged: (v) async {
                    final n = int.tryParse(v);
                    setState(() {
                      final key = '$exercise-$index-reps';
                      if (v.isNotEmpty && (n == null || n < 1 || n > 1000)) {
                        invalidFields.add(key);
                      } else {
                        invalidFields.remove(key);
                      }
                    });
                    if (v.isEmpty || (n != null && n >= 1 && n <= 1000)) {
                      await store.updateSet(
                        exercise,
                        index,
                        reps: n,
                        clearReps: v.isEmpty,
                        completed: v.isEmpty ? false : null,
                      );
                      queue();
                    }
                  },
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: row['completed'],
                    onChanged: editable && row['actualReps'] != null
                        ? (v) async {
                            await store.updateSet(
                              exercise,
                              index,
                              completed: v,
                            );
                            if (v == true) {
                              restKey.currentState?.afterSet(
                                prescription['restSeconds'] as int?,
                              );
                            }
                            queue();
                          }
                        : null,
                  ),
                  Text(s.text('Done', 'تم')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class WorkoutSummary extends StatelessWidget {
  const WorkoutSummary({super.key, required this.session});
  final Map<String, dynamic> session;
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), totals = sessionTotals(session);
    final start = DateTime.parse(session['startedAt']),
        end = DateTime.tryParse(session['endedAt'] ?? '') ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${s.text('Duration (minutes)', 'المدة (دقائق)')}: ${end.difference(start).inMinutes}',
        ),
        Text(
          '${s.text('Completed exercises', 'التمارين المكتملة')}: ${totals['exercises']}/${totals['totalExercises']}',
        ),
        Text(
          '${s.text('Completed sets', 'الجولات المكتملة')}: ${totals['done']}/${totals['sets']}',
        ),
        Text(
          '${s.text('Completed groups', 'المجموعات المكتملة')}: ${totals['groups']}/${totals['totalGroups']}',
        ),
        Text(
          '${s.text('Recorded repetitions', 'العدّات المسجلة')}: ${totals['reps']}',
        ),
        Text(
          '${s.text('Volume (kg × reps)', 'الحجم (كغ × عدّات)')}: ${totals['volume']}',
        ),
        for (final record in session['personalRecords'] as List? ?? [])
          Text(
            '${s.text('Personal record', 'رقم شخصي')}: ${s.name(record['name'])} · ${record['maxKg']} kg × ${record['bestReps']}',
          ),
        if (session['status'] == 'active')
          Text(
            s.text(
              'Personal records are checked when this workout is saved.',
              'تُتحقق الأرقام الشخصية عند حفظ التمرين.',
            ),
          ),
      ],
    );
  }
}
