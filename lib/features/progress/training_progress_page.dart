import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import '../training/training_labels.dart';
import 'progress_chart.dart';
import 'progress_page.dart' show LegacyProgressPage;

final trainingSummaryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, uid) {
      if (ref.watch(authStateProvider).value?.uid != uid) {
        throw StateError('Account changed');
      }
      final keep = ref.keepAlive();
      final timer = Timer(const Duration(minutes: 2), keep.close);
      ref.onDispose(timer.cancel);
      return ref.watch(memberAuthApiProvider).trainingProgress(uid, 'summary');
    });

class MemberTrainingProgress extends ConsumerStatefulWidget {
  const MemberTrainingProgress({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<MemberTrainingProgress> createState() =>
      _MemberTrainingProgressState();
}

class _MemberTrainingProgressState
    extends ConsumerState<MemberTrainingProgress> {
  String range = '30', metric = 'maxKg';
  String? exercise;
  Future<Map<String, dynamic>>? series, weights;
  final seriesItems = <Map<String, dynamic>>[],
      weightItems = <Map<String, dynamic>>[],
      extraRecords = <Map<String, dynamic>>[];
  String? seriesCursor, weightCursor, recordCursor;
  bool saving = false, recordsLoaded = false;
  int seriesGeneration = 0, weightGeneration = 0;
  Future<Map<String, dynamic>> request(
    String path,
    Map<String, String> query,
  ) async {
    try {
      return await ref
          .read(memberAuthApiProvider)
          .trainingProgress(
            widget.uid,
            Uri(path: path, queryParameters: query).toString(),
          );
    } catch (_) {
      return {'failed': true, 'items': <Map<String, dynamic>>[]};
    }
  }

  void chooseSeries(String? key) {
    final generation = ++seriesGeneration;
    exercise = key;
    seriesItems.clear();
    seriesCursor = null;
    if (key != null) {
      series = request('strength', {'key': key, 'range': range}).then((v) {
        if (!mounted || generation != seriesGeneration) return v;
        seriesItems.addAll((v['items'] as List).cast<Map<String, dynamic>>());
        seriesCursor = v['cursor'];
        return v;
      });
    }
  }

  void chooseWeight() {
    final generation = ++weightGeneration;
    weightItems.clear();
    weightCursor = null;
    weights = request('weight', {'range': range}).then((v) {
      if (!mounted || generation != weightGeneration) return v;
      weightItems.addAll((v['items'] as List).cast<Map<String, dynamic>>());
      weightCursor = v['cursor'];
      return v;
    });
  }

  Future<void> editWeight([Map<String, dynamic>? old]) async {
    final s = TrainingLabels(context);
    final selected = old == null
        ? await showDatePicker(
            context: context,
            firstDate: DateTime(2000),
            lastDate: DateTime.now(),
            initialDate: DateTime.now(),
          )
        : DateTime.parse(old['date']);
    if (selected == null || !mounted) return;
    final date = selected.toIso8601String().substring(0, 10);
    old ??= weightItems.where((v) => v['date'] == date).firstOrNull;
    if (old == null) {
      final found = await request('weight', {'date': date});
      if (!mounted || found['failed'] == true) return;
      old = (found['measurement'] as Map?)?.cast<String, dynamic>();
    }
    final controller = TextEditingController(
          text: old?['weightKg']?.toString() ?? '',
        ),
        form = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.text('Body weight (kg)', 'وزن الجسم (كغ)')),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              final n = double.tryParse(v ?? '');
              return n == null || !n.isFinite || n <= 0 || n > 1000
                  ? '0 < kg ≤ 1000'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.text('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, true);
            },
            child: Text(s.text('Save', 'حفظ')),
          ),
        ],
      ),
    );
    final value = double.tryParse(controller.text);
    controller.dispose();
    if (accepted == true) await saveWeight(date, value, old?['version'] ?? 0);
  }

  Future<void> saveWeight(String date, double? weight, int version) async {
    setState(() => saving = true);
    try {
      await ref
          .read(memberAuthApiProvider)
          .trainingProgress(
            widget.uid,
            'weight',
            body: {'date': date, 'weightKg': weight, 'version': version},
          );
      if (mounted) setState(chooseWeight);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TrainingLabels(context).text(
                'Could not save. Refresh and review this measurement before retrying.',
                'تعذر الحفظ. حدّث وراجع القياس قبل إعادة المحاولة.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget card(String title, String value, String explanation) => SizedBox(
    width: 152,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            const SizedBox(height: 8),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            Text(explanation, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context),
        snapshot = ref.watch(trainingSummaryProvider(widget.uid));
    return Scaffold(
      appBar: AppBar(
        title: Text(s.text('Progress', 'التقدم')),
        actions: [
          IconButton(
            tooltip: s.text('Measurements and goals', 'القياسات والأهداف'),
            icon: const Icon(Icons.straighten),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LegacyProgressPage(),
              ),
            ),
          ),
          IconButton(
            tooltip: s.text('Refresh', 'تحديث'),
            onPressed: () {
              ref.invalidate(trainingSummaryProvider(widget.uid));
              setState(() {
                chooseSeries(exercise);
                chooseWeight();
              });
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () =>
                ref.invalidate(trainingSummaryProvider(widget.uid)),
            child: Text(s.text('Retry', 'إعادة المحاولة')),
          ),
        ),
        data: (data) {
          final calendar = data['calendar'] as Map,
              records = [
                ...(data['records'] as List).cast<Map<String, dynamic>>(),
                ...extraRecords,
              ];
          if (exercise == null && records.isNotEmpty) {
            chooseSeries(records.first['key']);
          }
          if (weights == null) {
            chooseWeight();
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  card(
                    s.text('Completed workouts', 'الحصص المنتهية'),
                    '${data['finished']}',
                    s.text('Includes partial finishes', 'تشمل الإنهاء الجزئي'),
                  ),
                  card(
                    s.text('Consistency', 'الانتظام'),
                    calendar['consistency'] == null
                        ? '—'
                        : '${calendar['consistency']}%',
                    s.text(
                      'Full sessions / due training days in current program',
                      'الحصص الكاملة / أيام التدريب المستحقة للبرنامج الحالي',
                    ),
                  ),
                  card(
                    s.text('Training streak', 'تتابع التدريب'),
                    '${calendar['streak']}',
                    s.text(
                      'Scheduled training days; rest excluded',
                      'أيام التدريب المجدولة؛ دون الراحة',
                    ),
                  ),
                  card(
                    s.text('Personal records', 'الأرقام الشخصية'),
                    '${data['personalRecordCount']}',
                    s.text(
                      'From completed sets only',
                      'من الجولات المكتملة فقط',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.text('Weekly activity', 'نشاط الأسبوع'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in calendar['weekly'])
                    Chip(
                      avatar: Icon(
                        d['state'] == 'completed'
                            ? Icons.check_circle
                            : d['state'] == 'partial'
                            ? Icons.timelapse
                            : d['state'] == 'rest'
                            ? Icons.bedtime_outlined
                            : d['state'] == 'missed'
                            ? Icons.event_busy
                            : Icons.event_outlined,
                        size: 18,
                      ),
                      label: Text(
                        '${d['date']} · ${activityLabel(s, d['state'])}',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in ['7', '30', '90', 'all'])
                    ChoiceChip(
                      label: Text(
                        value == 'all'
                            ? s.text('All time', 'كل الوقت')
                            : '$value ${s.text('days', 'يوماً')}',
                      ),
                      selected: range == value,
                      onSelected: (_) => setState(() {
                        range = value;
                        chooseSeries(exercise);
                        chooseWeight();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.text('Strength progress', 'تطور القوة'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (records.isEmpty)
                Text(
                  s.text(
                    'Complete a logged set to see strength progress.',
                    'أكمل جولة مسجلة لعرض تقدم القوة.',
                  ),
                ),
              if (records.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey(exercise),
                  initialValue: exercise,
                  isExpanded: true,
                  items: [
                    for (final r in records)
                      DropdownMenuItem(
                        value: r['key'] as String,
                        child: Text(
                          '${s.name(r['name'])}${r['equipmentId'] == null ? '' : ' · #${r['equipmentId']}'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => chooseSeries(v)),
                ),
                if ((recordsLoaded ? recordCursor : data['recordsCursor']) !=
                    null)
                  TextButton(
                    onPressed: () async {
                      final page = await request('records', {
                        'cursor': recordsLoaded
                            ? recordCursor
                            : data['recordsCursor'],
                      });
                      if (mounted && page['failed'] != true) {
                        setState(() {
                          extraRecords.addAll(
                            (page['items'] as List)
                                .cast<Map<String, dynamic>>(),
                          );
                          recordCursor = page['cursor'];
                          recordsLoaded = true;
                        });
                      }
                    },
                    child: Text(
                      s.text('More logged exercises', 'تمارين مسجلة إضافية'),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in ['maxKg', 'repetitions', 'volume'])
                      ChoiceChip(
                        label: Text(metricLabel(s, m)),
                        selected: metric == m,
                        onSelected: (_) => setState(() => metric = m),
                      ),
                  ],
                ),
                FutureBuilder<Map<String, dynamic>>(
                  future: series,
                  builder: (c, snapshot) {
                    if (snapshot.hasError || snapshot.data?['failed'] == true) {
                      return TextButton(
                        onPressed: () => setState(() => chooseSeries(exercise)),
                        child: Text(s.text('Retry chart', 'إعادة تحميل الرسم')),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const LinearProgressIndicator();
                    }
                    final sorted = [...seriesItems]
                      ..sort(
                        (a, b) => (a['date'] as String).compareTo(b['date']),
                      );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ProgressChart(
                          title: metricLabel(s, metric),
                          points: [
                            for (final p in sorted)
                              if (p[metric] != null)
                                (
                                  date: DateTime.parse(p['date']),
                                  value: (p[metric] as num).toDouble(),
                                ),
                          ],
                          unit: metric == 'maxKg'
                              ? 'kg'
                              : metric == 'volume'
                              ? 'kg × reps'
                              : s.text('reps', 'عدّات'),
                          empty: s.text(
                            'No recorded points in this period',
                            'لا توجد نقاط مسجلة في الفترة',
                          ),
                        ),
                        if (sorted.length > 1)
                          Text(
                            '${s.text('Previous performance', 'الأداء السابق')}: ${sorted[sorted.length - 2][metric]}',
                          ),
                        if (seriesCursor != null)
                          TextButton(
                            onPressed: () async {
                              final generation = seriesGeneration;
                              final page = await request('strength', {
                                'key': exercise!,
                                'range': range,
                                'cursor': seriesCursor!,
                              });
                              if (mounted &&
                                  generation == seriesGeneration &&
                                  page['failed'] != true) {
                                setState(() {
                                  seriesItems.addAll(
                                    (page['items'] as List)
                                        .cast<Map<String, dynamic>>(),
                                  );
                                  seriesCursor = page['cursor'];
                                });
                              }
                            },
                            child: Text(
                              s.text('Load older points', 'تحميل نقاط أقدم'),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                Card(
                  child: ExpansionTile(
                    title: Text(s.text('Personal records', 'الأرقام الشخصية')),
                    children: [
                      for (final r in records.where((r) => r['maxKg'] != null))
                        ListTile(
                          title: Text(s.name(r['name'])),
                          subtitle: Text(
                            '${r['maxKg']} kg × ${r['bestReps']} · ${r['date']}${r['equipmentId'] == null ? '' : ' · #${r['equipmentId']}'}${r['previous'] == null ? '' : '\n${s.text('Previous', 'السابق')}: ${r['previous']['maxKg']} kg × ${r['previous']['bestReps']}'}',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                s.text('Body weight — private', 'وزن الجسم — خاص'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              FilledButton.icon(
                onPressed: saving ? null : () => editWeight(),
                icon: const Icon(Icons.add),
                label: Text(s.text('Add measurement', 'إضافة قياس')),
              ),
              FutureBuilder<Map<String, dynamic>>(
                future: weights,
                builder: (c, snapshot) {
                  if (snapshot.hasError || snapshot.data?['failed'] == true) {
                    return TextButton(
                      onPressed: () => setState(chooseWeight),
                      child: Text(
                        s.text('Retry measurements', 'إعادة تحميل القياسات'),
                      ),
                    );
                  }
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final ordered = [
                    ...weightItems,
                  ]..sort((a, b) => (a['date'] as String).compareTo(b['date']));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProgressChart(
                        title: s.text('Body weight', 'وزن الجسم'),
                        points: [
                          for (final p in ordered)
                            (
                              date: DateTime.parse(p['date']),
                              value: (p['weightKg'] as num).toDouble(),
                            ),
                        ],
                        unit: s.text('kg', 'كغ'),
                        empty: s.text(
                          'No measurements in this period',
                          'لا توجد قياسات في الفترة',
                        ),
                      ),
                      if (ordered.isNotEmpty)
                        Text(
                          '${s.text('Latest displayed measurement', 'آخر قياس معروض')}: ${ordered.last['weightKg']} kg',
                        ),
                      if (ordered.length > 1) ...[
                        Text(
                          '${s.text('Previous', 'السابق')}: ${ordered[ordered.length - 2]['weightKg']} kg',
                        ),
                        Text(
                          '${s.text('Change across displayed measurements', 'التغير بين القياسات المعروضة')}: ${progressNumber(ordered.last['weightKg'] - ordered.first['weightKg'])} kg',
                        ),
                      ],
                      Card(
                        child: ExpansionTile(
                          title: Text(
                            s.text('Measurement history', 'سجل القياسات'),
                          ),
                          children: [
                            for (final p in ordered.reversed)
                              ListTile(
                                title: Text(
                                  '${p['date']} · ${p['weightKg']} kg',
                                ),
                                trailing: Wrap(
                                  children: [
                                    IconButton(
                                      tooltip: s.text('Edit', 'تعديل'),
                                      onPressed: saving
                                          ? null
                                          : () => editWeight(p),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: s.text('Delete', 'حذف'),
                                      onPressed: saving
                                          ? null
                                          : () async {
                                              final ok = await showDialog<bool>(
                                                context: context,
                                                builder: (c) => AlertDialog(
                                                  title: Text(
                                                    s.text(
                                                      'Delete this weight measurement?',
                                                      'حذف قياس الوزن؟',
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            c,
                                                            false,
                                                          ),
                                                      child: Text(
                                                        s.text(
                                                          'Cancel',
                                                          'إلغاء',
                                                        ),
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            c,
                                                            true,
                                                          ),
                                                      child: Text(
                                                        s.text('Delete', 'حذف'),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (ok == true) {
                                                await saveWeight(
                                                  p['date'],
                                                  null,
                                                  p['version'],
                                                );
                                              }
                                            },
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (weightCursor != null)
                        TextButton(
                          onPressed: () async {
                            final generation = weightGeneration;
                            final page = await request('weight', {
                              'range': range,
                              'cursor': weightCursor!,
                            });
                            if (mounted &&
                                generation == weightGeneration &&
                                page['failed'] != true) {
                              setState(() {
                                weightItems.addAll(
                                  (page['items'] as List)
                                      .cast<Map<String, dynamic>>(),
                                );
                                weightCursor = page['cursor'];
                              });
                            }
                          },
                          child: Text(
                            s.text(
                              'Load older measurements',
                              'تحميل قياسات أقدم',
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (data['program'] != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.text('Program progress', 'تقدم البرنامج'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(s.name(data['program']['title'])),
                        Text(
                          '${s.text('Finished sessions', 'الجلسات المنتهية')}: ${data['programFinished'] ?? 0}',
                        ),
                        Text(
                          '${calendar['elapsedDays']} / ${data['program']['durationWeeks'] * 7} ${s.text('days', 'يوماً')}',
                        ),
                        LinearProgressIndicator(
                          value:
                              (calendar['elapsedDays'] /
                                      (data['program']['durationWeeks'] * 7))
                                  .clamp(0.0, 1.0),
                        ),
                        Text(
                          '${s.text('Completed scheduled days', 'أيام التدريب المكتملة')}: ${calendar['completedDates']} / ${calendar['scheduled']}',
                        ),
                        Text(
                          '${s.text('Remaining days', 'الأيام المتبقية')}: ${calendar['remainingDays']}',
                        ),
                        if (calendar['status'] == 'completed')
                          Text(
                            s.text(
                              'Awaiting trainer review',
                              'بانتظار مراجعة المدرب',
                            ),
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

  String metricLabel(TrainingLabels s, String key) => switch (key) {
    'maxKg' => s.text('Highest weight', 'أعلى وزن'),
    'volume' => s.text('Training volume', 'الحجم التدريبي'),
    _ => s.text('Repetitions', 'العدّات'),
  };
  String activityLabel(TrainingLabels s, String key) => switch (key) {
    'completed' => s.text('Completed', 'مكتمل'),
    'partial' => s.text('Partial', 'جزئي'),
    'rest' => s.text('Rest', 'راحة'),
    'missed' => s.text('Missed', 'فائت'),
    'upcoming' => s.text('Upcoming', 'قادم'),
    _ => s.text('No scheduled program', 'لا يوجد برنامج مجدول'),
  };
}
