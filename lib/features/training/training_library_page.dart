import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/admin_api_service.dart';
import '../../services/firebase/firebase_providers.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/workspace_design.dart';
import 'training_labels.dart';
import 'training_editor.dart';
import 'workout_log_widgets.dart';
import 'domain/training_models.dart';
import '../workouts/official_gym_plan_image.dart';

Map<String, dynamic> copyRecord(Map<String, dynamic> value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

class TrainingLibraryPage extends ConsumerStatefulWidget {
  const TrainingLibraryPage({
    super.key,
    required this.kind,
    this.onPick,
    this.allowedMuscles = const [],
  });
  final String kind;
  final List<String> allowedMuscles;
  final ValueChanged<Map<String, dynamic>>? onPick;
  @override
  ConsumerState<TrainingLibraryPage> createState() =>
      TrainingLibraryPageState();
}

class TrainingLibraryPageState extends ConsumerState<TrainingLibraryPage> {
  final _search = TextEditingController();
  final _items = <Map<String, dynamic>>[];
  final _exercisePages = <String, Map<String, dynamic>>{};
  Timer? _debounce;
  String? _cursor, _error;
  String _muscle = '', _equipment = '';
  bool _loading = false;
  int _generation = 0;
  AdminApiService get api => ref.read(adminApiServiceProvider);
  Future<void> refresh() {
    _exercisePages.clear();
    return _load(reset: true);
  }

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = reset ? '' : (_cursor ?? '');
      final localExercises = widget.kind == 'exercises';
      final result =
          (localExercises ? _exercisePages[page] : null) ??
          await api.trainingRequest(
            'GET',
            widget.kind,
            query: {
              'q': localExercises ? '' : _search.text.trim(),
              if (!localExercises && _muscle.isNotEmpty) 'muscle': _muscle,
              if (!localExercises && _equipment.isNotEmpty)
                'equipment': _equipment,
              if (!reset && _cursor != null) 'cursor': _cursor!,
            },
          );
      if (!mounted || generation != _generation) return;
      if (localExercises) _exercisePages[page] = result;
      setState(() {
        if (reset) _items.clear();
        for (final raw in result['items'] as List) {
          final item = Map<String, dynamic>.from(raw as Map);
          if (widget.kind == 'exercises' && item['trainerEligible'] != true) {
            continue;
          }
          if (localExercises) {
            final search = _search.text.trim().toLowerCase();
            if (search.isNotEmpty &&
                !jsonEncode([
                  item['name'],
                  item['aliases'],
                  item['id'],
                ]).toLowerCase().contains(search)) {
              continue;
            }
            if (widget.allowedMuscles.isNotEmpty &&
                !widget.allowedMuscles.contains(item['gymCategory'])) {
              continue;
            }
            if (_muscle.isNotEmpty && item['gymCategory'] != _muscle) continue;
            if (_equipment.isNotEmpty && item['equipmentType'] != _equipment) {
              continue;
            }
          }
          if (!_items.any((e) => e['id'] == item['id'])) _items.add(item);
        }
        _cursor = result['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _error = 'load');
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(Map<String, dynamic> item) async {
    if (widget.onPick != null) {
      widget.onPick!(item);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrainingDetailPage(
          kind: widget.kind,
          id: item['id'] as String,
          onChanged: () {
            if (mounted) refresh();
          },
        ),
      ),
    );
  }

  Future<void> _editTemplate(
    Map<String, dynamic> item, {
    bool duplicate = false,
  }) async {
    try {
      final record = await api.trainingRequest(
        'GET',
        'templates/${item['id']}',
      );
      if (!mounted) return;
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => TrainingEditor(
            kind: 'templates',
            record: record,
            duplicate: duplicate,
          ),
        ),
      );
      if (changed == true && mounted) refresh();
    } catch (_) {
      if (mounted) setState(() => _error = 'load');
    }
  }

  Future<void> _create() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => TrainingEditor(kind: widget.kind)),
    );
    if (changed == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), theme = Theme.of(context);
    final exercises = widget.kind == 'exercises',
        equipment = widget.kind == 'equipment';
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        key: PageStorageKey('training-${widget.kind}'),
        padding: const EdgeInsets.all(AppSpacing.page),
        itemCount: _items.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeading(
                  title: exercises
                      ? s.text('Exercise Library', 'مكتبة التمارين')
                      : equipment
                      ? s.text('Equipment registry', 'سجل الأجهزة')
                      : s.text('Program Templates', 'قوالب البرامج'),
                  subtitle: equipment
                      ? s.text(
                          'Numbers identify gym equipment, never weights.',
                          'الأرقام معرّفات أجهزة النادي وليست أوزاناً.',
                        )
                      : s.text(
                          'Explore, review and build on your gym’s training knowledge.',
                          'تصفح وراجع وطوّر محتوى التدريب في ناديك.',
                        ),
                ),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: s.text('Search', 'بحث'),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce = Timer(
                      const Duration(milliseconds: 300),
                      () => _load(reset: true),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.cardGap),
                if (exercises) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width:
                            (MediaQuery.sizeOf(context).width - 40).clamp(
                              200,
                              400,
                            ) /
                            2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _muscle,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: s.text('Muscle', 'العضلة'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text(s.text('All', 'الكل')),
                            ),
                            ...TrainingLabels.muscles.map(
                              (v) => DropdownMenuItem(
                                value: v,
                                child: Text(
                                  s.label(v),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            _muscle = v!;
                            _load(reset: true);
                          },
                        ),
                      ),
                      SizedBox(
                        width:
                            (MediaQuery.sizeOf(context).width - 40).clamp(
                              200,
                              400,
                            ) /
                            2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _equipment,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: s.text('Equipment', 'الجهاز'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text(s.text('All', 'الكل')),
                            ),
                            ...TrainingLabels.equipment.map(
                              (v) => DropdownMenuItem(
                                value: v,
                                child: Text(
                                  s.label(v),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            _equipment = v!;
                            _load(reset: true);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.cardGap),
                  if (widget.onPick == null)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: Text(s.text('Equipment', 'الأجهزة')),
                            ),
                            body: const TrainingLibraryPage(kind: 'equipment'),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.tag),
                      label: Text(s.text('Equipment registry', 'سجل الأجهزة')),
                    ),
                ],
                if (exercises && widget.onPick == null)
                  const SizedBox(height: AppSpacing.cardGap),
                if (widget.kind == 'templates' && widget.onPick == null)
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add),
                    label: Text(
                      exercises
                          ? s.text('Create exercise', 'إضافة تمرين')
                          : s.text('Create template', 'إنشاء قالب'),
                    ),
                  ),
                const SizedBox(height: AppSpacing.section),
                if (_loading && _items.isEmpty) const ContentSkeleton(),
                if (_loading && _items.isNotEmpty)
                  const LinearProgressIndicator(),
                if (_error != null)
                  Column(
                    children: [
                      Text(
                        s.text(
                          'Could not load. Your previous results are retained.',
                          'تعذر التحميل. النتائج السابقة محفوظة.',
                        ),
                      ),
                      TextButton(
                        onPressed: () => _load(reset: true),
                        child: Text(s.text('Retry', 'إعادة المحاولة')),
                      ),
                    ],
                  ),
                if (!_loading && _items.isEmpty && _error == null)
                  Text(
                    s.text(
                      'No matching results on this page. Continue loading to search later pages.',
                      'لا توجد نتائج في هذه الصفحة. تابع التحميل للبحث في الصفحات التالية.',
                    ),
                  ),
              ],
            );
          }
          if (index == _items.length + 1) {
            return _cursor == null
                ? const SizedBox(height: 24)
                : TextButton(
                    onPressed: _loading ? null : () => _load(),
                    child: Text(s.text('Load more', 'تحميل المزيد')),
                  );
          }
          final e = _items[index - 1];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              onTap: () => _open(e),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.page),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        equipment
                            ? Icons.tag
                            : exercises
                            ? Icons.fitness_center
                            : Icons.assignment_outlined,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.name(e['name'] ?? e['label'] ?? e['id']),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            exercises
                                ? '${s.label((e['gymCategory'] ?? (e['primaryMuscles'] as List).first).toString())} · ${s.label(e['equipmentType'])}'
                                : equipment
                                ? '#${e['id']} · ${s.label(e['status'])}'
                                : '${s.label(e['publicationStatus'] ?? 'draft')} · ${s.text('Revision', 'مراجعة')} ${e['revision']}',
                          ),
                          if (!exercises && !equipment) ...[
                            Text(
                              '${e['trainingDays']} ${s.text('training days', 'أيام تدريب')} · ${e['restDays']} ${s.text('rest / recovery days', 'أيام راحة / استشفاء')}',
                            ),
                            Text(
                              '${e['exercises']} ${s.text('exercises', 'تمارين')} · ${e['durationWeeks'] ?? '—'} ${s.text('weeks', 'أسابيع')}',
                            ),
                            if (e['goal'] != null) Text(e['goal'].toString()),
                            if ((e['unspecifiedDays'] as num? ?? 0) > 0)
                              Text(
                                s.text(
                                  'Unspecified days require review',
                                  'الأيام غير المحددة تحتاج مراجعة',
                                ),
                              ),
                          ],
                          if (!exercises && !equipment && widget.onPick == null)
                            Wrap(
                              spacing: 4,
                              children: [
                                TextButton(
                                  onPressed: () => _open(e),
                                  child: Text(s.text('Preview', 'معاينة')),
                                ),
                                TextButton(
                                  onPressed: () => _editTemplate(e),
                                  child: Text(s.text('Review', 'مراجعة')),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _editTemplate(e, duplicate: true),
                                  child: Text(s.text('Duplicate', 'نسخ')),
                                ),
                              ],
                            ),
                          if (e['active'] == false)
                            Text(
                              s.text('Inactive', 'غير نشط'),
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          if ((e['reviewFlags'] as List? ?? []).isNotEmpty)
                            Text(
                              s.text(
                                'Trainer review required',
                                'مراجعة المدرب مطلوبة',
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class TrainingDetailPage extends ConsumerStatefulWidget {
  const TrainingDetailPage({
    super.key,
    required this.kind,
    required this.id,
    this.revision,
    this.onChanged,
  });
  final String kind, id;
  final int? revision;
  final VoidCallback? onChanged;
  @override
  ConsumerState<TrainingDetailPage> createState() => _TrainingDetailPageState();
}

class _TrainingDetailPageState extends ConsumerState<TrainingDetailPage> {
  late Future<Map<String, dynamic>> _detail;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _detail = ref
        .read(adminApiServiceProvider)
        .trainingRequest(
          'GET',
          '${widget.kind}/${widget.id}${widget.revision == null ? '' : '/revisions/${widget.revision}'}',
        )
        .then((record) {
          // Reuse the Phase 1 contracts at the API boundary before rendering.
          switch (widget.kind) {
            case 'exercises':
              TrainingExercise.fromJson(record);
            case 'templates':
              TrainingTemplate.fromJson(record);
            case 'equipment':
              GymEquipment.fromJson(record);
          }
          return record;
        });
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.text('Details', 'التفاصيل'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(_reload),
                child: Text(s.text('Retry', 'إعادة المحاولة')),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: ContentSkeleton(),
            );
          }
          final e = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              SectionHeading(
                title: s.name(e['name'] ?? e['label'] ?? e['id']),
                subtitle: '${s.text('Revision', 'مراجعة')} ${e['revision']}',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (widget.revision == null &&
                      e['id'] != OfficialGymPlanImage.programId)
                    FilledButton.icon(
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(s.text('Edit / review', 'تعديل / مراجعة')),
                      onPressed: () async {
                        final changed = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) =>
                                TrainingEditor(kind: widget.kind, record: e),
                          ),
                        );
                        if (mounted && changed == true) {
                          setState(_reload);
                          widget.onChanged?.call();
                        }
                      },
                    ),
                  if (widget.kind == 'templates' && widget.revision == null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.copy),
                      label: Text(s.text('Duplicate', 'نسخ')),
                      onPressed: () async {
                        final changed = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => TrainingEditor(
                              kind: widget.kind,
                              record: e,
                              duplicate: true,
                            ),
                          ),
                        );
                        if (mounted && changed == true) {
                          widget.onChanged?.call();
                        }
                      },
                    ),
                ],
              ),
              if (widget.revision == null)
                TextButton.icon(
                  icon: const Icon(Icons.history),
                  label: Text(
                    s.text(
                      'Revision history / original source',
                      'المراجعات / المصدر الأصلي',
                    ),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TrainingRevisionsPage(
                        kind: widget.kind,
                        id: widget.id,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.section),
              if ((e['reviewFlags'] as List? ?? []).isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '${s.text('Review required', 'مراجعة مطلوبة')}: ${(e['reviewFlags'] as List).join(', ')}',
                    ),
                  ),
                ),
              if (widget.kind == 'exercises') ...[
                Icon(
                  Icons.fitness_center,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                Center(
                  child: Text(
                    s.text(
                      'Equipment icon — illustration unavailable',
                      'رمز جهاز — الرسم التوضيحي غير متوفر',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(s.name(e['instructions'])),
                Text(s.name(e['contentNote'])),
                const SizedBox(height: 16),
                Text(
                  '${s.label(e['equipmentType'])} · ${s.label(e['difficulty'])}',
                ),
                Text(
                  '${s.text('Equipment IDs', 'معرفات الأجهزة')}: ${(e['equipmentIds'] as List).join(', ')}',
                ),
                Text(
                  '${s.text('Tracking', 'التتبع')}: ${(e['tracking'] as List).map((v) => s.label(v)).join(', ')}',
                ),
                Text(
                  '${s.text('Aliases', 'أسماء محلية')}: ${(e['aliases'] as List).join(', ')}',
                ),
              ],
              if (widget.kind == 'equipment') ...[
                Text(
                  s.text(
                    'Observed numbers are not verified exercise associations.',
                    'الأرقام المرصودة ليست ربطاً مؤكداً بالتمارين.',
                  ),
                ),
                Text('${s.label(e['status'])}\n${e['reviewNote'] ?? ''}'),
                SelectableText(
                  const JsonEncoder.withIndent(
                    '  ',
                  ).convert(e['sourceLocations']),
                ),
              ],
              if (widget.kind == 'templates' &&
                  e['id'] == OfficialGymPlanImage.programId)
                const OfficialGymPlanImage(),
              if (widget.kind == 'templates' &&
                  e['id'] != OfficialGymPlanImage.programId) ...[
                if (const [
                  'arabic-sheet-a',
                  'arabic-month-2',
                  'arabic-month-3',
                  'arabic-sheet-d',
                ].contains(e['sourceId']))
                  ExpansionTile(
                    title: Text(
                      s.text('Original source image', 'صورة الجدول الأصلي'),
                    ),
                    children: [
                      OfficialGymPlanImage(
                        sourceAsset: 'assets/workouts/${e['sourceId']}.jpg',
                        title: s.text('Original source', 'المصدر الأصلي'),
                      ),
                    ],
                  ),
                Text(
                  '${s.label(e['publicationStatus'] ?? 'draft')} · ${e['durationWeeks'] ?? '—'} ${s.text('weeks', 'أسابيع')}',
                ),
                if (e['guidance'] != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    s.text(
                      'Original guidance (source language)',
                      'الإرشادات الأصلية (بلغة المصدر)',
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final value in (e['guidance'] as Map).values)
                    Text(value is List ? value.join('\n') : value.toString()),
                ],
                for (final day in e['days'] as List)
                  Card(
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      title: Text(
                        '${s.text('Day', 'اليوم')} ${day['day']} · ${s.label(day['kind'])}',
                      ),
                      children: [
                        if ((day['muscleGroups'] as List? ?? []).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              (day['muscleGroups'] as List)
                                  .map((g) => s.label(g.toString()))
                                  .join(' + '),
                            ),
                          ),
                        for (final row in day['entries'] as List)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row['sourceLabel']?.toString() ??
                                      (row['exerciseOptions'] as List).join(
                                        ' / ',
                                      ),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  '${s.text('Options', 'الخيارات')}: ${(row['exerciseOptions'] as List).join(' / ')}',
                                ),
                                PrescriptionSummary(row: row),
                                if (row['sourceReps'] != null)
                                  Text(
                                    '${s.text('Original sequence', 'التسلسل الأصلي')}: ${row['sourceReps']}',
                                  ),
                                Text(
                                  '${s.text('Equipment IDs, not weights', 'معرفات أجهزة وليست أوزاناً')}: ${row['equipmentAnnotation'] ?? (row['equipmentIds'] as List).join(', ')}',
                                ),
                                Text(
                                  '${s.text('Rest', 'الراحة')}: ${row['restSeconds'] == null ? '—' : '${row['restSeconds']['min']}–${row['restSeconds']['max']} s'}',
                                ),
                                if ((row['reviewFlags'] as List).isNotEmpty)
                                  Text(
                                    s.text(
                                      'Requires trainer review',
                                      'تحتاج مراجعة المدرب',
                                    ),
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

String repetitionLabel(dynamic reps, TrainingLabels s) {
  if (reps['kind'] == 'perSet') return (reps['sequence'] as List).join(' / ');
  if (reps['kind'] == 'fixed') return '${reps['min']}';
  if (reps['kind'] == 'range') return '${reps['min']}–${reps['max']}';
  return s.label(reps['kind']);
}

class TrainingRevisionsPage extends ConsumerStatefulWidget {
  const TrainingRevisionsPage({
    super.key,
    required this.kind,
    required this.id,
  });
  final String kind, id;
  @override
  ConsumerState<TrainingRevisionsPage> createState() =>
      _TrainingRevisionsPageState();
}

class _TrainingRevisionsPageState extends ConsumerState<TrainingRevisionsPage> {
  late Future<Map<String, dynamic>> result;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    result = ref
        .read(adminApiServiceProvider)
        .trainingRequest('GET', '${widget.kind}/${widget.id}/revisions');
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.text('Revision history', 'سجل المراجعات'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(load),
                child: Text(s.text('Retry', 'إعادة المحاولة')),
              ),
            );
          }
          if (!snapshot.hasData) return const ContentSkeleton();
          final items = snapshot.data!['items'] as List;
          final revisions = {
            if (!widget.id.startsWith('custom-')) 1,
            ...items.map((e) => e['revision'] as int),
          }.toList()..sort((a, b) => b.compareTo(a));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                s.text(
                  'Latest 20 saved revisions and the original reference. Historical revisions are read-only.',
                  'آخر ٢٠ مراجعة محفوظة والمرجع الأصلي. المراجعات السابقة للقراءة فقط.',
                ),
              ),
              for (final revision in revisions)
                Card(
                  child: ListTile(
                    title: Text('${s.text('Revision', 'مراجعة')} $revision'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TrainingDetailPage(
                          kind: widget.kind,
                          id: widget.id,
                          revision: revision,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
