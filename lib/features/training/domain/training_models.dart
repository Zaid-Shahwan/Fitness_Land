/// Version-one reference contracts. No Firebase, authentication or UI side effects.
/// A reference marked approvedReference is not a deployed/assigned program.
library;

Map<String, dynamic> _object(Object? value) =>
    Map<String, dynamic>.from(value as Map);
List<String> _strings(Object? value) =>
    List<String>.unmodifiable((value as List).cast<String>());
List<T> _objects<T>(Object? value, T Function(Map<String, dynamic>) parse) =>
    List<T>.unmodifiable((value as List).map((v) => parse(_object(v))));
T _enum<T extends Enum>(List<T> values, Object? value) => values.firstWhere(
  (v) => v.name == value,
  orElse: () => throw FormatException('Unknown enum value: $value'),
);

enum ReferenceStatus { reviewDraft, approvedReference }

enum TrainingDayKind {
  training,
  rest,
  activeRecovery,
  restOrActiveRecovery,
  unspecified,
}

enum RepetitionKind { fixed, range, perSet, unresolved, notApplicable }

enum EquipmentStatus { observed, verified }

enum EquipmentReadingStatus { absent, clear, uncertain, unresolvedMultiple }

enum TrainingSplit { fullBody, pushPullLegs, upperLower, bro, custom }

enum ExerciseIntensity { light, moderate, hard, maximum }

enum TrackingField { reps, weightKg, durationSeconds, distanceMeters }

enum ProgramStatus { active, completedAwaitingReview, replaced }

enum SessionStatus { inProgress, completed, abandoned }

class LocalizedTrainingText {
  final String? en;
  final String? ar;
  const LocalizedTrainingText({required this.en, required this.ar});
  factory LocalizedTrainingText.fromJson(Map<String, dynamic> json) =>
      LocalizedTrainingText(
        en: json['en'] as String?,
        ar: json['ar'] as String?,
      );
}

class IntRange {
  final int min;
  final int max;
  IntRange({required this.min, required this.max}) {
    if (min < 0 || max < min) throw const FormatException('Invalid range');
  }
  factory IntRange.fromJson(Map<String, dynamic> json) =>
      IntRange(min: json['min'] as int, max: json['max'] as int);
}

class RepetitionPrescription {
  final RepetitionKind kind;
  final int? min;
  final int? max;
  final List<int> sequence;
  RepetitionPrescription({
    required this.kind,
    this.min,
    this.max,
    List<int> sequence = const [],
  }) : sequence = List.unmodifiable(sequence) {
    if (kind == RepetitionKind.fixed || kind == RepetitionKind.range) {
      if (min == null ||
          max == null ||
          min! < 1 ||
          max! > 1000 ||
          min! > max! ||
          (kind == RepetitionKind.fixed && min != max)) {
        throw const FormatException('Invalid repetition range');
      }
    } else if (min != null || max != null) {
      throw const FormatException('Unexpected repetition range');
    }
    if ((kind != RepetitionKind.perSet && sequence.isNotEmpty) ||
        sequence.any((n) => n < 1 || n > 1000)) {
      throw const FormatException('Invalid repetition sequence');
    }
  }
  factory RepetitionPrescription.fromJson(Map<String, dynamic> json) =>
      RepetitionPrescription(
        kind: _enum(RepetitionKind.values, json['kind']),
        min: json['min'] as int?,
        max: json['max'] as int?,
        sequence: (json['sequence'] as List).cast<int>(),
      );
  bool matchesSets(int? sets) =>
      kind != RepetitionKind.perSet ||
      (sets != null && sequence.length == sets && sets > 0);
}

class ExerciseIllustration {
  final String asset;
  final String license;
  final String author;
  const ExerciseIllustration({
    required this.asset,
    required this.license,
    required this.author,
  });
  factory ExerciseIllustration.fromJson(Map<String, dynamic> json) =>
      ExerciseIllustration(
        asset: json['asset'] as String,
        license: json['license'] as String,
        author: json['author'] as String,
      );
}

