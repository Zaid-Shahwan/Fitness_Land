import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import '../authentication/data/member_auth_api.dart';
import '../home/member_home_page.dart';
import '../progress/progress_page.dart';
import '../progress/training_progress_page.dart';
import 'exercise_illustration.dart';
import 'official_gym_plan_image.dart';
import 'assigned_program_view.dart';
import 'workout_notifications.dart';
import 'workout_session_page.dart';
import 'session_history.dart';

typedef _Record = Map<String, dynamic>;
List<_Record> _records(dynamic list) => (list as List? ?? []).cast<_Record>();
const _levels = {
  'beginner': ['Beginner', 'مبتدئ'],
  'intermediate': ['Intermediate', 'متوسط'],
  'advanced': ['Advanced', 'متقدم'],
  'custom': ['Custom', 'مخصص'],
};
const _groups = {
  'Chest': 'الصدر',
  'Back': 'الظهر',
  'Shoulders': 'الكتفان',
  'Biceps': 'العضلة ذات الرأسين',
  'Triceps': 'العضلة ثلاثية الرؤوس',
  'Legs': 'الساقان',
  'Core': 'الجذع',
  'Full Body': 'الجسم بالكامل',
  'Cardio': 'اللياقة القلبية',
};

class WorkoutsPage extends ConsumerWidget {
  const WorkoutsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final access = ref.watch(accountAccessProvider).value;
    if (uid == null ||
        access?['allowed'] != true ||
        access?['role'] != 'member') {
      return const SizedBox.shrink();
    }
    return _Workouts(
      key: ValueKey(uid),
      uid: uid,
      refreshSignal: ref.watch(workoutInboxProvider(uid)).value,
      api: ref.watch(memberAuthApiProvider),
      onSaved: () {
        ref.invalidate(memberHomeProvider(uid));
        ref.invalidate(progressProvider);
        ref.invalidate(trainingSummaryProvider(uid));
      },
    );
  }
}

class _Workouts extends StatefulWidget {
  const _Workouts({
    super.key,
    required this.api,
    required this.uid,
    required this.onSaved,
    this.refreshSignal,
  });
  final String uid;
  final Object? refreshSignal;
  final MemberAuthApi api;
  final VoidCallback onSaved;
  @override
  State<_Workouts> createState() => _WorkoutsState();
}

class _WorkoutsState extends State<_Workouts> {
  late Future<_Record> _data;
  bool _busy = false;
  bool get ar => Localizations.localeOf(context).languageCode == 'ar';
  String t(String en, String arabic) => ar ? arabic : en;
  String level(String key) => _levels[key]?[ar ? 1 : 0] ?? key;
  String name(_Record ex) => ex[ar ? 'nameAr' : 'name'];
  String group(String key) => ar ? _groups[key] ?? key : key;
  @override
  void initState() {
    super.initState();
    _data = widget.api.workouts();
  }

