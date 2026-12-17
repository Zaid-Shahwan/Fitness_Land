const test = require('node:test');
const assert = require('node:assert/strict');
const { referenceBundle, validateBundle, validateTemplate, validatePrescription } = require('../services/training/reference-validation');
const legacy = require('../services/workout-library');
const clone = value => structuredClone(value);
const context = () => ({
  exercises: new Map(referenceBundle.catalog.exercises.map(e => [e.id, e])),
  equipment: new Map(referenceBundle.equipment.equipment.map(e => [e.id, e])),
  sources: new Set(referenceBundle.sources.sources.map(s => s.id)),
});

test('all local reference documents validate without Firebase or migration', () => {
  assert.deepEqual(validateBundle(), []);
});

test('official default preserves 25 source placements, 8 weeks, ranges and alternatives', () => {
  const template = referenceBundle.defaultTemplate;
  assert.equal(template.durationWeeks, 8);
  assert.deepEqual(template.sourceDurationWeeks, { min: 8, max: 12 });
  assert.deepEqual(template.days.map(d => d.entries.length), [5, 5, 5, 5, 5, 0, 0]);
  const entries = template.days.flatMap(d => d.entries);
  assert.equal(new Set(entries.map(e => e.occurrenceId)).size, 25);
  assert.ok(entries.every(e => e.targetWeightKg === null && e.equipmentIds.length === 0));
  assert.ok(entries.every(e => e.restSeconds.min === 60 && e.restSeconds.max === 120));
  const alternatives = template.days[1].entries[1];
  assert.deepEqual(alternatives.exerciseOptions, ['pull-up', 'lat-pulldown']);
  assert.equal(alternatives.selectedExerciseId, null);
  assert.deepEqual(template.days[1].entries[0].reps, { kind: 'range', min: 5, max: 8, sequence: [] });
  assert.equal(template.days[2].entries[4].reps.max, 20);
  assert.equal(template.days[4].entries[0].exerciseOptions[0], 'barbell-row');
  assert.equal(template.days[1].entries[2].exerciseOptions[0], 'barbell-row');
  assert.equal(template.days[5].kind, 'restOrActiveRecovery');
  assert.deepEqual(validateTemplate(template, context(), { forPublication: true }), []);
});

test('all legacy IDs, bilingual names and instructions remain compatible', () => {
  for (const old of legacy.exercises) {
    const current = referenceBundle.catalog.exercises.find(e => e.id === old.id);
    assert.equal(current.name.en, old.name);
    assert.equal(current.name.ar, old.nameAr);
    assert.equal(current.instructions.en, old.instructions);
    assert.equal(current.instructions.ar, old.instructionsAr);
    assert.equal(current.legacy, true);
  }
  assert.equal(referenceBundle.catalog.exercises.find(e => e.id === 'bridge').name.en, 'Bird dog');
  assert.notEqual(referenceBundle.defaultTemplate.days[2].entries[0].exerciseOptions[0], 'squat');
});

test('Arabic drafts retain raw repetitions, blank prescriptions, rest and unknown days', () => {
  const templates = referenceBundle.drafts.templates;
  assert.equal(templates.length, 4);
  assert.deepEqual(templates.map(t => t.sourceMonth), [null, 2, 3, null]);
  assert.deepEqual(templates.map(t => t.days.map(d => d.entries.length)), [
    [9, 8, 7, 0, 7, 0, 0], [9, 8, 7, 0, 6, 0, 0],
    [9, 8, 7, 0, 7, 0, 0], [9, 8, 8, 0, 6, 0, 0],
  ]);
  for (const t of templates) {
    assert.equal(t.status, 'reviewDraft');
    assert.equal(t.days[3].kind, 'rest');
    assert.equal(t.days[5].kind, 'unspecified');
    assert.equal(t.days[6].kind, 'unspecified');
    assert.ok(t.days.flatMap(d => d.entries).every(e => e.targetWeightKg === null && e.reps.kind === 'unresolved'));
    assert.ok(validateTemplate(t, context(), { forPublication: true }).length > 0);
  }
  const mismatch = templates[1].days[2].entries.at(-1);
  assert.equal(mismatch.sets, 4);
  assert.equal(mismatch.sourceReps, '15X15X15');
  assert.ok(mismatch.reviewFlags.includes('set-count-mismatch'));
  const abs = templates[0].days[4].entries.at(-1);
  assert.equal(abs.equipmentAnnotation, '31-10');
  assert.equal(abs.sets, null);
  assert.deepEqual(abs.equipmentIds, []);
  assert.equal(templates[3].days[4].entries[0].supersetId, null);
  assert.ok(templates[3].days[4].entries[0].reviewFlags.includes('superset-association'));
});