class TrainingExercise {
  final String id;
  final LocalizedTrainingText name;
  final List<String> aliases;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final String equipmentType;
  final List<String> equipmentIds;
  final LocalizedTrainingText instructions;
  final String? difficulty;
  final String category;
  final List<TrackingField> tracking;
  final ExerciseIllustration? illustration;
  final bool active;
  final bool legacy;
  final List<String> reviewFlags;
  TrainingExercise.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = LocalizedTrainingText.fromJson(_object(json['name'])),
      aliases = _strings(json['aliases']),
      primaryMuscles = _strings(json['primaryMuscles']),
      secondaryMuscles = _strings(json['secondaryMuscles']),
      equipmentType = json['equipmentType'] as String,
      equipmentIds = _strings(json['equipmentIds']),
      instructions = LocalizedTrainingText.fromJson(
        _object(json['instructions']),
      ),
      difficulty = json['difficulty'] as String?,
      category = json['category'] as String,
      tracking = List.unmodifiable(
        (json['tracking'] as List).map((v) => _enum(TrackingField.values, v)),
      ),
      illustration = json['illustration'] == null
          ? null
          : ExerciseIllustration.fromJson(_object(json['illustration'])),
      active = json['active'] as bool,
      legacy = json['legacy'] as bool,
      reviewFlags = _strings(json['reviewFlags']);
}

class GymEquipment {
  /// Gym identifier, never a load in kilograms. Multiple IDs may serve one exercise.
  final String id;
  final LocalizedTrainingText label;
  final String? machineName;
  final EquipmentStatus status;
  final List<String> sourceLocations;
  final List<String> reviewFlags;
  GymEquipment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      label = LocalizedTrainingText.fromJson(_object(json['label'])),
      machineName = json['machineName'] as String?,
      status = _enum(EquipmentStatus.values, json['status']),
      sourceLocations = _strings(json['sourceLocations']),
      reviewFlags = _strings(json['reviewFlags']);
}

class TrainingOccurrence {
  /// Stable within a revision. Repeated catalog exercises have different occurrences.
  final String occurrenceId;
  final List<String> exerciseOptions;
  final String? selectedExerciseId;
  final List<String> equipmentIds;
  final int? sets;
  final RepetitionPrescription reps;
  final IntRange? restSeconds;
  final double? targetWeightKg;
  final ExerciseIntensity? intensity;
  final double? durationSeconds;
  final double? distanceMeters;
  final String? supersetId;
  final String sourceLabel;
  final String? sourceNote;

  /// Literal printed string. It must not be silently interpreted as execution order.
  final String? sourceReps;
  final String? equipmentAnnotation;
  final EquipmentReadingStatus equipmentReadingStatus;
  final List<String> reviewFlags;
  TrainingOccurrence.fromJson(Map<String, dynamic> json)
    : occurrenceId = json['occurrenceId'] as String,
      exerciseOptions = _strings(json['exerciseOptions']),
      selectedExerciseId = json['selectedExerciseId'] as String?,
      equipmentIds = _strings(json['equipmentIds']),
      sets = json['sets'] as int?,
      reps = RepetitionPrescription.fromJson(_object(json['reps'])),
      restSeconds = json['restSeconds'] == null
          ? null
          : IntRange.fromJson(_object(json['restSeconds'])),
      targetWeightKg = (json['targetWeightKg'] as num?)?.toDouble(),
      intensity = json['intensity'] == null
          ? null
          : _enum(ExerciseIntensity.values, json['intensity']),
      durationSeconds = (json['durationSeconds'] as num?)?.toDouble(),
      distanceMeters = (json['distanceMeters'] as num?)?.toDouble(),
      supersetId = json['supersetId'] as String?,
      sourceLabel = json['sourceLabel'] as String,
      sourceNote = json['sourceNote'] as String?,
      sourceReps = json['sourceReps'] as String?,
      equipmentAnnotation = json['equipmentAnnotation'] as String?,
      equipmentReadingStatus = _enum(
        EquipmentReadingStatus.values,
        json['equipmentReadingStatus'],
      ),
      reviewFlags = _strings(json['reviewFlags']) {
    if (!reps.matchesSets(sets)) {
      throw const FormatException('Per-set sequence must match sets');
    }
    if (selectedExerciseId != null &&
        !exerciseOptions.contains(selectedExerciseId)) {
      throw const FormatException('Selected exercise is not an alternative');
    }
  }
}

