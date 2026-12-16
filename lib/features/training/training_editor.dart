import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/admin_api_service.dart';
import '../../services/firebase/firebase_providers.dart';
import '../../core/theme/app_spacing.dart';
import 'training_labels.dart';
import 'training_library_page.dart';
import 'equipment_selection.dart';
import 'workout_log_widgets.dart';

class TrainingEditor extends ConsumerStatefulWidget {
  const TrainingEditor({
    super.key,
    required this.kind,
    this.record,
    this.duplicate = false,
  });
  final String kind;
  final Map<String, dynamic>? record;
  final bool duplicate;
  @override
  ConsumerState<TrainingEditor> createState() => _TrainingEditorState();
}

class _TrainingEditorState extends ConsumerState<TrainingEditor> {
  late Map<String, dynamic> data;
  bool busy = false;
  String? error;
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    data = widget.record == null
        ? (widget.kind == 'exercises'
              ? {
                  'name': {'en': '', 'ar': ''},
                  'instructions': {'en': '', 'ar': ''},
                  'aliases': <String>[],
                  'primaryMuscles': ['chest'],
                  'secondaryMuscles': <String>[],
                  'equipmentType': 'dumbbell',
                  'equipmentIds': <String>[],
                  'tracking': ['reps', 'weightKg'],
                  'difficulty': 'beginner',
                  'category': 'strength',
                  'active': true,
                  'reviewFlags': <String>[],
                }
              : {
                  'name': {'en': '', 'ar': ''},
                  'durationWeeks': null,
                  'split': 'custom',
                  'reviewFlags': <String>[],
                  'days': [
                    for (var i = 1; i <= 7; i++)
                      {
                        'day': i,
                        'kind': 'unspecified',
                        'label': '',
                        'entries': <Map<String, dynamic>>[],
                      },
                  ],
                  'guidance': <String, dynamic>{},
                })
        : copyRecord(widget.record!);
    if (widget.kind == 'equipment') {
      data['label'] ??= {'en': '', 'ar': ''};
      data['exerciseIds'] ??= <String>[];
      data['reviewNote'] ??= '';
    }
    if (widget.duplicate) {
      data['name']['en'] = '${data['name']['en']} — copy';
      data['name']['ar'] = '${data['name']['ar']} — نسخة';
    }
  }

  Widget field(
    String label,
    String value,
    ValueChanged<String> change, {
    int lines = 1,
    bool required = true,
    bool readOnly = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      initialValue: value,
      readOnly: readOnly,
      maxLines: lines,
      maxLength: lines > 1 ? 2000 : 160,
      decoration: InputDecoration(labelText: label),
      validator: (v) => required && (v?.trim().isEmpty ?? true)
          ? TrainingLabels(context).text('Required', 'مطلوب')
          : null,
      onChanged: change,
    ),
  );
  Widget select(
    String label,
    dynamic value,
    List<dynamic> values,
    ValueChanged<dynamic> change,
  ) {
    final s = TrainingLabels(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<dynamic>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: values
            .toSet()
            .map(
              (v) => DropdownMenuItem<dynamic>(
                value: v,
                child: Text(
                  s.label(v.toString()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => change(v)),
      ),
    );
  }

  Future<Map<String, dynamic>?> pick({List<String> muscles = const []}) =>
      Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(
                TrainingLabels(context).text('Choose exercise', 'اختر التمرين'),
              ),
            ),
            body: TrainingLibraryPage(
              kind: 'exercises',
              allowedMuscles: muscles,
              onPick: (e) => Navigator.pop(context, e),
            ),
          ),
        ),
      );
  Future<void> save({bool publish = false}) async {
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final fields = widget.kind == 'exercises'
        ? [
            'name',
            'instructions',
            'aliases',
            'primaryMuscles',
            'secondaryMuscles',
            'equipmentType',
            'equipmentIds',
            'tracking',
            'difficulty',
            'category',
            'active',
            'reviewFlags',
          ]
        : widget.kind == 'equipment'
        ? ['label', 'exerciseIds', 'status', 'reviewNote']
        : [
            'name',
            'durationWeeks',
            'split',
            'days',
            'reviewFlags',
            'guidance',
            'goal',
          ];
    final body = <String, dynamic>{
      for (final f in fields)
        if (data.containsKey(f)) f: data[f],
      'expectedRevision': widget.duplicate
          ? 0
          : (widget.record?['revision'] ?? 0),
      if (widget.kind == 'templates') 'publish': publish,
      if (widget.duplicate) 'duplicateOf': widget.record!['id'],
    };
    try {
      await ref
          .read(adminApiServiceProvider)
          .trainingRequest(
            widget.record == null || widget.duplicate ? 'POST' : 'PUT',
            widget.record == null || widget.duplicate
                ? widget.kind
                : '${widget.kind}/${widget.record!['id']}',
            body: body,
          );
      if (mounted) Navigator.pop(context, true);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => error = e.code);
    } catch (_) {
      if (mounted) setState(() => error = 'service_unavailable');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context),
        equipment = widget.kind == 'equipment',
        exercise = widget.kind == 'exercises';
    final nameKey = equipment ? 'label' : 'name';
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(s.text('Edit / review', 'تعديل / مراجعة'))),
        body: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              if (widget.record != null)
                Text(
                  s.text(
                    'Saving creates a new revision. Original source evidence is retained.',
                    'الحفظ ينشئ مراجعة جديدة مع الحفاظ على بيانات المصدر الأصلية.',
                  ),
                ),
              const SizedBox(height: 16),
              field(
                s.text('English name', 'الاسم الإنجليزي'),
                data[nameKey]['en'] ?? '',
                (v) => data[nameKey]['en'] = v,
                readOnly: exercise,
              ),
              field(
                s.text('Arabic name', 'الاسم العربي'),
                data[nameKey]['ar'] ?? '',
                (v) => data[nameKey]['ar'] = v,
                readOnly: exercise,
              ),
              if (exercise) ...[
                field(
                  s.text('English instructions', 'تعليمات بالإنجليزية'),
                  data['instructions']['en'] ?? '',
                  (v) => data['instructions']['en'] = v,
                  lines: 3,
                ),
                field(
                  s.text('Arabic instructions', 'تعليمات بالعربية'),
                  data['instructions']['ar'] ?? '',
                  (v) => data['instructions']['ar'] = v,
                  lines: 3,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.text('Active', 'نشط')),
                  value: data['active'] == true,
                  onChanged: (v) => setState(() => data['active'] = v),
                ),
                Text(
                  s.text(
                    'Verify machine associations in Equipment registry before adding equipment IDs.',
                    'أكد ربط الأجهزة في سجل الأجهزة قبل إضافة معرفاتها.',
                  ),
                ),
                Text((data['equipmentOptions'] as List? ?? []).join(', ')),
              ] else if (equipment) ...[
                Text('#${data['id']}'),
                field(
                  s.text('Review evidence / notes', 'دليل المراجعة / ملاحظات'),
                  data['reviewNote'],
                  (v) => data['reviewNote'] = v,
                  lines: 3,
                ),
                select(
                  s.text('Verification', 'التحقق'),
                  data['status'],
                  ['observed', 'verified'],
                  (v) => data['status'] = v,
                ),
                for (final id in List.of(data['exerciseIds'] as List))
                  ListTile(
                    title: Text(id.toString()),
                    trailing: IconButton(
                      tooltip: s.text('Remove', 'إزالة'),
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(
                        () => (data['exerciseIds'] as List).remove(id),
                      ),
                    ),
                  ),
                OutlinedButton(
                  onPressed: () async {
                    final e = await pick();
                    if (e != null && mounted) {
                      setState(() {
                        if (!(data['exerciseIds'] as List).contains(e['id'])) {
                          (data['exerciseIds'] as List).add(e['id']);
                        }
                      });
                    }
                  },
                  child: Text(s.text('Associate exercise', 'ربط تمرين')),
                ),
              ] else ...[
                select(
                  s.text('Duration in weeks', 'المدة بالأسابيع'),
                  data['durationWeeks'],
                  [null, for (var i = 1; i <= 12; i++) i],
                  (v) => data['durationWeeks'] = v,
                ),
                select(
                  s.text('Training split', 'تقسيم التدريب'),
                  data['split'],
                  ['fullBody', 'pushPullLegs', 'upperLower', 'bro', 'custom'],
                  (v) => data['split'] = v,
                ),
                select(
                  s.text('Training goal', 'هدف التدريب'),
                  data['goal'],
                  [
                    null,
                    'strength',
                    'hypertrophy',
                    'generalFitness',
                    'endurance',
                  ],
                  (v) => data['goal'] = v,
                ),
                for (final day in data['days'] as List)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${s.text('Day', 'اليوم')} ${day['day']}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          select(
                            s.text('Day type', 'نوع اليوم'),
                            day['kind'],
                            [
                              'training',
                              'rest',
                              'activeRecovery',
                              'restOrActiveRecovery',
                              'unspecified',
                            ],
                            (v) => day['kind'] = v,
                          ),
                          if (day['kind'] == 'training') ...[
                            DayMuscleSelection(
                              selected: List<String>.from(
                                day['muscleGroups'] ?? [],
                              ),
                              onChanged: (groups) =>
                                  setState(() => day['muscleGroups'] = groups),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.text('EXERCISE LOG', 'سجل تمارين اليوم'),
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if ((day['entries'] as List).isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  s.text(
                                    'Choose exercises, then set the rounds and repetitions.',
                                    'اختر التمارين ثم حدد الجولات وعدّات كل جولة.',
                                  ),
                                ),
                              ),
                          ],
                          for (final row in day['entries'] as List) ...[
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                row['sourceLabel']?.toString() ??
                                    (row['exerciseOptions'] as List).join(
                                      ' / ',
                                    ),
                              ),
                              subtitle: PrescriptionSummary(row: row),
                              trailing: IconButton(
                                tooltip: s.text('Review', 'مراجعة'),
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () async {
                                  final changed = await Navigator.of(context)
                                      .push<Map<String, dynamic>>(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              PrescriptionEditor(row: row),
                                        ),
                                      );
                                  if (changed != null && mounted) {
                                    setState(
                                      () =>
                                          day['entries'][(day['entries']
                                                      as List)
                                                  .indexOf(row)] =
                                              changed,
                                    );
                                  }
                                },
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  tooltip: s.text('Move up', 'نقل لأعلى'),
                                  icon: const Icon(Icons.arrow_upward),
                                  onPressed: () => setState(() {
                                    final entries = day['entries'] as List;
                                    final index = entries.indexOf(row);
                                    if (index > 0) {
                                      entries.removeAt(index);
                                      entries.insert(index - 1, row);
                                    }
                                  }),
                                ),
                                IconButton(
                                  tooltip: s.text('Move down', 'نقل لأسفل'),
                                  icon: const Icon(Icons.arrow_downward),
                                  onPressed: () => setState(() {
                                    final entries = day['entries'] as List;
                                    final index = entries.indexOf(row);
                                    if (index < entries.length - 1) {
                                      entries.removeAt(index);
                                      entries.insert(index + 1, row);
                                    }
                                  }),
                                ),
                                IconButton(
                                  tooltip: s.text(
                                    'Remove from this revision',
                                    'إزالة من هذه المراجعة',
                                  ),
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () async {
                                    final remove = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: Text(
                                          s.text(
                                            'Remove from this draft?',
                                            'إزالة من هذه المسودة؟',
                                          ),
                                        ),
                                        content: Text(
                                          s.text(
                                            'The original source and saved revisions remain intact.',
                                            'يبقى المصدر الأصلي والمراجعات المحفوظة دون تغيير.',
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: Text(
                                              s.text('Cancel', 'إلغاء'),
                                            ),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: Text(
                                              s.text('Remove', 'إزالة'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (remove == true && mounted) {
                                      setState(
                                        () => (day['entries'] as List).remove(
                                          row,
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                          if (day['kind'] == 'training')
                            OutlinedButton.icon(
                              icon: const Icon(Icons.add),
                              label: Text(
                                s.text('Add exercise', 'إضافة تمرين'),
                              ),
                              onPressed: () async {
                                final e = await pick(
                                  muscles: List<String>.from(
                                    day['muscleGroups'] ?? [],
                                  ),
                                );
                                if (e == null || !mounted) return;
                                final row = <String, dynamic>{
                                  'occurrenceId':
                                      'custom-${DateTime.now().microsecondsSinceEpoch}',
                                  'exerciseOptions': [e['id']],
                                  'selectedExerciseId': e['id'],
                                  'equipmentIds':
                                      (e['equipmentOptions'] as List? ?? [])
                                              .length ==
                                          1
                                      ? List<String>.from(e['equipmentOptions'])
                                      : <String>[],
                                  'sets': null,
                                  'reps': {
                                    'kind': 'unresolved',
                                    'min': null,
                                    'max': null,
                                    'sequence': <int>[],
                                  },
                                  'restSeconds': null,
                                  'targetWeightKg': null,
                                  'durationSeconds': null,
                                  'distanceMeters': null,
                                  'intensity': null,
                                  'supersetId': null,
                                  'sourceLabel': s.name(e['name']),
                                  'sourceNote': null,
                                  'sourceReps': null,
                                  'equipmentAnnotation': null,
                                  'equipmentReadingStatus': 'absent',
                                  'reviewFlags': <String>[],
                                };
                                setState(
                                  () => (day['entries'] as List).add(row),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
              if ((data['reviewFlags'] as List? ?? []).isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  s.text(
                    'Review each issue against the original source before resolving it.',
                    'راجع كل نقطة بالرجوع إلى المصدر قبل حسمها.',
                  ),
                ),
                for (final flag in List.of(data['reviewFlags'] as List))
                  CheckboxListTile(
                    value: false,
                    title: Text(flag.toString()),
                    subtitle: Text(
                      s.text(
                        'I reviewed and resolved this issue',
                        'راجعت هذه النقطة وحسمتها',
                      ),
                    ),
                    onChanged: (_) => setState(
                      () => (data['reviewFlags'] as List).remove(flag),
                    ),
                  ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    s.text(
                      error == 'revision_conflict'
                          ? 'Another revision was saved. Reopen this record before editing.'
                          : error == 'duplicate_exercise'
                          ? 'This exercise already exists for this equipment.'
                          : 'Could not save. Check required fields, unresolved review flags, exercise mappings and verified equipment. Retry after correction.',
                      error == 'revision_conflict'
                          ? 'حُفظت مراجعة أخرى. أعد فتح السجل قبل التعديل.'
                          : error == 'duplicate_exercise'
                          ? 'التمرين موجود لهذا الجهاز.'
                          : 'تعذر الحفظ. تحقق من الحقول ونقاط المراجعة وربط التمارين والأجهزة المؤكدة ثم أعد المحاولة.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : () => save(),
                child: Text(s.text('Save new revision', 'حفظ مراجعة جديدة')),
              ),
              if (widget.kind == 'templates')
                OutlinedButton(
                  onPressed: busy ? null : () => save(publish: true),
                  child: Text(s.text('Validate and publish', 'تحقق وانشر')),
                ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}

class PrescriptionEditor extends StatefulWidget {
  const PrescriptionEditor({super.key, required this.row});
  final Map row;
  @override
  State<PrescriptionEditor> createState() => _PrescriptionEditorState();
}

class _PrescriptionEditorState extends State<PrescriptionEditor> {
  late Map<String, dynamic> row;
  @override
  void initState() {
    super.initState();
    row = copyRecord(Map<String, dynamic>.from(widget.row));
  }

  Widget choose(
    String label,
    dynamic value,
    List<dynamic> options,
    ValueChanged<dynamic> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<dynamic>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: {...options, value}
          .map(
            (v) => DropdownMenuItem<dynamic>(
              value: v,
              child: Text(
                v == null ? '—' : TrainingLabels(context).label(v.toString()),
              ),
            ),
          )
          .toList(),
      onChanged: (v) => setState(() => change(v)),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), reps = row['reps'] as Map;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.text('Review prescription', 'مراجعة الوصفة')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            row['sourceLabel']?.toString() ?? '',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (row['sourceReps'] != null)
            Text(
              '${s.text('Original sequence', 'التسلسل الأصلي')}: ${row['sourceReps']}',
            ),
          Text(
            '${s.text('Original equipment annotation', 'رقم الجهاز في المصدر')}: ${row['equipmentAnnotation'] ?? '—'}',
          ),
          Text(
            '${s.text('Exercise options', 'خيارات التمرين')}: ${(row['exerciseOptions'] as List).join(' / ')}',
          ),
          OutlinedButton(
            onPressed: () async {
              final e = await Navigator.of(context).push<Map<String, dynamic>>(
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(
                      title: Text(s.text('Choose exercise', 'اختر التمرين')),
                    ),
                    body: TrainingLibraryPage(
                      kind: 'exercises',
                      onPick: (e) => Navigator.pop(context, e),
                    ),
                  ),
                ),
              );
              if (e != null && mounted) {
                setState(() {
                  row['exerciseOptions'] = [e['id']];
                  row['selectedExerciseId'] = e['id'];
                  row['equipmentIds'] =
                      (e['equipmentOptions'] as List? ?? []).length == 1
                      ? List<String>.from(e['equipmentOptions'])
                      : <String>[];
                });
              }
            },
            child: Text(s.text('Select exercise mapping', 'اختر ربط التمرين')),
          ),
          choose(
            s.text('Sets', 'الجولات'),
            row['sets'],
            [null, for (var i = 1; i <= 20; i++) i],
            (v) {
              row['sets'] = v;
            },
          ),
          choose(
            s.text('Source repetition preset', 'نمط التكرارات من المصدر'),
            null,
            [
              null,
              '6×8×10×12',
              '8×10×12×15',
              '10×10×10×10',
              '10×12×15',
              '15×15×20',
              '15×15×15×15',
              '10×10×10',
            ],
            (v) {
              if (v == null) return;
              final sequence = (v as String).split('×').map(int.parse).toList();
              row['sets'] ??= sequence.length;
              reps['kind'] = 'perSet';
              reps['min'] = null;
              reps['max'] = null;
              reps['sequence'] = sequence;
            },
          ),
          if (reps['kind'] == 'perSet' &&
              row['sets'] != (reps['sequence'] as List).length)
            Text(
              s.text(
                'Set count must match the repetition sequence. Review the source inconsistency.',
                'يجب أن يتطابق عدد الجولات مع عدد التكرارات في التسلسل. راجع تعارض المصدر.',
              ),
            ),
          choose(
            s.text('Repetition type', 'نوع التكرارات'),
            reps['kind'],
            ['unresolved', 'fixed', 'range', 'perSet', 'notApplicable'],
            (v) {
              reps['kind'] = v;
              reps['min'] = v == 'fixed' || v == 'range' ? 10 : null;
              reps['max'] = v == 'fixed' || v == 'range' ? 10 : null;
              reps['sequence'] = v == 'perSet'
                  ? List.filled(row['sets'] ?? 1, 10)
                  : <int>[];
            },
          ),
          if (reps['kind'] == 'fixed' || reps['kind'] == 'range') ...[
            choose(
              s.text('Minimum repetitions', 'أقل تكرارات'),
              reps['min'],
              [for (var i = 1; i <= 50; i++) i],
              (v) {
                reps['min'] = v;
                if (reps['kind'] == 'fixed') reps['max'] = v;
              },
            ),
            if (reps['kind'] == 'range')
              choose(
                s.text('Maximum repetitions', 'أعلى تكرارات'),
                reps['max'],
                [for (var i = 1; i <= 50; i++) i],
                (v) => reps['max'] = v,
              ),
          ],
          if (reps['kind'] == 'perSet')
            for (var i = 0; i < (reps['sequence'] as List).length; i++)
              choose(
                '${s.text('Set', 'الجولة')} ${i + 1}',
                reps['sequence'][i],
                [for (var n = 1; n <= 50; n++) n],
                (v) => reps['sequence'][i] = v,
              ),
          if (reps['kind'] == 'notApplicable') ...[
            choose(
              s.text('Duration (seconds)', 'المدة (ثانية)'),
              row['durationSeconds'],
              [null, for (var i = 15; i <= 3600; i += 15) i],
              (v) => row['durationSeconds'] = v,
            ),
            choose(
              s.text('Distance (m)', 'المسافة (م)'),
              row['distanceMeters'],
              [null, for (var i = 100; i <= 10000; i += 100) i],
              (v) => row['distanceMeters'] = v,
            ),
          ],
          choose(
            s.text('Minimum rest (seconds)', 'أقل راحة (ثانية)'),
            row['restSeconds']?['min'],
            [null, for (var i = 0; i <= 300; i += 15) i],
            (v) => row['restSeconds'] = v == null
                ? null
                : {'min': v, 'max': row['restSeconds']?['max'] ?? v},
          ),
          choose(
            s.text('Maximum rest (seconds)', 'أعلى راحة (ثانية)'),
            row['restSeconds']?['max'],
            [null, for (var i = 0; i <= 300; i += 15) i],
            (v) => row['restSeconds'] = v == null
                ? null
                : {'min': row['restSeconds']?['min'] ?? v, 'max': v},
          ),
          Text(
            s.text(
              'Equipment IDs are independent of target weight. Keep source numbers until verified in the registry.',
              'معرفات الأجهزة مستقلة عن الوزن. احتفظ بأرقام المصدر حتى تأكيدها في السجل.',
            ),
          ),
          EquipmentSelection(
            exerciseIds: (row['exerciseOptions'] as List).cast<String>(),
            selected: (row['equipmentIds'] as List).cast<String>(),
            onChanged: (ids) => setState(() => row['equipmentIds'] = ids),
          ),
          for (final flag in List.of(row['reviewFlags'] as List))
            CheckboxListTile(
              value: false,
              title: Text(flag.toString()),
              subtitle: Text(
                s.text('Reviewed and resolved', 'تمت المراجعة والحسم'),
              ),
              onChanged: (_) =>
                  setState(() => (row['reviewFlags'] as List).remove(flag)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed:
                reps['kind'] == 'perSet' &&
                    row['sets'] != (reps['sequence'] as List).length
                ? null
                : () => Navigator.pop(context, row),
            child: Text(s.text('Apply to draft', 'تطبيق على المسودة')),
          ),
        ],
      ),
    );
  }
}
