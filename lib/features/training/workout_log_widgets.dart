import 'package:flutter/material.dart';
import 'training_labels.dart';

/// Day focus is descriptive, not a superset: each exercise keeps its own sets.
class DayMuscleSelection extends StatelessWidget {
  const DayMuscleSelection({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.text('Muscle groups', 'المجموعات العضلية'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          s.text(
            'Choose one or more, such as chest + back. Leave empty to browse all exercises.',
            'اختر مجموعة أو أكثر، مثل الصدر والظهر. اتركها فارغة لعرض جميع التمارين.',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final group in TrainingLabels.muscles)
              FilterChip(
                label: Text(s.label(group)),
                selected: selected.contains(group),
                onSelected: (value) => onChanged([
                  for (final existing in selected)
                    if (existing != group) existing,
                  if (value) group,
                ]),
              ),
          ],
        ),
      ],
    );
  }
}

/// A wrapping log row stays readable on phones and at large text sizes.
class PrescriptionSummary extends StatelessWidget {
  const PrescriptionSummary({super.key, required this.row});
  final Map row;

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    final reps = row['reps'] as Map? ?? {};
    final sequence = reps['sequence'] as List? ?? [];
    final sets = row['sets'] as int?;
    final kind = reps['kind'];
    final rest = row['restSeconds'] as Map?;
    final cells = <String>[
      '${s.text('Sets', 'الجولات')}: ${sets ?? '—'}',
      if (kind == 'perSet')
        for (var i = 0; i < sequence.length; i++)
          '${s.text('Set', 'جولة')} ${i + 1}: ${sequence[i]} ${s.text('reps', 'عدّات')}',
      if (kind == 'fixed' || kind == 'range')
        '${s.text('Each set', 'كل جولة')}: ${reps['min'] ?? '—'}${kind == 'range' ? '–${reps['max'] ?? '—'}' : ''} ${s.text('reps', 'عدّات')}',
      if (kind != 'fixed' && kind != 'range' && kind != 'perSet')
        s.text('Reps: not specified', 'العدّات: غير محددة'),
      if (rest != null)
        '${s.text('Rest', 'الراحة')}: ${rest['min']}–${rest['max']} ${s.text('sec', 'ثانية')}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final text in cells)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Text(text, style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
        ],
      ),
    );
  }
}
