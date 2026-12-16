import '../training/training_labels.dart';

/// A blank day is rest; selected groups without exercises remain incomplete.
List<Map<String, dynamic>> normalizedWorkoutDays(
  List<Map<String, dynamic>> days,
) => days
    .map(
      (day) => <String, dynamic>{
        ...day,
        'kind':
            (day['entries'] as List).isEmpty &&
                (day['muscleGroups'] as List).isEmpty
            ? 'rest'
            : day['kind'],
      },
    )
    .toList();

class WorkoutIssue {
  const WorkoutIssue(this.day, this.en, this.ar, {this.group, this.exercise});
  final int day;
  final String en, ar;
  final String? group;
  final Map<String, dynamic>? exercise;
}

List<WorkoutIssue> workoutIssues(List<Map<String, dynamic>> days) {
  final issues = <WorkoutIssue>[];
  var training = 0;
  for (final day in normalizedWorkoutDays(days)) {
    final number = day['day'] as int;
    final groups = day['muscleGroups'] as List;
    final rows = day['entries'] as List;
    if (day['kind'] == 'rest') {
      if (groups.isNotEmpty || rows.isNotEmpty) {
        issues.add(
          WorkoutIssue(
            number,
            'Rest day still contains selections. Confirm clearing it or make it a training day.',
            'يوم الراحة يحتوي اختيارات. أكد إزالتها أو حوّله ليوم تدريب.',
          ),
        );
      }
      continue;
    }
    for (final group in groups) {
      if (!TrainingLabels.groupOnlyMuscles.contains(group) &&
          !rows.any((r) => r['muscleGroup'] == group)) {
        issues.add(
          WorkoutIssue(
            number,
            'Select at least one exercise for this muscle group.',
            'اختر تمريناً واحداً على الأقل لهذه العضلة.',
            group: group,
          ),
        );
      }
    }
    if (rows.isNotEmpty || groups.any(TrainingLabels.groupOnlyMuscles.contains)) {
      training++;
    }
    final supersets = <int, int>{};
    for (final row in rows) {
      final group = row['muscleGroup'] as String?;
      void add(String en, String ar) => issues.add(
        WorkoutIssue(
          number,
          en,
          ar,
          group: group,
          exercise: (row['name'] as Map?)?.cast<String, dynamic>(),
        ),
      );
      if (!groups.contains(group)) {
        add('Select this exercise’s muscle group.', 'حدد عضلة هذا التمرين.');
      }
      final sets = row['sets'], reps = row['repetitions'];
      if (sets is! int ||
          sets < 1 ||
          sets > 20 ||
          reps is! List ||
          reps.length != sets ||
          reps.any((r) => r is! int || r < 1 || r > 50)) {
        add(
          'Choose 1–20 sets and 1–50 repetitions for every set.',
          'اختر 1–20 جولة و1–50 عدة لكل جولة.',
        );
      }
      final rest = row['restSeconds'], superset = row['superset'];
      if (rest != null &&
          (rest is! int || rest < 0 || rest > 300 || rest % 15 != 0)) {
        add('Choose a valid rest duration.', 'اختر مدة راحة صحيحة.');
      }
      if (superset != null) {
        if (superset is! int || superset < 1 || superset > 15) {
          add('Choose a valid superset group.', 'اختر مجموعة سوبر ست صحيحة.');
        } else {
          supersets.update(superset, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    for (final row in rows) {
      if (row['superset'] != null && supersets[row['superset']] == 1) {
        issues.add(
          WorkoutIssue(
            number,
            'Choose the same superset for another exercise in this day.',
            'اختر نفس السوبر ست لتمرين آخر في هذا اليوم.',
            group: row['muscleGroup'],
            exercise: (row['name'] as Map?)?.cast<String, dynamic>(),
          ),
        );
      }
    }
  }
  if (training == 0 && issues.isEmpty) {
    issues.add(
      const WorkoutIssue(
        1,
        'Select at least one exercise to create a training day.',
        'اختر تمريناً واحداً على الأقل لإنشاء يوم تدريب.',
      ),
    );
  }
  return issues;
}