test('equipment registry has only observed IDs and traceable source rows', () => {
  const templates = referenceBundle.drafts.templates;
  const locations = new Map(templates.flatMap(t => t.days.flatMap(d => d.entries.map(e => [`${t.id}/${e.occurrenceId}`, e]))));
  for (const e of referenceBundle.equipment.equipment) {
    assert.equal(e.machineName, null);
    assert.equal(e.status, 'observed');
    for (const location of e.sourceLocations) assert.ok(locations.get(location).equipmentIds.includes(e.id));
  }
  assert.ok(!referenceBundle.equipment.equipment.some(e => e.id === '31-10' || e.id === '53'));
  assert.ok(referenceBundle.catalog.exercises.every(e => e.equipmentIds.length === 0));
});

test('validator rejects invalid alternatives, unknown equipment, duplicate occurrences and unresolved publication', () => {
  const mutate = fn => { const t = clone(referenceBundle.defaultTemplate); fn(t); return validateTemplate(t, context(), { forPublication: true }); };
  assert.ok(mutate(t => { t.days[0].entries[0].selectedExerciseId = 'curl'; }).some(e => e.includes('not an option')));
  assert.ok(mutate(t => { t.days[0].entries[0].equipmentIds = ['999']; }).some(e => e.includes('equipment')));
  assert.ok(mutate(t => { t.days[0].entries[0].equipmentIds = ['48']; }).some(e => e.includes('unverified')));
  assert.ok(mutate(t => { t.days[0].entries[1].occurrenceId = 'd1-e1'; }).some(e => e.includes('occurrence')));
  assert.ok(mutate(t => { t.days[0].entries[0].reviewFlags = ['check']; }).some(e => e.includes('review')));
  assert.ok(mutate(t => { t.durationWeeks = 13; }).some(e => e.includes('duration')));
  assert.ok(mutate(t => { t.days[0].entries[0].supersetId = 'alone'; }).some(e => e.includes('superset')));
});

test('prescriptions support fixed/range/per-set/timed targets without conflating weights and IDs', () => {
  const entry = clone(referenceBundle.defaultTemplate.days[0].entries[0]);
  entry.reps = { kind: 'perSet', min: null, max: null, sequence: [12, 10, 8, 6] };
  assert.deepEqual(validatePrescription(entry), []);
  entry.reps.sequence.pop();
  assert.ok(validatePrescription(entry).some(e => e.includes('set count')));
  entry.reps = { kind: 'fixed', min: 10, max: 10, sequence: [] };
  assert.deepEqual(validatePrescription(entry), []);
  entry.targetWeightKg = '48';
  assert.ok(validatePrescription(entry).includes('invalid targetWeightKg'));
  entry.targetWeightKg = null;
  entry.reps = { kind: 'notApplicable', min: null, max: null, sequence: [] };
  assert.ok(validatePrescription(entry).some(e => e.includes('requires a target')));
  entry.durationSeconds = 60;
  assert.deepEqual(validatePrescription(entry), []);
  entry.durationSeconds = NaN;
  assert.ok(validatePrescription(entry).includes('invalid durationSeconds'));
});


test('day focus accepts multiple groups and rejects unknown or duplicate groups', () => {
  const template = clone(referenceBundle.defaultTemplate);
  template.days[0].muscleGroups = ['chest', 'back'];
  assert.deepEqual(validateTemplate(template, context()), []);
  for (const invalid of [['chest', 'chest'], ['unapproved'], 'chest', null]) {
    template.days[0].muscleGroups = invalid;
    assert.ok(validateTemplate(template, context()).includes('invalid day muscle groups'));
  }
});
