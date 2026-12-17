'use strict';

// Pure validation only: importing this module never initializes Firebase or writes data.
const catalog = require('../../data/training/exercise-catalog.v1.json');
const equipment = require('../../data/training/equipment-registry.v1.json');
const defaultTemplate = require('../../data/training/default-template.v1.json');
const drafts = require('../../data/training/arabic-template-drafts.v1.json');
const ambiguities = require('../../data/training/ambiguity-register.v1.json');
const sources = require('../../data/training/sources.v1.json');

const integer = (n, low, high) => Number.isInteger(n) && n >= low && n <= high;
const finite = (n, low, high) => typeof n === 'number' && Number.isFinite(n) && n >= low && n <= high;
const unique = values => new Set(values).size === values.length;

function validatePrescription(entry, { allowUnresolved = false } = {}) {
  const errors = [];
  const { sets, reps, restSeconds } = entry;
  if (!(allowUnresolved && sets === null) && !integer(sets, 1, 20)) errors.push('sets must be 1–20');
  if (!reps || !['fixed', 'range', 'perSet', 'unresolved', 'notApplicable'].includes(reps.kind)) {
    errors.push('invalid repetition kind');
  } else {
    const sequence = reps.sequence;
    if (!Array.isArray(sequence)) errors.push('repetition sequence required');
    if (reps.kind === 'unresolved' && !allowUnresolved) errors.push('unresolved repetitions');
    if (['fixed', 'range'].includes(reps.kind)) {
      if (!integer(reps.min, 1, 1000) || !integer(reps.max, 1, 1000) || reps.min > reps.max) errors.push('invalid repetition range');
      if (reps.kind === 'fixed' && reps.min !== reps.max) errors.push('fixed repetitions must match');
    } else if (reps.min !== null || reps.max !== null) errors.push('unexpected repetition range');
    if (reps.kind === 'perSet') {
      if (!Array.isArray(sequence) || sequence.length !== sets || sequence.some(n => !integer(n, 1, 1000))) errors.push('per-set repetitions must match set count');
    } else if (Array.isArray(sequence) && sequence.length) errors.push('unexpected repetition sequence');
    if (reps.kind === 'notApplicable' && entry.durationSeconds === null && entry.distanceMeters === null) errors.push('timed/distance exercise requires a target');
  }
  if (restSeconds !== null && (!restSeconds || !integer(restSeconds.min, 0, 3600) || !integer(restSeconds.max, 0, 3600) || restSeconds.min > restSeconds.max)) errors.push('invalid rest range');
  for (const [key, max] of [['targetWeightKg', 1000], ['durationSeconds', 86400], ['distanceMeters', 1000000]]) {
    if (entry[key] !== null && !finite(entry[key], key === 'targetWeightKg' ? 0 : 1, max)) errors.push(`invalid ${key}`);
  }
  if (entry.intensity !== null && !['light', 'moderate', 'hard', 'maximum'].includes(entry.intensity)) errors.push('invalid intensity');
  return errors;
}

