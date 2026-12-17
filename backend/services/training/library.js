'use strict';
const { createHash, randomUUID } = require('node:crypto');
const { FieldPath } = require('firebase-admin/firestore');
const { referenceBundle, validateTemplate } = require('./reference-validation');
const catalog = require('../../data/training/exercise-catalog.v2.json');
const eligibility = require('./eligibility');
const muscles = ['chest','back','shoulders','biceps','triceps','quads','hamstrings','glutes','adductors','calves','abs','traps','forearms','cardio','fullBody'];
const equipmentTypes = ['barbell','dumbbell','cable','smithMachine','hammerStrength','machine','bodyweight','cardioEquipment','unspecified'];
const clone = x => JSON.parse(JSON.stringify(x));
const normalize = x => x.normalize('NFKC').trim().toLocaleLowerCase().replace(/\s+/g, ' ');
const fail = (code, status = 400, details = []) => { throw Object.assign(new Error(code), { code, status, details }); };
const text = (x, max = 160) => typeof x === 'string' && x.trim().length > 0 && x.length <= max;
const idValid = x => typeof x === 'string' && /^[a-zA-Z0-9][a-zA-Z0-9_-]{0,99}$/.test(x);
const localized = x => x && text(x.en, 2000) && text(x.ar, 2000);
const arr = (x, allowed, max = 20) => Array.isArray(x) && x.length <= max && new Set(x).size === x.length && x.every(v => allowed.includes(v));
const bases = {
  exercises: new Map(catalog.exercises.map(e => [e.id, e])),
  equipment: new Map(referenceBundle.equipment.equipment.map(e => [e.id, { ...e, revision: 1 }])),
  templates: new Map([referenceBundle.defaultTemplate, ...referenceBundle.drafts.templates].map(e => [e.id, { ...e, publicationStatus: 'draft', immutableSource: true }])),
};
const collections = { exercises: 'trainingExercises', equipment: 'trainingEquipment', templates: 'trainingTemplates' };
const exerciseFields = ['name','aliases','primaryMuscles','secondaryMuscles','equipmentType','equipmentIds','instructions','difficulty','category','tracking','active','reviewFlags'];
const templateFields = ['name','durationWeeks','split','days','reviewFlags','guidance','goal'];
const equipmentFields = ['label','exerciseIds','status','reviewNote'];
function validateExercise(e) {
  const errors = [];
  if (!localized(e.name) || !text(e.name.en,160) || !text(e.name.ar,160) || !localized(e.instructions)) errors.push('bilingual_name_and_instructions_required');
  if (!Array.isArray(e.aliases) || e.aliases.length > 30 || e.aliases.some(a => !text(a, 100))) errors.push('invalid_aliases');
  if (!arr(e.primaryMuscles, muscles) || !e.primaryMuscles.length || !arr(e.secondaryMuscles, muscles)) errors.push('invalid_muscles');
  if (!equipmentTypes.includes(e.equipmentType)) errors.push('invalid_equipment_type');
  if (!arr(e.equipmentIds, [...bases.equipment.keys()], 37)) errors.push('unknown_equipment');
  if (!['beginner','intermediate','advanced'].includes(e.difficulty) || !['strength','cardio','mobility'].includes(e.category)) errors.push('invalid_category_or_difficulty');
  if (!arr(e.tracking, ['reps','weightKg','durationSeconds','distanceMeters']) || !e.tracking.length) errors.push('invalid_tracking');
  if (typeof e.active !== 'boolean' || !Array.isArray(e.reviewFlags) || e.reviewFlags.length > 20 || e.reviewFlags.some(f => !text(f, 120))) errors.push('invalid_status');
  return errors;
}
const duplicateKeys = e => ['en','ar'].map(locale => createHash('sha256').update(`${normalize(e.name[locale])}|${e.equipmentType}`).digest('hex'));
function createLibrary({ db }) {
  const ref = (kind, id) => db.collection(collections[kind]).doc(id);
  async function get(kind, id) {
    if (!collections[kind] || !idValid(id)) fail('invalid_id');
    const snap = await ref(kind, id).get();
    const value = snap.exists ? snap.data() : bases[kind].get(id);
    if (!value) fail('not_found', 404);
    if (kind === 'exercises') {
      const equipment = await getMany('equipment', eligibility.allowedEquipment(id));
      return clone(eligibility.decorate(value,equipment));
    }
    return clone(value);
  }
  async function getMany(kind, ids) {
    const unique = [...new Set(ids)];
    if (unique.some(id => !idValid(id)) || unique.length > 150) fail('invalid_references');
    const snaps = unique.length ? await db.getAll(...unique.map(id => ref(kind, id))) : [];
    return new Map(unique.map((id, i) => [id, snaps[i].exists ? snaps[i].data() : bases[kind].get(id)]));
  }
  async function list(kind, query = {}) {
    if (!collections[kind]) fail('not_found', 404);
    const q = typeof query.q === 'string' ? normalize(query.q).slice(0,100) : '';
    const cursor = query.cursor || 'base:0';
    let records, nextCursor;
    if (/^base:\d+$/.test(cursor)) {
      const start = Number(cursor.slice(5)), source = kind === 'exercises' ? [...eligibility.associations.keys()] : [...bases[kind].keys()];
      if (!Number.isSafeInteger(start) || start > source.length) fail('invalid_cursor');
      const ids = source.slice(start, start + 50);
      records = [...(await getMany(kind, ids)).values()];
      nextCursor = start + 50 < source.length ? `base:${start + 50}` : kind === 'exercises' ? null : 'custom:';
    } else if (cursor.startsWith('custom:') && (!cursor.slice(7) || idValid(cursor.slice(7)))) {
      if (kind === 'exercises') return {items:[],nextCursor:null};
      let lookup = db.collection(collections[kind]).where('custom', '==', true).orderBy(FieldPath.documentId()).limit(50);
      if (cursor.slice(7)) lookup = lookup.startAfter(cursor.slice(7));
      const result = await lookup.get();
      records = result.docs.map(doc => doc.data());
      nextCursor = result.docs.length === 50 ? `custom:${result.docs.at(-1).id}` : null;
    } else fail('invalid_cursor');
    if (kind === 'exercises') {
      const equipment = await getMany('equipment', records.flatMap(e=>eligibility.allowedEquipment(e.id)));
      records = records.map(e=>eligibility.decorate(e,equipment)).filter(e=>e.trainerEligible);
    }
    records = records.filter(e => (!q || normalize(JSON.stringify([e.name,e.label,e.id,e.aliases])).includes(q)) && (!query.muscle || (kind === 'exercises' ? e.gymCategory===query.muscle : e.primaryMuscles?.includes(query.muscle))) && (!query.equipment || e.equipmentType === query.equipment));
    // Summaries exclude large day arrays; details are fetched only on demand.
    const items = records.map(e => kind === 'templates' ? {
      id:e.id, name:e.name, revision:e.revision, goal:e.goal ?? e.guidance?.goals ?? null,
      durationWeeks:e.durationWeeks, publicationStatus:e.publicationStatus,
      trainingDays:e.days.filter(d=>d.kind==='training').length,
      restDays:e.days.filter(d=>['rest','restOrActiveRecovery','activeRecovery'].includes(d.kind)).length,
      unspecifiedDays:e.days.filter(d=>d.kind==='unspecified').length,
      exercises:e.days.reduce((n,d)=>n+d.entries.length,0), reviewFlags:e.reviewFlags,
      sourceId:e.sourceId, immutableSource:!!e.immutableSource,
    } : e);
    return { items, nextCursor };
  }
  async function save(kind, id, body, actor) {
    if (!collections[kind] || !idValid(id) || !body || typeof body !== 'object' || Array.isArray(body)) fail('invalid_request');
    const fields = kind === 'exercises' ? exerciseFields : kind === 'templates' ? templateFields : equipmentFields;
    const commands = kind === 'templates' ? ['expectedRevision','publish','duplicateOf'] : ['expectedRevision'];
    if (Object.keys(body).some(k => ![...fields,...commands].includes(k))) fail('unsupported_field');
    if (Object.hasOwn(body,'publish') && typeof body.publish !== 'boolean') fail('invalid_request');
    if (!Number.isInteger(body.expectedRevision) || body.expectedRevision < 0) fail('revision_required');
    const base = bases[kind].get(id);
    if (kind === 'equipment' && !base) fail('unknown_equipment');
    const existing = await ref(kind, id).get();
    const current = existing.exists ? existing.data() : base;
    if (kind === 'exercises' && !current) fail('source_exercise_creation_forbidden',403);
    if (kind === 'templates' && id === 'gym-plan-default') fail('official_template_read_only',403);
    if (kind === 'exercises') {
      for (const key of ['name','aliases','primaryMuscles','secondaryMuscles','equipmentType','category','tracking']) {
        const expected = key === 'name' && eligibility.associations.has(id) ? {...current.name,ar:eligibility.associations.get(id).sourceLabel} : current[key];
        if (Object.hasOwn(body,key) && JSON.stringify(body[key]) !== JSON.stringify(expected) && JSON.stringify(body[key]) !== JSON.stringify(current[key])) fail('source_identity_read_only',403);
      }
    }
    if ((current?.revision || 0) !== body.expectedRevision) fail('revision_conflict', 409);
    const duplicate = body.duplicateOf ? await get(kind, body.duplicateOf) : null;
    if (duplicate && (current || kind !== 'templates')) fail('invalid_duplicate');
    const record = { ...(clone(current || duplicate || {})), id, schemaVersion:1, revision:body.expectedRevision+1,
      custom:!base, updatedBy:actor, updatedAt:new Date().toISOString() };
    let dependencies = [];
    for (const key of fields) if (Object.hasOwn(body,key)) record[key] = clone(body[key]);
    if (kind === 'exercises') {
      record.legacy = current?.legacy === true;
      const errors = validateExercise(record);
      if (errors.length) fail('validation_failed', 422, errors);
      record.illustration = clone(catalog.exercises[0].illustration);
      const keys = duplicateKeys(record);
      if ([...bases.exercises.values()].some(e=>e.id !== id && duplicateKeys(e).some(k=>keys.includes(k)))) fail('duplicate_exercise', 409);
      const equip = await getMany('equipment', record.equipmentIds);
      if (record.equipmentIds.some(n=>!eligibility.allowedEquipment(id).includes(n))) fail('source_equipment_mismatch',422);
      dependencies = [...equip].map(([key,value])=>({kind:'equipment',id:key,revision:value?.revision}));
      if ([...equip.values()].some(e=>e?.status !== 'verified' || !e.exerciseIds?.includes(id))) fail('equipment_review_required',422);
    } else if (kind === 'equipment') {
      if (!['observed','verified'].includes(record.status) || !localized(record.label) || !text(record.reviewNote,1000) || !Array.isArray(record.exerciseIds) || record.exerciseIds.length>20) fail('equipment_review_required',422);
      const exercises = await getMany('exercises', record.exerciseIds);
      if (record.exerciseIds.some(ex=>!eligibility.allowedEquipment(ex).includes(id))) fail('source_equipment_mismatch',422);
      dependencies = [...exercises].map(([key,value])=>({kind:'exercises',id:key,revision:value?.revision}));
      if ([...exercises.values()].some(e=>!e) || (record.status==='verified' && !record.exerciseIds.length)) fail('invalid_references',422);
      record.reviewFlags = record.status === 'verified' ? [] : ['machine-association-unverified'];
    } else {
      if (!localized(record.name) || !text(record.name.en,160) || !text(record.name.ar,160) || !Array.isArray(record.days) || record.days.length!==7 || record.days.some(d=>!d || !Array.isArray(d.entries) || d.entries.length>30)) fail('invalid_template',422);
      const entries = record.days.flatMap(d=>d.entries);
      if (entries.some(e=>e?.exerciseOptions?.some(ex=>!eligibility.associations.has(ex)))) fail('exercise_not_trainer_eligible',422);
      if (!['fullBody','pushPullLegs','upperLower','bro','custom'].includes(record.split)) fail('invalid_split',422);
      if (entries.length>150 || entries.some(e=>!e || !Array.isArray(e.exerciseOptions) || e.exerciseOptions.length>8 || !Array.isArray(e.equipmentIds) || !Array.isArray(e.reviewFlags))) fail('invalid_template',422);
      // Source evidence is immutable even when a trainer edits an executable revision.
      const source = bases.templates.get(record.sourceId === 'english-gym-plan' ? 'gym-plan-default' : record.sourceId);
      if (source) {
        const originals = new Map(source.days.flatMap(d=>d.entries).map(e=>[e.occurrenceId,e]));
        for (const e of entries) if (originals.has(e.occurrenceId)) {
          for (const key of ['sourceLabel','sourceNote','sourceReps','equipmentAnnotation','equipmentReadingStatus']) e[key]=clone(originals.get(e.occurrenceId)[key] ?? null);
        }
      }
      record.sourceId = current?.sourceId || duplicate?.sourceId || 'trainer-created';
      if (record.sourceId === 'trainer-created') {
        for (const entry of entries) if (entry.exerciseOptions.length) {
          entry.sourceLabel = entry.exerciseOptions.map(ex=>eligibility.associations.get(ex).sourceLabel).join(' / ');
        }
      }
      record.guidance ??= {};
      if (!record.guidance || typeof record.guidance !== 'object' || Array.isArray(record.guidance) ||
          record.days.some(d=>typeof d.label !== 'string') || entries.some(e=>!text(e.sourceLabel,200))) fail('invalid_template',422);
      record.status = body.publish === true ? 'approvedReference' : 'reviewDraft';
      record.publicationStatus = body.publish === true ? 'published' : 'draft';
      record.immutableSource = !!base;
      const [exercises, equipment] = await Promise.all([
        getMany('exercises',entries.flatMap(e=>e.exerciseOptions)),
        getMany('equipment',entries.flatMap(e=>e.equipmentIds || [])),
      ]);
      if ([...exercises.values()].some(e=>!e || !e.active)) fail('exercise_not_trainer_eligible',422);
      for (const entry of entries) {
        if (!entry.exerciseOptions.length) continue; // Unresolved source rows remain drafts.
        const valid = entry.equipmentIds.every(n=>entry.exerciseOptions.some(ex=>eligibility.allowedEquipment(ex).includes(n)) && equipment.get(n)?.status==='verified' && equipment.get(n)?.exerciseIds?.some(ex=>entry.exerciseOptions.includes(ex)));
        if (!valid) fail('equipment_review_required',422);
      }
      dependencies = [...exercises].map(([key,value])=>({kind:'exercises',id:key,revision:value?.revision}))
        .concat([...equipment].map(([key,value])=>({kind:'equipment',id:key,revision:value?.revision})));
      const errors = validateTemplate(record, {exercises:new Map([...exercises].filter(([,e])=>e)), equipment:new Map([...equipment].filter(([,e])=>e)),sources:new Set([record.sourceId])}, {forPublication:body.publish===true});
      if (body.publish===true) {
        if (entries.some(e=>e.restSeconds===null)) errors.push('rest_review_required');
        if ([...exercises.values()].some(e=>!e || !e.active || e.reviewFlags?.length)) errors.push('exercise_review_required');
        if (entries.some(e=>e.equipmentIds.some(n=>!equipment.get(n)?.exerciseIds?.some(id=>e.exerciseOptions.includes(id))))) errors.push('equipment_association_required');
      }
      if (errors.length) fail('validation_failed',422,errors.slice(0,30));
      record.referenceRevisions = dependencies;
    }
    const result = await db.runTransaction(async tx => {
      const snapshot = await tx.get(ref(kind,id));
      const before = snapshot.exists ? snapshot.data() : base;
      if ((before?.revision || 0)!==body.expectedRevision) fail('revision_conflict',409);
      // Reference checks participate in the transaction: concurrent deactivation
      // or equipment review cannot race a publication based on older metadata.
      for (const dependency of dependencies) {
        const snap = await tx.get(ref(dependency.kind,dependency.id));
        const value = snap.exists ? snap.data() : bases[dependency.kind].get(dependency.id);
        if (value?.revision !== dependency.revision) fail('reference_changed',409);
      }
      let keys = [], oldKeys = [];
      if (kind==='exercises') {
        keys=duplicateKeys(record); oldKeys=before ? duplicateKeys(before):[];
        const reservations = await Promise.all(keys.map(k=>tx.get(db.collection('trainingExerciseKeys').doc(k))));
        if (reservations.some(r=>r.exists && r.data().id!==id)) fail('duplicate_exercise',409);
      }
      tx.set(ref(kind,id),record);
      tx.create(ref(kind,id).collection('revisions').doc(String(record.revision)),record);
      for (const key of oldKeys.filter(k=>!keys.includes(k))) tx.delete(db.collection('trainingExerciseKeys').doc(key));
      for (const key of keys) tx.set(db.collection('trainingExerciseKeys').doc(key),{id});
      return record;
    });
    return result;
  }
  async function revisions(kind,id) {
    await get(kind,id);
    const result=await ref(kind,id).collection('revisions').orderBy('revision','desc').limit(20).get();
    return {items:result.docs.map(d=>({revision:d.data().revision,updatedAt:d.data().updatedAt,publicationStatus:d.data().publicationStatus || null}))};
  }
  async function revision(kind,id,number) {
    await get(kind,id);
    if (!/^\d{1,7}$/.test(number)) fail('invalid_revision');
    const snap=await ref(kind,id).collection('revisions').doc(number).get();
    if(snap.exists)return snap.data();
    const source=bases[kind].get(id);
    if(source?.revision===Number(number))return clone(source);
    fail('not_found',404);
  }
  return {list,get,save,revisions,revision};
}
module.exports={createLibrary,validateExercise,duplicateKeys,bases,muscles,equipmentTypes,idValid,fail,randomUUID};
