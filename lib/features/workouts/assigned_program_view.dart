import 'package:flutter/material.dart';
import '../training/training_labels.dart';
import 'official_gym_plan_image.dart';

class AssignedProgramView extends StatefulWidget {
  const AssignedProgramView({
    super.key,
    required this.program,
    this.preview = false,
  });
  final Map<String, dynamic> program;
  final bool preview;
  @override
  State<AssignedProgramView> createState() => _AssignedProgramViewState();
}

class _AssignedProgramViewState extends State<AssignedProgramView> {
  int selected = 1;
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), p = widget.program;
    final days = (p['snapshot']['days'] as List).cast<Map>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.name(p['title']),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (p['trainerName'] != null)
          Text('${s.text('Trainer', 'المدرب')}: ${p['trainerName']}'),
        Text(
          '${p['startDate']} · ${p['durationWeeks']} ${s.text('weeks', 'أسابيع')}',
        ),
        if (p['status'] != null) Text(s.label(p['status'])),
        if (p['status'] == 'completed')
          Text(
            s.text(
              'Program completed. Awaiting trainer review.',
              'انتهى البرنامج. بانتظار مراجعة المدرب.',
            ),
          ),
        const SizedBox(height: 16),
        if (p['kind'] == 'official')
          const OfficialGymPlanImage()
        else ...[
          if (!widget.preview)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final day in days)
                  ChoiceChip(
                    label: Text('${s.text('Day', 'اليوم')} ${day['day']}'),
                    selected: selected == day['day'],
                    onSelected: (_) => setState(() => selected = day['day']),
                  ),
              ],
            ),
          for (final day in days.where(
            (d) => widget.preview || d['day'] == selected,
          )) ...[
            const SizedBox(height: 16),
            Text(
              '${s.text('Day', 'اليوم')} ${day['day']}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (day['kind'] == 'rest')
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(s.text('Rest day', 'يوم راحة')),
              ),
            for (final group in day['muscleGroups'] as List? ?? []) ...[
              const SizedBox(height: 12),
              Text(
                s.label(group),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (TrainingLabels.groupOnlyMuscles.contains(group) &&
                  !(day['entries'] as List).any(
                    (r) => r['muscleGroup'] == group,
                  ))
                Text(s.text('Muscle group only', 'مجموعة عضلية فقط')),
              for (final row in (day['entries'] as List).where(
                (r) => r['muscleGroup'] == group,
              ))
                Semantics(
                  container: true,
                  child: Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.name(row['name']),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            Text(
                              '${s.text('Equipment', 'الجهاز')}: ${row['equipmentId'] ?? '—'}',
                            ),
                            Text(
                              '${s.text('Sets', 'الجولات')}: ${row['sets']}',
                            ),
                            if (row['restSeconds'] != null)
                              Text(
                                '${s.text('Rest', 'الراحة')}: ${row['restSeconds']} ${s.text('sec', 'ثانية')}',
                              ),
                            if (row['superset'] != null)
                              Text(
                                '${s.text('Superset', 'سوبر ست')}: ${row['superset']}',
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (
                              var i = 0;
                              i < (row['repetitions'] as List).length;
                              i++
                            )
                              Text(
                                '${s.text('Set', 'جولة')} ${i + 1}: ${row['repetitions'][i]} ${s.text('reps', 'عدّات')}',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
          if ((p['notes'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              s.text('Coach notes', 'ملاحظات المدرب'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(p['notes']),
          ],
        ],
      ],
    );
  }
}