class TrainingDay {
  final List<String> muscleGroups;
  final int day;
  final TrainingDayKind kind;
  final String label;
  final List<TrainingOccurrence> entries;
  TrainingDay.fromJson(Map<String, dynamic> json)
    : muscleGroups = _strings(json['muscleGroups'] ?? []),
      day = json['day'] as int,
      kind = _enum(TrainingDayKind.values, json['kind']),
      label = json['label'] as String,
      entries = _objects(json['entries'], TrainingOccurrence.fromJson);
}

class TrainingTemplate {
  final int schemaVersion;
  final String id;
  final int revision;
  final ReferenceStatus status;
  final LocalizedTrainingText name;
  final String sourceId;
  final int? durationWeeks;
  final IntRange? sourceDurationWeeks;
  final int? sourceMonth;
  final TrainingSplit split;
  final List<TrainingDay> days;
  final List<String> reviewFlags;
  final Map<String, Object?> guidance;
  TrainingTemplate.fromJson(Map<String, dynamic> json)
    : schemaVersion = json['schemaVersion'] as int,
      id = json['id'] as String,
      revision = json['revision'] as int,
      status = _enum(ReferenceStatus.values, json['status']),
      name = LocalizedTrainingText.fromJson(_object(json['name'])),
      sourceId = json['sourceId'] as String,
      durationWeeks = json['durationWeeks'] as int?,
      sourceDurationWeeks = json['sourceDurationWeeks'] == null
          ? null
          : IntRange.fromJson(_object(json['sourceDurationWeeks'])),
      sourceMonth = json['sourceMonth'] as int?,
      split = _enum(TrainingSplit.values, json['split']),
      days = _objects(json['days'], TrainingDay.fromJson),
      reviewFlags = _strings(json['reviewFlags']),
      guidance = Map.unmodifiable(_object(json['guidance'])) {
    if (schemaVersion != 1) {
      throw const FormatException('Unsupported training schema');
    }
    if (durationWeeks != null && (durationWeeks! < 1 || durationWeeks! > 12)) {
      throw const FormatException('Duration must be 1–12 weeks');
    }
  }
}

class ReferenceAmbiguity {
  final String id;
  final String sourceId;
  final String location;
  final String kind;
  final String detail;
  final String status;
  ReferenceAmbiguity.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      sourceId = json['sourceId'] as String,
      location = json['location'] as String,
      kind = json['kind'] as String,
      detail = json['detail'] as String,
      status = json['status'] as String;
}

/// Future persisted assignment contract; no assignment behavior is enabled in Phase 1.
class MemberTrainingProgram {
  final String id;
  final String memberId;
  final String templateId;
  final int revision;
  final DateTime startsAt;
  final DateTime endsAt;
  final ProgramStatus status;
  final String? assignedByTrainerId;
  final bool initialDefault;
  const MemberTrainingProgram({
    required this.id,
    required this.memberId,
    required this.templateId,
    required this.revision,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.assignedByTrainerId,
    required this.initialDefault,
  });
}

/// Actual performance is distinct from the prescribed targets and gym equipment IDs.
class TrainingSetLog {
  final int setNumber;
  final int? actualReps;
  final double? actualWeightKg;
  final double? durationSeconds;
  final double? distanceMeters;
  final bool completed;
  const TrainingSetLog({
    required this.setNumber,
    this.actualReps,
    this.actualWeightKg,
    this.durationSeconds,
    this.distanceMeters,
    required this.completed,
  });
}

class TrainingExerciseLog {
  final String occurrenceId;
  final String exerciseId;
  final List<TrainingSetLog> sets;
  TrainingExerciseLog({
    required this.occurrenceId,
    required this.exerciseId,
    required List<TrainingSetLog> sets,
  }) : sets = List.unmodifiable(sets);
}

class TrainingSession {
  final String id;
  final String programId;
  final int programRevision;
  final int day;
  final SessionStatus status;
  final DateTime startedAt;
  final DateTime? completedAt;
  final List<TrainingExerciseLog> exercises;
  final double? bodyweightKg;
  final double? sleepHours;
  final double? calories;
  final int? heartRate;
  final ExerciseIntensity? intensity;
  final String? notes;
  TrainingSession({
    required this.id,
    required this.programId,
    required this.programRevision,
    required this.day,
    required this.status,
    required this.startedAt,
    this.completedAt,
    required List<TrainingExerciseLog> exercises,
    this.bodyweightKg,
    this.sleepHours,
    this.calories,
    this.heartRate,
    this.intensity,
    this.notes,
  }) : exercises = List.unmodifiable(exercises);
}