function validateTemplate(template, context, { forPublication = false } = {}) {
  const errors = [];
  const draft = template.status === 'reviewDraft' && !forPublication;
  if (template.schemaVersion !== 1 || !integer(template.revision, 1, 1000000)) errors.push('unsupported schema/revision');
  if (!['reviewDraft', 'approvedReference'].includes(template.status)) errors.push('invalid reference status');
  if (!context.sources.has(template.sourceId)) errors.push('unknown source');
  if (!(draft && template.durationWeeks === null) && !integer(template.durationWeeks, 1, 12)) errors.push('duration must be 1–12 weeks');
  if (!Array.isArray(template.reviewFlags) || (!draft && template.reviewFlags.length)) errors.push('unresolved template review flags');
  if (!Array.isArray(template.days) || template.days.length !== 7) return [...errors, 'exactly seven day slots required'];
  if (!unique(template.days.map(d => d.day)) || template.days.some(d => !integer(d.day, 1, 7))) errors.push('invalid day numbers');
  const occurrences = new Set();
  for (const day of template.days) {
    if (day.muscleGroups !== undefined && (!Array.isArray(day.muscleGroups) ||
      day.muscleGroups.length > 10 || !unique(day.muscleGroups) ||
      day.muscleGroups.some(group => !['chest', 'back', 'shoulders', 'biceps', 'triceps', 'traps', 'forearms', 'legs', 'calves', 'abs'].includes(group)))) {
      errors.push('invalid day muscle groups');
    }
    if (!['training', 'rest', 'activeRecovery', 'restOrActiveRecovery', 'unspecified'].includes(day.kind)) errors.push('invalid day kind');
    if (!draft && day.kind === 'unspecified') errors.push('unspecified day');
    if (!Array.isArray(day.entries)) { errors.push('entries required'); continue; }
    if (['rest', 'restOrActiveRecovery', 'unspecified'].includes(day.kind) && day.entries.length) errors.push('non-training day contains exercises');
    if (day.kind === 'training' && !day.entries.length) errors.push('empty training day');
    const supersets = new Map();
    for (const entry of day.entries) {
      const prefix = `${day.day}/${entry.occurrenceId}: `;
      if (typeof entry.occurrenceId !== 'string' || !entry.occurrenceId || occurrences.has(entry.occurrenceId)) errors.push(prefix + 'duplicate/invalid occurrence ID');
      occurrences.add(entry.occurrenceId);
      errors.push(...validatePrescription(entry, { allowUnresolved: draft }).map(e => prefix + e));
      if (!Array.isArray(entry.reviewFlags) || (!draft && entry.reviewFlags.length)) errors.push(prefix + 'unresolved review flags');
      const options = entry.exerciseOptions;
      if (!Array.isArray(options) || (!draft && !options.length) || (Array.isArray(options) && (!unique(options) || options.some(id => !context.exercises.has(id))))) errors.push(prefix + 'invalid exercise options');
      if (entry.selectedExerciseId !== null && !options?.includes(entry.selectedExerciseId)) errors.push(prefix + 'selected exercise not an option');
      if (!Array.isArray(entry.equipmentIds) || !unique(entry.equipmentIds) || entry.equipmentIds.some(id => !context.equipment.has(id))) errors.push(prefix + 'unknown/duplicate equipment ID');
      // Observed machine numbers are transcription evidence, not approved associations.
      if (!draft && Array.isArray(entry.equipmentIds) && entry.equipmentIds.some(id => context.equipment.get(id)?.status !== 'verified')) errors.push(prefix + 'unverified equipment');
      if (entry.supersetId !== null) {
        if (typeof entry.supersetId !== 'string' || !entry.supersetId) errors.push(prefix + 'invalid superset ID');
        supersets.set(entry.supersetId, (supersets.get(entry.supersetId) || 0) + 1);
      }
    }
    if ([...supersets.values()].some(count => count < 2)) errors.push('superset must have at least two occurrences in the same day');
  }
  return errors;
}

function validateBundle(bundle = referenceBundle) {
  const errors = [];
  const { catalog, equipment, defaultTemplate, drafts, sources, ambiguities } = bundle;
  for (const document of [catalog, equipment, drafts, sources, ambiguities]) if (document.schemaVersion !== 1) errors.push('unsupported bundle schema');
  const lists = [catalog.exercises, equipment.equipment, sources.sources, ambiguities.issues, [defaultTemplate, ...drafts.templates]];
  for (const list of lists) if (!unique(list.map(x => x.id))) errors.push('duplicate stable ID');
  const context = {
    exercises: new Map(catalog.exercises.map(e => [e.id, e])),
    equipment: new Map(equipment.equipment.map(e => [e.id, e])),
    sources: new Set(sources.sources.map(s => s.id)),
  };
  for (const exercise of catalog.exercises) {
    if (!exercise.id || !exercise.name.en || !exercise.name.ar || !exercise.primaryMuscles.length) errors.push('incomplete catalog identity');
    if (!unique(exercise.equipmentIds) || exercise.equipmentIds.some(id => !context.equipment.has(id))) errors.push('invalid catalog equipment');
    if (exercise.equipmentIds.some(id => context.equipment.get(id)?.status !== 'verified')) errors.push('unverified catalog association');
    if (exercise.illustration !== null && (!exercise.illustration.asset.startsWith('assets/') || !exercise.illustration.license || !exercise.illustration.author)) errors.push('illustration must be bundled with provenance');
  }
  for (const item of equipment.equipment) {
    if (!/^\d+$/.test(item.id) || !['observed', 'verified'].includes(item.status) || !item.sourceLocations.length) errors.push('invalid equipment provenance');
  }
  for (const template of [defaultTemplate, ...drafts.templates]) errors.push(...validateTemplate(template, context).map(e => `${template.id}: ${e}`));
  return errors;
}

const referenceBundle = { catalog, equipment, defaultTemplate, drafts, sources, ambiguities };
module.exports = { validatePrescription, validateTemplate, validateBundle, referenceBundle };