  @override
  void didUpdateWidget(covariant _Workouts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.refreshSignal, widget.refreshSignal) &&
        widget.refreshSignal != null) {
      reload();
    }
  }

  void reload() => setState(() => _data = widget.api.workouts());
  Future<void> save(Future<_Record> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      widget.onSaved();
      reload();
    } on WorkoutChanged {
      if (!mounted) return;
      reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Workout changed. Check today’s saved progress.',
              'تغير التمرين. راجع تقدم اليوم المحفوظ.',
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not confirm the save. Refresh to check your log.',
                'تعذر تأكيد الحفظ. حدّث الصفحة للتحقق من سجلك.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> choose(_Record data, String key) async {
    final custom = data['custom'] as _Record?;
    final selected = <String>{
      if (key == 'custom')
        ...(custom?['exerciseIds'] as List? ?? []).cast<String>(),
    };
    var title = custom?['title'] as String? ?? '';
    final library = _records(data['exercises']);
    final ids = (data['plans'][key] as List? ?? []).cast<String>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(level(key)),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (key == 'custom') ...[
                TextFormField(
                  initialValue: title,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: t('Plan name', 'اسم الخطة'),
                  ),
                  onChanged: (v) => update(() => title = v.trim()),
                ),
                for (final ex in library)
                  CheckboxListTile(
                    title: Text(name(ex)),
                    value: selected.contains(ex['id']),
                    onChanged: (v) => update(() {
                      if (v == true) {
                        selected.add(ex['id']);
                      } else {
                        selected.remove(ex['id']);
                      }
                    }),
                  ),
              ] else
                for (final id in ids)
                  ListTile(
                    title: Text(
                      name(library.firstWhere((ex) => ex['id'] == id)),
                    ),
                  ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: key == 'custom' && (title.isEmpty || selected.isEmpty)
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(t('Start today', 'ابدأ اليوم')),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    await save(
      () => widget.api.startWorkout({
        'date': data['date'],
        'plan': key,
        if (key == 'custom') ...{
          'title': title,
          'exerciseIds': selected.toList(),
        },
      }),
    );
  }

  Future<void> log(_Record data, _Record ex) async {
    final form = GlobalKey<FormState>();
    List<String> row() => [ex['reps'].toString(), '0'];
    final rows = List.generate(ex['sets'] as int, (_) => row(), growable: true);
    final sets = await showDialog<List<_Record>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(name(ex)),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, values) in rows.indexed)
                  Row(
                    children: [
                      Text((index + 1).toString()),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          initialValue: values[0],
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: t('Reps', 'التكرارات'),
                          ),
                          onChanged: (v) => values[0] = v,
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            return n == null || n < 1 || n > 1000
                                ? '1–1000'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          initialValue: values[1],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: t('Weight (kg)', 'الوزن (كغ)'),
                          ),
                          onChanged: (v) => values[1] = v,
                          validator: (v) {
                            final n = double.tryParse(v ?? '');
                            return n == null || !n.isFinite || n < 0 || n > 1000
                                ? '0–1000'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: rows.length >= 20
                          ? null
                          : () => update(() => rows.add(row())),
                      child: Text(t('Add set', 'إضافة مجموعة')),
                    ),
                    TextButton(
                      onPressed: rows.length <= 1
                          ? null
                          : () => update(rows.removeLast),
                      child: Text(t('Remove last set', 'إزالة آخر مجموعة')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, <_Record>[
                    for (final r in rows)
                      {'reps': int.parse(r[0]), 'weightKg': double.parse(r[1])},
                  ]);
                }
              },
              child: Text(t('Complete exercise', 'إكمال التمرين')),
            ),
          ],
        ),
      ),
    );
    if (sets != null && mounted) {
      await save(
        () => widget.api.logExercise({
          'date': data['date'],
          'exerciseId': ex['id'],
          'sets': sets,
        }),
      );
    }
  }

  Widget exercise(_Record ex, {Widget? action}) => Card(
    child: ExpansionTile(
      title: Text(name(ex)),
      subtitle: Text([group(ex['group']), level(ex['level'])].join(' · ')),
      childrenPadding: const EdgeInsets.all(16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExerciseIllustration(id: ex['id'], label: name(ex)),
        Text(
          ex[ar ? 'descriptionAr' : 'description'],
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        Text(ex[ar ? 'instructionsAr' : 'instructions']),
        const SizedBox(height: 8),
        Text(
          [
            ex['sets'],
            ' × ',
            ex['reps'],
            t(' reps', ' تكرارات'),
            ' · ',
            t('Rest ', 'راحة '),
            ex['rest'],
            t(' sec', ' ثانية'),
          ].join(),
        ),
        ?action,
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(t('Workouts', 'التمارين')),
        actions: [
          const WorkoutInboxButton(),
          IconButton(
            onPressed: _busy ? null : reload,
            tooltip: t('Refresh', 'تحديث'),
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          tabs: [
            Tab(text: t('Today', 'اليوم')),
            Tab(text: t('History', 'السجل')),
          ],
        ),
      ),
      body: FutureBuilder<_Record>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: reload,
                child: Text(
                  t(
                    'Could not load workouts. Retry',
                    'تعذر تحميل التمارين. حاول مجدداً',
                  ),
                ),
              ),
            );
          }
          final data = snapshot.requireData;
          final library = _records(data['exercises']);
          final today = data['today'] as _Record?;
          return TabBarView(
            children: [
              if (data['assignedProgram'] != null)
                RefreshIndicator(
                  onRefresh: () async {
                    reload();
                    await _data;
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      WorkoutSessionHub(
                        uid: widget.uid,
                        api: widget.api,
                        program: Map<String, dynamic>.from(
                          data['assignedProgram'],
                        ),
                        onSaved: widget.onSaved,
                      ),
                      const SizedBox(height: 12),
                      AssignedProgramView(
                        program: Map<String, dynamic>.from(
                          data['assignedProgram'],
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_busy) const LinearProgressIndicator(),
                    if (today?['plan'] == OfficialGymPlanImage.programId)
                      const OfficialGymPlanImage()
                    else if (today == null) ...[
                      Text(
                        t('Choose today’s plan', 'اختر خطة اليوم'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final key in _levels.keys)
                        Card(
                          child: ListTile(
                            title: Text(level(key)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _busy ? null : () => choose(data, key),
                          ),
                        ),
                    ] else ...[
                      Text(
                        today['plan'] == 'custom' || today['plan'] == null
                            ? today['title']
                            : level(today['plan']),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        [
                          today['completedExercises'],
                          ' / ',
                          today['totalExercises'],
                          t(' exercises completed', ' تمارين مكتملة'),
                        ].join(),
                      ),
                      for (final id in today['exerciseIds'] as List? ?? [])
                        for (final ex in library.where(
                          (item) => item['id'] == id,
                        ))
                          exercise(
                            ex,
                            action: today['logs']?[id] != null
                                ? ListTile(
                                    leading: const Icon(Icons.check_circle),
                                    title: Text(t('Completed', 'مكتمل')),
                                  )
                                : FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => log(data, ex),
                                    child: Text(
                                      t('Log sets', 'تسجيل المجموعات'),
                                    ),
                                  ),
                          ),
                    ],
                  ],
                ),
              if (data['assignedProgram'] != null)
                SessionHistory(
                  load: (q) => widget.api.trainingSession(
                    widget.uid,
                    Uri(path: 'history', queryParameters: q).toString(),
                  ),
                )
              else
                _History(api: widget.api, library: library, arabic: ar),
            ],
          );
        },
      ),
    ),
  );
}

