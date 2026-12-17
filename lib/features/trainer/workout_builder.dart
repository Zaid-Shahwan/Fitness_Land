import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../../services/firebase/admin_api_service.dart';
import '../training/training_labels.dart';
import '../training/training_library_page.dart' show copyRecord;
import 'workout_validation.dart';
import '../workouts/assigned_program_view.dart';
import 'coaching_views.dart';

class WorkoutBuilder extends ConsumerStatefulWidget {
  const WorkoutBuilder({super.key, this.onSent});
  final VoidCallback? onSent;
  @override
  ConsumerState<WorkoutBuilder> createState() => WorkoutBuilderState();
}

class WorkoutBuilderState extends ConsumerState<WorkoutBuilder> {
  Map<String, dynamic>? member;
  int duration = 8, selectedDay = 1;
  String goal = 'hypertrophy';
  DateTime start = DateTime.now();
  final notes = TextEditingController();
  final days = List.generate(
    7,
    (i) => <String, dynamic>{
      'day': i + 1,
      'kind': 'training',
      'muscleGroups': <String>[],
      'entries': <Map<String, dynamic>>[],
    },
  );
  bool dirty = false, busy = false, sent = false;
  String? error, requestId;
  bool showValidation = false;
  WorkoutIssue? serverIssue;
  final scheduleKey = GlobalKey();
  final groupKeys = <String, GlobalKey>{};
  final collapsed = <String>{};
  final scrollController = ScrollController();
  Future<List<Map<String, dynamic>>>? catalog;
  @override
  void dispose() {
    notes.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void changed() {
    dirty = true;
    sent = false;
    requestId = null;
    error = null;
    serverIssue = null;
  }

  void selectMember(Map<String, dynamic> value) {
    setState(() {
      member = value;
      changed();
    });
  }

  Future<bool> confirmLeave() async {
    if (!dirty) return true;
    final s = TrainingLabels(context);
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(
              s.text('Discard unsaved program?', 'تجاهل البرنامج غير المحفوظ؟'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(s.text('Keep editing', 'متابعة التعديل')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(s.text('Discard', 'تجاهل')),
              ),
            ],
          ),
        ) ??
        false;
  }

  String get date =>
      '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
  Map<String, dynamic> get preview => {
    'kind': 'personalized',
    'title': {
      'en': '$duration-week training program',
      'ar': 'برنامج تدريبي لمدة $duration أسابيع',
    },
    'durationWeeks': duration,
    'startDate': date,
    'notes': notes.text,
    'snapshot': {'days': normalizedWorkoutDays(days)},
  };
  Future<List<Map<String, dynamic>>> loadCatalog() async {
    final api = ref.read(adminApiServiceProvider);
    final items = <Map<String, dynamic>>[];
    String? cursor;
    do {
      final page = await api.trainingRequest(
        'GET',
        'exercises',
        query: {'cursor': ?cursor},
      );
      items.addAll(
        (page['items'] as List).cast<Map<String, dynamic>>().where(
          (e) => e['trainerEligible'] == true,
        ),
      );
      cursor = page['nextCursor'];
    } while (cursor != null);
    return items;
  }

  Widget choice(
    String label,
    dynamic value,
    List<dynamic> values,
    ValueChanged<dynamic> update, {
    String Function(dynamic)? display,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<dynamic>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: values
          .map(
            (v) => DropdownMenuItem(
              value: v,
              child: Text(display?.call(v) ?? v.toString()),
            ),
          )
          .toList(),
      onChanged: busy
          ? null
          : (v) => setState(() {
              update(v);
              changed();
            }),
    ),
  );
  List<WorkoutIssue> get issues => [...workoutIssues(days), ?serverIssue];

  String issueText(WorkoutIssue issue) {
    final s = TrainingLabels(context);
    final prefix = '${s.text('Day', 'اليوم')} ${issue.day}';
    final group = issue.group == null ? '' : ' · ${s.label(issue.group!)}';
    final exercise = issue.exercise == null
        ? ''
        : ' · ${s.name(issue.exercise!)}';
    return '$prefix$group$exercise: ${s.text(issue.en, issue.ar)}';
  }

  String? validate() {
    final s = TrainingLabels(context);
    if (member == null) return s.text('Select a member.', 'اختر عضواً.');
    return issues.isEmpty ? null : issueText(issues.first);
  }

