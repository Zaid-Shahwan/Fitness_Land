import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../training/training_labels.dart';

class CoachDashboard extends ConsumerStatefulWidget {
  const CoachDashboard({super.key, required this.onCreate});
  final VoidCallback onCreate;
  @override
  ConsumerState<CoachDashboard> createState() => CoachDashboardState();
}

class CoachDashboardState extends ConsumerState<CoachDashboard> {
  late Future<Map<String, dynamic>> data;
  @override
  void initState() {
    super.initState();
    load();
  }

  void refresh() => setState(load);
  void load() {
    data = ref
        .read(adminApiServiceProvider)
        .trainingRequest('GET', 'workflow/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          s.text('Your coaching workspace', 'مساحة التدريب'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: widget.onCreate,
          icon: const Icon(Icons.add),
          label: Text(s.text('Create Workout Program', 'إنشاء برنامج تمارين')),
        ),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: () => setState(load),
                child: Text(
                  s.text('Could not load. Retry', 'تعذر التحميل. أعد المحاولة'),
                ),
              );
            }
            final value = snapshot.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final metric in [
                  ['members', 'Members', 'الأعضاء'],
                  ['active', 'Your active programs', 'برامجك الحالية'],
                  [
                    'awaiting',
                    'Members awaiting a program',
                    'أعضاء بانتظار برنامج',
                  ],
                  ['completed', 'Your completed programs', 'برامجك المنتهية'],
                ])
                  Card(
                    child: ListTile(
                      title: Text(s.text(metric[1], metric[2])),
                      trailing: Text(
                        '${value[metric[0]] ?? 0}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  s.text('Recent assignments', 'آخر البرامج المرسلة'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if ((value['activity'] as List? ?? []).isEmpty)
                  Text(s.text('No assignments yet', 'لا توجد برامج مرسلة بعد')),
                for (final item in value['activity'] as List? ?? [])
                  ListTile(
                    title: Text(item['memberName'] ?? ''),
                    subtitle: Text(s.name(item['title'])),
                  ),
                TextButton(
                  onPressed: () => setState(load),
                  child: Text(s.text('Refresh', 'تحديث')),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class CoachMemberSelector extends ConsumerStatefulWidget {
  const CoachMemberSelector({
    super.key,
    required this.onSelect,
    this.onProgress,
  });
  final ValueChanged<Map<String, dynamic>> onSelect;
  final ValueChanged<Map<String, dynamic>>? onProgress;
  @override
  ConsumerState<CoachMemberSelector> createState() =>
      _CoachMemberSelectorState();
}

class _CoachMemberSelectorState extends ConsumerState<CoachMemberSelector> {
  final search = TextEditingController();
  final items = <Map<String, dynamic>>[];
  Timer? debounce;
  String? cursor, error;
  int generation = 0;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    load(true);
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> load(bool reset) async {
    final version = ++generation;
    setState(() {
      loading = true;
      error = null;
      if (reset) {
        items.clear();
        cursor = null;
      }
    });
    try {
      final result = await ref
          .read(adminApiServiceProvider)
          .trainingRequest(
            'GET',
            'workflow/members',
            query: {
              'q': search.text,
              if (!reset && cursor != null) 'cursor': cursor!,
            },
          );
      if (!mounted || version != generation) return;
      setState(() {
        items.addAll(
          (result['items'] as List? ?? []).cast<Map<String, dynamic>>(),
        );
        cursor = result['nextCursor'];
      });
    } catch (_) {
      if (mounted && version == generation) setState(() => error = 'failed');
    } finally {
      if (mounted && version == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: search,
          decoration: InputDecoration(
            labelText: s.text(
              'Search name or membership number',
              'ابحث بالاسم أو رقم العضوية',
            ),
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (_) {
            debounce?.cancel();
            generation++;
            debounce = Timer(
              const Duration(milliseconds: 350),
              () => load(true),
            );
          },
        ),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          TextButton(
            onPressed: () => load(items.isEmpty),
            child: Text(s.text('Retry', 'إعادة المحاولة')),
          ),
        if (!loading && error == null && items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              s.text('No matches on this page', 'لا توجد نتائج في هذه الصفحة'),
            ),
          ),
        for (final member in items)
          ListTile(
            title: Text(member['fullName']),
            subtitle: Text(member['membershipNumber']),
            trailing: widget.onProgress == null
                ? const Icon(Icons.chevron_right)
                : IconButton(
                    icon: const Icon(Icons.insights),
                    tooltip: s.text('Workout progress', 'تقدم التمارين'),
                    onPressed: () => widget.onProgress!(member),
                  ),
            onTap: () => widget.onSelect(member),
          ),
        if (cursor != null)
          TextButton(
            onPressed: loading ? null : () => load(false),
            child: Text(s.text('Load more', 'تحميل المزيد')),
          ),
      ],
    );
  }
}
