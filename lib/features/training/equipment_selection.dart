import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import 'training_labels.dart';

/// Options are supplied by the source-restricted backend, never typed IDs.
class EquipmentSelection extends ConsumerStatefulWidget {
  const EquipmentSelection({
    super.key,
    required this.exerciseIds,
    required this.selected,
    required this.onChanged,
  });
  final List<String> exerciseIds;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  @override
  ConsumerState<EquipmentSelection> createState() => _EquipmentSelectionState();
}

class _EquipmentSelectionState extends ConsumerState<EquipmentSelection> {
  List<String> options = [];
  bool loading = true, failed = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant EquipmentSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exerciseIds.join('|') != widget.exerciseIds.join('|')) load();
  }

  Future<void> load() async {
    final current = ++generation;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final api = ref.read(adminApiServiceProvider);
      final records = await Future.wait(
        widget.exerciseIds.map(
          (id) => api.trainingRequest('GET', 'exercises/$id'),
        ),
      );
      if (!mounted || generation != current) return;
      setState(() {
        options = records
            .expand(
              (e) => (e['equipmentOptions'] as List? ?? []).cast<String>(),
            )
            .toSet()
            .toList();
        loading = false;
      });
      if (options.length == 1 && widget.selected.isEmpty) {
        widget.onChanged([options.single]);
      }
    } catch (_) {
      if (mounted && generation == current) {
        setState(() {
          failed = true;
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    if (loading) return const LinearProgressIndicator();
    if (failed) {
      return TextButton(
        onPressed: load,
        child: Text(
          s.text('Retry equipment options', 'أعد تحميل خيارات الأجهزة'),
        ),
      );
    }
    final invalid = widget.selected.any((id) => !options.contains(id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (invalid)
          Text(
            s.text(
              'Source equipment needs verification. Keep the source annotation for review; select a verified option or leave unspecified.',
              'رقم الجهاز في المصدر يحتاج تحققاً. اختر جهازاً مؤكداً أو اتركه غير محدد.',
            ),
          ),
        DropdownButtonFormField<String>(
          key: ValueKey('${widget.selected.join(',')}-${options.join(',')}'),
          initialValue: !invalid && widget.selected.length == 1
              ? widget.selected.single
              : '',
          isExpanded: true,
          decoration: InputDecoration(
            labelText: s.text(
              'Equipment number (not weight)',
              'رقم الجهاز (ليس الوزن)',
            ),
          ),
          items: [
            DropdownMenuItem(
              value: '',
              child: Text(s.text('Unspecified', 'غير محدد')),
            ),
            for (final id in options)
              DropdownMenuItem(value: id, child: Text('#$id')),
          ],
          onChanged: (id) =>
              widget.onChanged(id == null || id.isEmpty ? [] : [id]),
        ),
      ],
    );
  }
}
