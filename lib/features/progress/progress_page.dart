import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import '../authentication/data/member_auth_api.dart';
import 'progress_chart.dart';
import 'training_progress_page.dart';

typedef _Data = Map<String, dynamic>;
typedef _Query = ({String uid, String? start, String? end});
final progressProvider = FutureProvider.autoDispose.family<_Data, _Query>((
  ref,
  query,
) {
  if (ref.watch(authStateProvider).value?.uid != query.uid) {
    throw StateError('Member session changed');
  }
  return ref
      .watch(memberAuthApiProvider)
      .progress(start: query.start, end: query.end);
});
const _metrics = {
  'weightKg': ('Weight (kg)', 'الوزن (كغ)'),
  'waistCm': ('Waist (cm)', 'الخصر (سم)'),
  'chestCm': ('Chest (cm)', 'الصدر (سم)'),
  'hipsCm': ('Hips (cm)', 'الوركان (سم)'),
  'armCm': ('Arm (cm)', 'الذراع (سم)'),
  'thighCm': ('Thigh (cm)', 'الفخذ (سم)'),
};
List<_Data> _records(dynamic value) => (value as List).cast<_Data>();
String _iso(DateTime date) => date.toIso8601String().substring(0, 10);

class ProgressPage extends ConsumerWidget {
  const ProgressPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final access = ref.watch(accountAccessProvider).value;
    if (uid == null ||
        access?['allowed'] != true ||
        access?['role'] != 'member') {
      return const SizedBox.shrink();
    }
    return MemberTrainingProgress(key: ValueKey(uid), uid: uid);
  }
}

/// Retained legacy measurement/goals view and contracts for historical compatibility.
class LegacyProgressPage extends ConsumerWidget {
  const LegacyProgressPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final access = ref.watch(accountAccessProvider).value;
    if (uid == null ||
        access?['role'] != 'member' ||
        access?['allowed'] != true) {
      return const SizedBox.shrink();
    }
    return _Progress(key: ValueKey(uid), uid: uid);
  }
}