  void focusIssue(WorkoutIssue issue) {
    setState(() {
      selectedDay = issue.day;
      if (issue.group != null) collapsed.remove('${issue.day}-${issue.group}');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target =
          groupKeys['${issue.day}-${issue.group}']?.currentContext ??
          scheduleKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  bool checkForm() {
    final problem = validate();
    setState(() {
      showValidation = true;
      error = member == null ? problem : null;
    });
    if (issues.isNotEmpty) focusIssue(issues.first);
    return problem == null;
  }

  Widget inlineExercises(
    Map<String, dynamic> day,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: catalog ??= loadCatalog(),
    builder: (context, snapshot) {
      final s = TrainingLabels(context);
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => catalog = loadCatalog()),
          child: Text(
            s.text(
              'Could not load exercises. Retry',
              'تعذر تحميل التمارين. إعادة المحاولة',
            ),
          ),
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return Column(
        children: [
          for (final group in (day['muscleGroups'] as List).where(
            (g) => !TrainingLabels.groupOnlyMuscles.contains(g),
          ))
            Padding(
              key: groupKeys.putIfAbsent(
                '${day['day']}-$group',
                () => GlobalKey(),
              ),
              padding: const EdgeInsets.only(top: 16),
              child: Card(
                margin: EdgeInsets.zero,
                child: ExpansionTile(
                  key: ValueKey(
                    '${day['day']}-$group-${collapsed.contains('${day['day']}-$group')}',
                  ),
                  initiallyExpanded: !collapsed.contains(
                    '${day['day']}-$group',
                  ),
                  onExpansionChanged: (open) {
                    final id = '${day['day']}-$group';
                    if (open) {
                      collapsed.remove(id);
                    } else {
                      collapsed.add(id);
                    }
                  },
                  title: Text(s.label(group)),
                  childrenPadding: const EdgeInsets.all(12),
                  children: [
                    if (showValidation)
                      for (final issue in issues.where(
                        (i) => i.day == day['day'] && i.group == group,
                      ))
                        Text(
                          issueText(issue),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    for (final exercise in orderedOptions(
                      snapshot.data!,
                      day,
                      group,
                    ))
                      exerciseOption(exercise, day),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  List<Map<String, dynamic>> orderedOptions(
    List<Map<String, dynamic>> catalog,
    Map<String, dynamic> day,
    String group,
  ) {
    final rows = (day['entries'] as List)
        .where((r) => r['muscleGroup'] == group)
        .toList();
    final options = catalog.where((e) => e['gymCategory'] == group).toList();
    options.sort((a, b) {
      final ai = rows.indexWhere((r) => r['exerciseId'] == a['id']);
      final bi = rows.indexWhere((r) => r['exerciseId'] == b['id']);
      return (ai < 0 ? 999 : ai).compareTo(bi < 0 ? 999 : bi);
    });
    return options;
  }

  Widget exerciseOption(
    Map<String, dynamic> exercise,
    Map<String, dynamic> day,
  ) {
    final s = TrainingLabels(context), rows = day['entries'] as List;
    final index = rows.indexWhere((r) => r['exerciseId'] == exercise['id']);
    final selected = index >= 0;
    final row = selected ? rows[index] as Map<String, dynamic> : null;
    return Padding(
      key: ValueKey('exercise-${day['day']}-${exercise['id']}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: .3)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(s.name(exercise['name'])),
              value: selected,
              onChanged: busy
                  ? null
                  : (value) => setState(() {
                      if (value == true) {
                        final options =
                            exercise['equipmentOptions'] as List? ?? [];
                        rows.add(<String, dynamic>{
                          'exerciseId': exercise['id'],
                          'name': exercise['name'],
                          'muscleGroup': exercise['gymCategory'],
                          'equipmentId': options.length == 1
                              ? options.first
                              : null,
                          'sets': 4,
                          'repetitions': [12, 10, 8, 6],
                          'restSeconds': null,
                          'superset': null,
                        });
                        day['kind'] = 'training';
                      } else {
                        rows.removeAt(index);
                      }
                      changed();
                    }),
            ),
            if (row != null) ...[
              Padding(
                padding: const EdgeInsets.all(12),
                child: _InlinePrescription(
                  exercise: exercise,
                  row: row,
                  enabled: !busy,
                  onChanged: () => setState(changed),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (final delta in [-1, 1])
                    IconButton(
                      tooltip: delta < 0
                          ? s.text('Move up', 'نقل لأعلى')
                          : s.text('Move down', 'نقل لأسفل'),
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              final peers = rows
                                  .where(
                                    (r) =>
                                        r['muscleGroup'] == row['muscleGroup'],
                                  )
                                  .toList();
                              final target = peers.indexOf(row) + delta;
                              if (target >= 0 && target < peers.length) {
                                final other = rows.indexOf(peers[target]);
                                rows[index] = peers[target];
                                rows[other] = row;
                                changed();
                              }
                            }),
                      icon: Icon(
                        delta < 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> send() async {
    if (busy || sent) return;
    if (!checkForm()) return;
    final s = TrainingLabels(context);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.text('Save & Send?', 'حفظ وإرسال؟')),
        content: Text(
          '${member!['fullName']} · ${member!['membershipNumber']}\n$date · $duration ${s.text('weeks', 'أسابيع')}\n${member!['activeProgramId'] != null ? s.text('This replaces the current program. Its history will be preserved.', 'سيستبدل هذا البرنامج الحالي مع الاحتفاظ بسجله.') : s.text('The member will receive a workout-ready notification.', 'سيظهر للعضو إشعار بأن جدوله جاهز.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.text('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.text('Confirm', 'تأكيد')),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    requestId ??= List.generate(
      24,
      (_) => Random.secure().nextInt(16).toRadixString(16),
    ).join();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await ref
          .read(adminApiServiceProvider)
          .trainingRequest(
            'POST',
            'workflow/assign',
            body: {
              'requestId': requestId,
              'memberUid': member!['uid'],
              'expectedProgramId': member!['activeProgramId'],
              'durationWeeks': duration,
              'goal': goal,
              'startDate': date,
              'notes': notes.text,
              'days': normalizedWorkoutDays(days)
                  .map(
                    (d) => {
                      'day': d['day'],
                      'kind': d['kind'],
                      'muscleGroups': d['muscleGroups'],
                      'entries': (d['entries'] as List)
                          .map(
                            (r) => {
                              for (final k in [
                                'exerciseId',
                                'equipmentId',
                                'sets',
                                'repetitions',
                                'restSeconds',
                                'superset',
                              ])
                                k: r[k],
                            },
                          )
                          .toList(),
                    },
                  )
                  .toList(),
            },
          );
      if (!mounted) return;
      setState(() {
        dirty = false;
        sent = true;
        member!['activeProgramId'] = result['id'];
      });
      widget.onSent?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.text(
              'Program saved. The member’s inbox has been notified.',
              'تم حفظ البرنامج وإضافة الإشعار لصندوق العضو.',
            ),
          ),
        ),
      );
    } on AdminApiException catch (e) {
      final detail = e.details;
      if (mounted &&
          detail?['day'] is int &&
          detail!['day'] >= 1 &&
          detail['day'] <= 7) {
        final number = detail['day'] as int;
        final rows = days[number - 1]['entries'] as List;
        final matches = rows.where(
          (r) => r['exerciseId'] == detail['exerciseId'],
        );
        final equipment =
            e.code == 'invalid_equipment' || e.code == 'equipment_not_verified';
        final issue = WorkoutIssue(
          number,
          equipment
              ? 'Equipment is no longer verified. Deselect this exercise, reload options and select it again.'
              : 'This exercise selection is no longer valid. Review its group and set configuration.',
          equipment
              ? 'لم يعد الجهاز موثقاً. ألغ تحديد التمرين وأعد تحميل الخيارات ثم حدده مجدداً.'
              : 'اختيارات هذا التمرين لم تعد صالحة. راجع العضلة وإعدادات الجولات.',
          group: detail['muscleGroup'] as String?,
          exercise: matches.isEmpty
              ? null
              : (matches.first['name'] as Map).cast<String, dynamic>(),
        );
        setState(() {
          serverIssue = issue;
          showValidation = true;
          catalog = null;
        });
        focusIssue(issue);
      } else if (mounted) {
        setState(
          () => error = e.code == 'program_changed'
              ? s.text(
                  'The current program changed. Select the member again and review replacement. Your schedule is preserved.',
                  'تغير برنامج العضو. أعد اختيار العضو وراجع الاستبدال. جدولك محفوظ هنا.',
                )
              : s.text(
                  'Could not send. Check exercises and equipment, then retry. Your form is preserved.',
                  'تعذر الإرسال. تحقق من التمارين والأجهزة ثم أعد المحاولة. بياناتك محفوظة هنا.',
                ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = s.text(
            'Could not confirm sending. Retry without changing the form.',
            'تعذر تأكيد الإرسال. أعد المحاولة دون تغيير النموذج.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), day = days[selectedDay - 1];
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await confirmLeave() && context.mounted) {
          setState(() => dirty = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.maybePop(context);
          });
        }
      },
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            s.text('Workout Builder', 'بناء برنامج التمارين'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          if (member == null)
            CoachMemberSelector(onSelect: selectMember)
          else
            Card(
              child: ListTile(
                title: Text(member!['fullName']),
                subtitle: Text(member!['membershipNumber']),
                trailing: TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          member = null;
                          changed();
                        }),
                  child: Text(s.text('Change', 'تغيير')),
                ),
              ),
            ),
          const SizedBox(height: 16),
          choice(
            s.text('Duration (weeks)', 'المدة بالأسابيع'),
            duration,
            List.generate(12, (i) => i + 1),
            (v) => duration = v,
          ),
          choice(
            s.text('Goal', 'الهدف'),
            goal,
            ['strength', 'hypertrophy', 'generalFitness', 'endurance'],
            (v) => goal = v,
            display: (v) => s.label(v),
          ),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: context,
                      initialDate:
                          start.isBefore(DateTime(now.year, now.month, now.day))
                          ? now
                          : start,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: now.add(const Duration(days: 90)),
                    );
                    if (d != null && mounted) {
                      setState(() {
                        start = d;
                        changed();
                      });
                    }
                  },
            icon: const Icon(Icons.calendar_month),
            label: Text('${s.text('Start date', 'تاريخ البدء')}: $date'),
          ),
          Text(
            '${s.text('Training days', 'أيام التدريب')}: ${normalizedWorkoutDays(days).where((d) => d['kind'] == 'training').length} / 7',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 1; i <= 7; i++)
                ChoiceChip(
                  label: Text('${s.text('Day', 'اليوم')} $i'),
                  avatar: showValidation && issues.any((e) => e.day == i)
                      ? const Icon(Icons.error_outline, size: 18)
                      : null,
                  selected: i == selectedDay,
                  onSelected: busy
                      ? null
                      : (_) => setState(() => selectedDay = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            key: scheduleKey,
            contentPadding: EdgeInsets.zero,
            title: Text(s.text('Training day', 'يوم تدريب')),
            subtitle: Text(
              s.text(
                'Empty days automatically count as rest',
                'الأيام الفارغة تُحسب راحة تلقائياً',
              ),
            ),
            value: day['kind'] == 'training',
            onChanged: busy
                ? null
                : (value) async {
                    if (!value && (day['entries'] as List).isNotEmpty) {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text(
                            s.text(
                              'Clear exercises for this rest day?',
                              'حذف تمارين هذا اليوم وتحويله لراحة؟',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: Text(s.text('Cancel', 'إلغاء')),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(s.text('Confirm', 'تأكيد')),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                    }
                    if (mounted) {
                      setState(() {
                        day['kind'] = value ? 'training' : 'rest';
                        if (!value) {
                          day['entries'] = <Map<String, dynamic>>[];
                          day['muscleGroups'] = <String>[];
                        }
                        changed();
                      });
                    }
                  },
          ),
          if (day['kind'] == 'training') ...[
            Text(
              s.text(
                'Select muscle groups, then choose exercises below.',
                'اختر العضلات ثم حدد التمارين أدناه.',
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final group in TrainingLabels.muscles)
                  FilterChip(
                    label: Text(s.label(group)),
                    selected: (day['muscleGroups'] as List).contains(group),
                    onSelected: busy
                        ? null
                        : (selected) async {
                            final hasRows = (day['entries'] as List).any(
                              (r) => r['muscleGroup'] == group,
                            );
                            if (!selected && hasRows) {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: Text(
                                    s.text(
                                      'Remove this group and its exercises?',
                                      'إزالة هذه العضلة وتمارينها؟',
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: Text(s.text('Cancel', 'إلغاء')),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: Text(s.text('Confirm', 'تأكيد')),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true || !mounted) return;
                            }
                            setState(() {
                              final groups = day['muscleGroups'] as List;
                              if (selected) {
                                groups.add(group);
                              } else {
                                groups.remove(group);
                                (day['entries'] as List).removeWhere(
                                  (r) => r['muscleGroup'] == group,
                                );
                              }
                              changed();
                            });
                          },
                  ),
              ],
            ),
            if ((day['muscleGroups'] as List).any(
              (g) => !TrainingLabels.groupOnlyMuscles.contains(g),
            ))
              inlineExercises(day),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final target = await showDialog<int>(
                        context: context,
                        builder: (c) => SimpleDialog(
                          title: Text(
                            s.text(
                              'Copy day to (replaces that day)',
                              'نسخ اليوم إلى (يستبدل اليوم المحدد)',
                            ),
                          ),
                          children: [
                            for (var n = 1; n <= 7; n++)
                              if (n != selectedDay)
                                SimpleDialogOption(
                                  onPressed: () => Navigator.pop(c, n),
                                  child: Text('${s.text('Day', 'اليوم')} $n'),
                                ),
                          ],
                        ),
                      );
                      if (target != null && mounted) {
                        setState(() {
                          days[target - 1] = {
                            ...copyRecord(day),
                            'day': target,
                          };
                          changed();
                        });
                      }
                    },
              child: Text(s.text('Duplicate day', 'نسخ اليوم')),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: notes,
            maxLength: 2000,
            maxLines: 3,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: s.text(
                'Coach notes (optional)',
                'ملاحظات المدرب (اختياري)',
              ),
            ),
            onChanged: (_) => setState(changed),
          ),
          if (showValidation)
            for (final issue in issues)
              TextButton.icon(
                onPressed: () => focusIssue(issue),
                icon: const Icon(Icons.error_outline),
                label: Text(issueText(issue)),
              ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () {
                    if (!checkForm()) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: Text(s.text('Preview', 'معاينة')),
                          ),
                          body: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: AssignedProgramView(
                              program: preview,
                              preview: true,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
            child: Text(
              s.text('Preview complete program', 'معاينة البرنامج الكامل'),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: busy || sent ? null : send,
            icon: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(
              sent
                  ? s.text('Sent', 'تم الإرسال')
                  : s.text('Save & Send', 'حفظ وإرسال'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlinePrescription extends StatelessWidget {
  const _InlinePrescription({
    required this.exercise,
    required this.row,
    required this.enabled,
    required this.onChanged,
  });
  final Map<String, dynamic> exercise, row;
  final bool enabled;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    Widget select(
      String label,
      dynamic value,
      List<dynamic> values,
      ValueChanged<dynamic> update,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<dynamic>(
        key: ValueKey('$label-$value'),
        initialValue: values.contains(value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: values
            .map(
              (v) => DropdownMenuItem(
                value: v,
                child: Text(v?.toString() ?? s.text('Unspecified', 'غير محدد')),
              ),
            )
            .toList(),
        onChanged: enabled
            ? (v) {
                update(v);
                onChanged();
              }
            : null,
      ),
    );
    final options = exercise['equipmentOptions'] as List? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (options.length <= 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${s.text('Equipment number', 'رقم الجهاز')}: ${options.isEmpty ? s.text('Unspecified', 'غير محدد') : options.first}',
            ),
          )
        else
          select(
            s.text('Equipment number (not weight)', 'رقم الجهاز (ليس الوزن)'),
            row['equipmentId'],
            [null, ...options],
            (v) => row['equipmentId'] = v,
          ),
        select(
          s.text('Sets', 'الجولات'),
          row['sets'],
          List.generate(20, (i) => i + 1),
          (v) {
            final old = List<int>.from(row['repetitions']);
            row['sets'] = v;
            row['repetitions'] = List.generate(
              v,
              (i) => i < old.length ? old[i] : 12,
            );
          },
        ),
        Text(
          s.text(
            'Repetition presets (in shown order)',
            'أنماط العدّات (بنفس الترتيب المعروض)',
          ),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final preset in [
              [6, 8, 10, 12],
              [8, 10, 12, 15],
              [10, 10, 10, 10],
              [10, 12, 15],
              [15, 15, 20],
              [15, 15, 15, 15],
              [10, 10, 10],
            ])
              ActionChip(
                label: Text(preset.join(' / ')),
                onPressed: !enabled
                    ? null
                    : () {
                        row['sets'] = preset.length;
                        row['repetitions'] = List<int>.from(preset);
                        onChanged();
                      },
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < row['sets']; i++)
          select(
            '${s.text('Set', 'جولة')} ${i + 1} — ${s.text('reps', 'العدّات')}',
            row['repetitions'][i],
            List.generate(50, (n) => n + 1),
            (v) => row['repetitions'][i] = v,
          ),
        select(
          s.text('Rest (seconds)', 'الراحة (ثواني)'),
          row['restSeconds'],
          [null, ...List.generate(21, (i) => i * 15)],
          (v) => row['restSeconds'] = v,
        ),
        select(
          s.text('Superset group (optional)', 'مجموعة سوبر ست (اختياري)'),
          row['superset'],
          [null, ...List.generate(15, (i) => i + 1)],
          (v) => row['superset'] = v,
        ),
        Text(
          s.text(
            'Choose the same superset group for at least two exercises in this day.',
            'اختر نفس رقم السوبر ست لتمرينين على الأقل في هذا اليوم.',
          ),
        ),
      ],
    );
  }
}
