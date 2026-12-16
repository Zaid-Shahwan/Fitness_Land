import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/training/domain/training_models.dart';

Map<String, dynamic> readReference(String name) =>
    jsonDecode(File('backend/data/training/$name.v1.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('Dart consumes the canonical backend default reference contract', () {
    final template = TrainingTemplate.fromJson(
      readReference('default-template'),
    );
    expect(template.durationWeeks, 8);
    expect(template.days.length, 7);
    expect(template.days.expand((d) => d.entries).length, 25);
    final alternatives = template.days[1].entries[1];
    expect(alternatives.exerciseOptions, ['pull-up', 'lat-pulldown']);
    expect(alternatives.selectedExerciseId, isNull);
    expect(alternatives.restSeconds!.min, 60);
    expect(alternatives.restSeconds!.max, 120);
    expect(() => template.days.clear(), throwsUnsupportedError);
    expect(
      () => alternatives.exerciseOptions.add('curl'),
      throwsUnsupportedError,
    );
  });

  test(
    'Dart parses every draft, catalog entry, equipment record and ambiguity',
    () {
      final templates =
          (readReference('arabic-template-drafts')['templates'] as List)
              .map((j) => TrainingTemplate.fromJson(j as Map<String, dynamic>))
              .toList();
      expect(templates.length, 4);
      expect(
        templates.every((t) => t.status == ReferenceStatus.reviewDraft),
        isTrue,
      );
      final mismatch = templates[1].days[2].entries.last;
      expect(mismatch.sourceReps, '15X15X15');
      expect(mismatch.sets, 4);
      expect(mismatch.reps.kind, RepetitionKind.unresolved);
      final catalog = (readReference('exercise-catalog')['exercises'] as List)
          .map((j) => TrainingExercise.fromJson(j as Map<String, dynamic>))
          .toList();
      expect(catalog.where((e) => e.legacy).length, 9);
      expect(catalog.singleWhere((e) => e.id == 'bridge').name.en, 'Bird dog');
      final equipment =
          (readReference('equipment-registry')['equipment'] as List)
              .map((j) => GymEquipment.fromJson(j as Map<String, dynamic>))
              .toList();
      expect(
        equipment.every((e) => e.status == EquipmentStatus.observed),
        isTrue,
      );
      final issues = (readReference('ambiguity-register')['issues'] as List)
          .map((j) => ReferenceAmbiguity.fromJson(j as Map<String, dynamic>))
          .toList();
      expect(issues.any((i) => i.kind == 'sets'), isTrue);
    },
  );

  test('prescriptions reject malformed ranges and per-set mismatches', () {
    expect(() => IntRange(min: 120, max: 60), throwsFormatException);
    expect(
      () => RepetitionPrescription(kind: RepetitionKind.fixed, min: 8, max: 12),
      throwsFormatException,
    );
    final json = readReference('default-template');
    final row = Map<String, dynamic>.from(json['days'][0]['entries'][0] as Map);
    row['reps'] = {
      'kind': 'perSet',
      'min': null,
      'max': null,
      'sequence': [12, 10, 8],
    };
    expect(() => TrainingOccurrence.fromJson(row), throwsFormatException);
    row['sets'] = 3;
    expect(TrainingOccurrence.fromJson(row).reps.sequence, [12, 10, 8]);
    row['selectedExerciseId'] = 'unknown';
    expect(() => TrainingOccurrence.fromJson(row), throwsFormatException);
  });

  test(
    'unknown schemas and enum values fail rather than silently changing meaning',
    () {
      final json = readReference('default-template');
      json['schemaVersion'] = 2;
      expect(() => TrainingTemplate.fromJson(json), throwsFormatException);
      json['schemaVersion'] = 1;
      json['status'] = 'published';
      expect(() => TrainingTemplate.fromJson(json), throwsFormatException);
    },
  );
}