class _Progress extends ConsumerStatefulWidget {
  const _Progress({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<_Progress> createState() => _ProgressState();
}

class _ProgressState extends ConsumerState<_Progress> {
  String? start, end, exerciseId;
  bool busy = false;
  bool get ar => Localizations.localeOf(context).languageCode == 'ar';
  String t(String en, String arabic) => ar ? arabic : en;
  String metric(String key) => ar ? _metrics[key]!.$2 : _metrics[key]!.$1;
  _Query get query => (uid: widget.uid, start: start, end: end);

  Future<void> save(Future<_Data> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (mounted) ref.invalidate(progressProvider(query));
    } on ProgressChanged {
      if (!mounted) return;
      ref.invalidate(progressProvider(query));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'A newer entry was saved. Reopen it to edit.',
              'حُفظ إدخال أحدث. أعد فتحه للتعديل.',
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
                'Save could not be confirmed. Refresh to check.',
                'تعذر تأكيد الحفظ. حدّث الصفحة للتحقق.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changeRange(_Data data) async {
    final today = DateTime.parse(data['today']);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: DateTime.parse(data['start']),
        end: DateTime.parse(data['end']),
      ),
    );
    if (range == null || !mounted) return;
    final first = _iso(range.start), last = _iso(range.end);
    if (DateTime.parse(
          '${last}T00:00:00Z',
        ).difference(DateTime.parse('${first}T00:00:00Z')).inDays >
        365) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t('Select up to 366 days.', 'اختر فترة لا تتجاوز 366 يوماً.'),
          ),
        ),
      );
      return;
    }
    setState(() {
      start = first;
      end = last;
    });
  }

  Future<void> editMeasurement(_Data data, [_Data? existing]) async {
    var entry = existing;
    String date;
    if (entry != null) {
      date = entry['date'];
    } else {
      final day = await showDatePicker(
        context: context,
        firstDate: DateTime.parse(data['start']),
        lastDate: DateTime.parse(data['end']),
        initialDate: DateTime.parse(data['end']),
      );
      if (day == null || !mounted) return;
      date = _iso(day);
      entry = _records(
        data['measurements'],
      ).where((e) => e['date'] == date).firstOrNull;
    }
    final before = entry?['data'] as _Data? ?? {};
    final values = <String, String>{
      for (final key in _metrics.keys) key: before[key]?.toString() ?? '',
    };
    final form = GlobalKey<FormState>();
    final result = await showDialog<_Data>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(date),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final key in _metrics.keys)
                  TextFormField(
                    initialValue: values[key],
                    decoration: InputDecoration(labelText: metric(key)),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => update(() => values[key] = v.trim()),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final n = double.tryParse(v.trim());
                      return n != null && n.isFinite && n > 0 && n <= 1000
                          ? null
                          : t(
                              'Enter a value above 0, up to 1000',
                              'أدخل قيمة أكبر من صفر وحتى 1000',
                            );
                    },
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
              onPressed: values.values.every((v) => v.isEmpty)
                  ? null
                  : () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(context, <String, dynamic>{
                          for (final item in values.entries)
                            if (item.value.isNotEmpty)
                              item.key: double.parse(item.value),
                        });
                      }
                    },
              child: Text(t('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final api = ref.read(memberAuthApiProvider);
    await save(
      () => api.saveMeasurement({
        'date': date,
        'values': result,
        'version': entry?['version'] ?? 0,
      }),
    );
  }

  Future<void> editGoals(_Data current) async {
    var draft = (current['data'] as List).join('\n');
    final form = GlobalKey<FormState>();
    List<String> lines() => draft
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Personal goals', 'الأهداف الشخصية')),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: draft,
            minLines: 3,
            maxLines: 8,
            onChanged: (v) => draft = v,
            decoration: InputDecoration(
              labelText: t('One goal per line', 'هدف واحد في كل سطر'),
            ),
            validator: (_) =>
                lines().length > 12 || lines().any((s) => s.length > 200)
                ? t(
                    'Up to 12 goals, 200 characters each.',
                    'حتى 12 هدفاً، و200 حرف لكل هدف.',
                  )
                : null,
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
                Navigator.pop(context, lines());
              }
            },
            child: Text(t('Save', 'حفظ')),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    await save(
      () =>
          ref.read(memberAuthApiProvider).saveGoals(result, current['version']),
    );
  }

  Future<void> compare(List<_Data> entries) async {
    var first = entries.first, last = entries.last;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          Widget picker(
            String label,
            _Data selected,
            ValueChanged<_Data> change,
          ) => DropdownButtonFormField<String>(
            initialValue: selected['date'],
            decoration: InputDecoration(labelText: label),
            items: [
              for (final e in entries)
                DropdownMenuItem(
                  value: e['date'] as String,
                  child: Text(e['date']),
                ),
            ],
            onChanged: (date) => update(
              () => change(entries.firstWhere((e) => e['date'] == date)),
            ),
          );
          final common = _metrics.keys.where(
            (key) => first['data'][key] != null && last['data'][key] != null,
          );
          return AlertDialog(
            title: Text(t('Compare measurements', 'مقارنة القياسات')),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                picker(t('From', 'من'), first, (e) => first = e),
                picker(t('To', 'إلى'), last, (e) => last = e),
                if (common.isEmpty)
                  Text(
                    t(
                      'These dates have no measurements in common.',
                      'لا توجد قياسات مشتركة بين التاريخين.',
                    ),
                  ),
                for (final key in common)
                  ListTile(
                    title: Text(metric(key)),
                    subtitle: Text(
                      '${first['data'][key]} → ${last['data'][key]}',
                    ),
                    trailing: Text(
                      progressNumber(last['data'][key] - first['data'][key]),
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Close', 'إغلاق')),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(progressProvider(query));
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Progress', 'التقدم')),
        actions: [
          IconButton(
            tooltip: t('Refresh', 'تحديث'),
            onPressed: busy
                ? null
                : () => ref.invalidate(progressProvider(query)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(progressProvider(query)),
            child: Text(
              t(
                'Could not load progress. Retry',
                'تعذر تحميل التقدم. حاول مجدداً',
              ),
            ),
          ),
        ),
        data: (data) {
          final entries = _records(data['measurements']),
              sessions = _records(data['sessions']);
          final goals = data['goals'] as _Data;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => changeRange(data),
                  icon: const Icon(Icons.date_range),
                  label: Text('${data['start']} – ${data['end']}'),
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => editMeasurement(data),
                    icon: const Icon(Icons.add),
                    label: Text(t('Add measurement', 'إضافة قياس')),
                  ),
                  if (entries.length >= 2)
                    TextButton(
                      onPressed: () => compare(entries),
                      child: Text(t('Compare dates', 'مقارنة التواريخ')),
                    ),
                ],
              ),
              ...charts(data, entries, sessions),
              Card(
                child: ExpansionTile(
                  title: Text(t('Measurement history', 'سجل القياسات')),
                  subtitle: Text(
                    '${entries.length} ${t('entries', 'إدخالات')}',
                  ),
                  children: [
                    for (final e in entries.reversed)
                      ListTile(
                        title: Text(e['date']),
                        subtitle: Text(
                          [
                            for (final key in _metrics.keys)
                              if (e['data'][key] != null)
                                '${metric(key)}: ${e['data'][key]}',
                          ].join(' · '),
                        ),
                        trailing: IconButton(
                          tooltip: t('Edit', 'تعديل'),
                          onPressed: busy
                              ? null
                              : () => editMeasurement(data, e),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                  ],
                ),
              ),
              Card(
                child: ExpansionTile(
                  title: Text(t('Workout history', 'سجل الحصص')),
                  subtitle: Text(
                    '${sessions.length} ${t('completed sessions', 'حصص مكتملة')}',
                  ),
                  children: [
                    for (final s in sessions.reversed)
                      ListTile(
                        title: Text(
                          (ar ? s['titleAr'] : null) ?? s['title'] ?? '',
                        ),
                        subtitle: Text(s['date']),
                      ),
                  ],
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('Personal goals', 'الأهداف الشخصية'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      for (final goal in goals['data'] as List) Text('• $goal'),
                      TextButton(
                        onPressed: busy ? null : () => editGoals(goals),
                        child: Text(t('Edit goals', 'تعديل الأهداف')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> charts(_Data data, List<_Data> entries, List<_Data> sessions) {
    final empty = t(
      'No records in this period.',
      'لا توجد سجلات في هذه الفترة.',
    );
    ProgressPoint point(String date, num value) =>
        (date: DateTime.parse('${date}T00:00:00Z'), value: value.toDouble());
    final weights = [
      for (final e in entries)
        if (e['data']['weightKg'] != null)
          point(e['date'], e['data']['weightKg']),
    ];
    final first = DateTime.parse(data['start'] + 'T00:00:00Z'),
        last = DateTime.parse(data['end'] + 'T00:00:00Z');
    final buckets = List<int>.filled(last.difference(first).inDays ~/ 7 + 1, 0);
    for (final s in sessions) {
      buckets[point(s['date'], 0).date.difference(first).inDays ~/ 7]++;
    }
    final available = _records(data['exercises'])
        .where((e) => sessions.any((s) => s['performance'][e['id']] != null))
        .toList();
    final selected = available.any((e) => e['id'] == exerciseId)
        ? exerciseId
        : available.firstOrNull?['id'];
    List<ProgressPoint> series(String field) => [
      for (final s in sessions)
        if (s['performance'][selected] != null)
          point(s['date'], s['performance'][selected][field]),
    ];
    return [
      ProgressChart(
        title: t('Body weight', 'وزن الجسم'),
        points: weights,
        unit: t('kg', 'كغ'),
        empty: empty,
      ),
      ProgressChart(
        title: t('Workouts per 7-day period', 'الحصص لكل فترة من 7 أيام'),
        points: [
          for (final (i, n) in buckets.indexed)
            (date: first.add(Duration(days: 7 * i)), value: n.toDouble()),
        ],
        unit: t('sessions', 'حصص'),
        empty: empty,
        bars: true,
      ),
      if (available.isNotEmpty)
        DropdownButtonFormField<String>(
          key: ValueKey(selected),
          initialValue: selected,
          decoration: InputDecoration(labelText: t('Exercise', 'التمرين')),
          items: [
            for (final ex in available)
              DropdownMenuItem(
                value: ex['id'] as String,
                child: Text(ex[ar ? 'nameAr' : 'name']),
              ),
          ],
          onChanged: (id) => setState(() => exerciseId = id),
        ),
      ProgressChart(
        title: t('Heaviest set', 'أثقل مجموعة'),
        points: series('maxKg'),
        unit: t('kg', 'كغ'),
        empty: empty,
      ),
      ProgressChart(
        title: t('Total reps per session', 'إجمالي التكرارات لكل حصة'),
        points: series('reps'),
        unit: t('reps', 'تكرارات'),
        empty: empty,
      ),
    ];
  }
}