class _History extends StatefulWidget {
  const _History({
    required this.api,
    required this.library,
    required this.arabic,
  });
  final MemberAuthApi api;
  final List<_Record> library;
  final bool arabic;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  final items = <_Record>[];
  bool busy = false, failed = false;
  String? cursor;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.api.workoutHistory(cursor);
      if (!mounted) return;
      setState(() {
        items.addAll(_records(result['items']));
        cursor = result['cursor'];
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (!busy && !failed && items.isEmpty)
          Text(ar ? 'لا توجد حصص مكتملة بعد.' : 'No completed sessions yet.'),
        for (final session in items)
          Card(
            child: ExpansionTile(
              title: Text(
                session['plan'] == 'custom'
                    ? session['title']
                    : _levels[session['plan']]?[ar ? 1 : 0] ?? session['title'],
              ),
              subtitle: Text(session['date'] ?? ''),
              children: [
                for (final ex in widget.library)
                  if (session['logs']?[ex['id']] != null)
                    ListTile(
                      title: Text(ex[ar ? 'nameAr' : 'name']),
                      subtitle: Text(
                        _records(session['logs'][ex['id']])
                            .map(
                              (s) => [
                                s['reps'],
                                ar ? ' تكرارات × ' : ' reps × ',
                                s['weightKg'],
                                ar ? ' كغ' : ' kg',
                              ].join(),
                            )
                            .join('\n'),
                      ),
                    ),
              ],
            ),
          ),
        if (!busy && (failed || cursor != null))
          TextButton(
            onPressed: load,
            child: Text(
              failed
                  ? (ar ? 'حاول مجدداً' : 'Retry')
                  : (ar ? 'تحميل المزيد' : 'Load more'),
            ),
          ),
      ],
    );
  }
}
