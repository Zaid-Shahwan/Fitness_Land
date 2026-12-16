'use strict';
const {createHash}=require('node:crypto');
const {bases}=require('./library');
const eligibility=require('./eligibility');
const {fail,validId}=require('./coaching');
const official=require('../../data/training/default-template.v1.json');
const dayMs=86400000;
const dateKey=d=>new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Amman',year:'numeric',month:'2-digit',day:'2-digit'}).format(d);
const endDate=(start,weeks)=>new Date(new Date(start+'T00:00:00+03:00').getTime()+weeks*7*dayMs);
function status(program,now=new Date()) {
 if(program.superseded)return 'replaced';
 if(new Date(program.endAt?.toDate?.() || program.endAt)<=now)return 'completed';
 return program.startDate>dateKey(now)?'scheduled':'active';
}
function defaultProgram(uid,now=new Date()){
 const startDate=dateKey(now);
 return {id:`default-${uid}`,ownerUid:uid,trainerUid:null,trainerName:'Fitness Land',memberName:'',title:official.name,
  kind:'official',templateId:'gym-plan-default',revision:1,durationWeeks:8,startDate,endAt:endDate(startDate,8),assignedAt:now,superseded:false,
  snapshot:structuredClone(official),notes:''};
}
// Caller must perform all transaction reads first. Used by activation and guarded migration only.
function writeDefault(tx,db,uid,now){
 const value=defaultProgram(uid,now);
 tx.create(db.collection('assignedPrograms').doc(value.id),value);
 return {activeProgramId:value.id,activeProgramEnd:value.endAt,programInitialized:true};
}
function invalidPrescription(code,day,detail={}){
 throw Object.assign(new Error(code),{code,status:422,details:{day:day.day,...detail}});
}
function validateInput(input,now=new Date()){
 if(!input || !validId(input.memberUid) || !validId(input.requestId) ||
   (input.expectedProgramId!==null && !validId(input.expectedProgramId)) ||
   !Number.isInteger(input.durationWeeks) || input.durationWeeks<1 || input.durationWeeks>12 ||
   !['strength','hypertrophy','generalFitness','endurance'].includes(input.goal) ||
   typeof input.startDate!=='string' || !/^\d{4}-\d{2}-\d{2}$/.test(input.startDate) ||
   typeof input.notes!=='string' || input.notes.length>2000)fail('invalid_program',422);
 const start=new Date(input.startDate+'T00:00:00+03:00');
 if(!Number.isFinite(+start)||dateKey(start)!==input.startDate || input.startDate<dateKey(now)||+start>+now+90*dayMs)fail('invalid_start_date',422);
 if(!Array.isArray(input.days)||input.days.length!==7||input.days.some(d=>!d||typeof d!=='object')||new Set(input.days.map(d=>d.day)).size!==7)fail('invalid_days',422);
 const normalizedDays=[];
 let total=0,training=0;
 for(const day of input.days){
  if(!Number.isInteger(day.day)||day.day<1||day.day>7||!['training','rest'].includes(day.kind)||
    !Array.isArray(day.muscleGroups)||new Set(day.muscleGroups).size!==day.muscleGroups.length||day.muscleGroups.some(g=>!eligibility.categories.includes(g))||
    !Array.isArray(day.entries)||day.entries.length>30)fail('invalid_days',422);
  if(!day.entries.length && !day.muscleGroups.length){
   normalizedDays.push({...day,kind:'rest'});
   continue;
  }
  if(day.kind==='rest')invalidPrescription(day.entries.length?'rest_day_has_exercises':'rest_day_has_groups',day);
  normalizedDays.push(day);
  training++;
  const usedGroups=new Set();
  const supersets=new Map();
  for(const row of day.entries){
   if(!row||typeof row!=='object')invalidPrescription('invalid_exercise',day);
   total++;
   const source=eligibility.associations.get(row.exerciseId);
   const detail={exerciseId:row.exerciseId,muscleGroup:source?.category};
   if(!source || !day.muscleGroups.includes(source.category))invalidPrescription('exercise_not_trainer_eligible',day,detail);
   usedGroups.add(source.category);
   if(!Number.isInteger(row.sets)||row.sets<1||row.sets>20||!Array.isArray(row.repetitions)||row.repetitions.length!==row.sets||row.repetitions.some(n=>!Number.isInteger(n)||n<1||n>50))invalidPrescription('invalid_sets',day,detail);
   if(row.equipmentId!==null && !eligibility.allowedEquipment(row.exerciseId).includes(row.equipmentId))invalidPrescription('invalid_equipment',day,detail);
   if(row.restSeconds!==null && (!Number.isInteger(row.restSeconds)||row.restSeconds<0||row.restSeconds>300||row.restSeconds%15))invalidPrescription('invalid_rest',day,detail);
   if(row.superset!==null){if(!Number.isInteger(row.superset)||row.superset<1||row.superset>15)invalidPrescription('invalid_superset',day,detail);supersets.set(row.superset,(supersets.get(row.superset)||0)+1);}
  }
  for(const muscleGroup of day.muscleGroups){
   if(!['forearms','abs'].includes(muscleGroup)&&!usedGroups.has(muscleGroup))invalidPrescription('muscle_group_without_exercises',day,{muscleGroup});
  }
  for(const [superset,count] of supersets){
   if(count<2){
    const row=day.entries.find(entry=>entry.superset===superset);
    invalidPrescription('incomplete_superset',day,{exerciseId:row.exerciseId,muscleGroup:eligibility.associations.get(row.exerciseId).category});
   }
  }
 }
 if(!training)fail('no_training_days',422);
 if(total>150)fail('invalid_days',422);
 return normalizedDays;
}
function createAssignments({db}){
 async function assign(input,actor,now=new Date()){
  // Request identity is scoped to actor; changing a payload requires a fresh key.
  if(!validId(input?.requestId)||!validId(input?.memberUid)||!validId(actor))fail('invalid_request');
  const id=createHash('sha256').update(actor+':'+input.requestId).digest('hex');
  const digest=createHash('sha256').update(JSON.stringify(input)).digest('hex');
  const ref=db.collection('assignedPrograms').doc(id),owner=db.collection('users').doc(input.memberUid);
  return db.runTransaction(async tx=>{
   const [previous,profile,trainer]=await Promise.all([tx.get(ref),tx.get(owner),tx.get(db.collection('users').doc(actor))]);
   const coach=trainer.data(),p=profile.data();
   if(coach?.role!=='trainer'||coach.isActive!==true||coach.managementPending)fail('trainer_access_required',403);
   if(previous.exists){if(previous.data().requestDigest!==digest)fail('idempotency_conflict',409);return {id,replayed:true};}
   const normalizedDays=validateInput(input,now);
   if(p?.role!=='member'||p.isActive!==true||!p.memberId)fail('member_unavailable',403);
   const member=await tx.get(db.collection('members').doc(p.memberId));
   if(member.data()?.uid!==input.memberUid||!['active','expired'].includes(member.data()?.status))fail('member_unavailable',403);
   if((p.activeProgramId||null)!==input.expectedProgramId)fail('program_changed',409);
   const old=p.activeProgramId?await tx.get(db.collection('assignedPrograms').doc(p.activeProgramId)):null;
   const exerciseIds=[...new Set(input.days.flatMap(d=>d.entries.map(r=>r.exerciseId)))];
   const equipmentIds=[...new Set(input.days.flatMap(d=>d.entries.map(r=>r.equipmentId)).filter(Boolean))];
   const exerciseSnaps=await Promise.all(exerciseIds.map(id=>tx.get(db.collection('trainingExercises').doc(id))));
   const equipmentSnaps=await Promise.all(equipmentIds.map(id=>tx.get(db.collection('trainingEquipment').doc(id))));
   const equipment=new Map(equipmentIds.map((id,i)=>[id,equipmentSnaps[i].exists?equipmentSnaps[i].data():bases.equipment.get(id)]));
   const exercises=new Map(exerciseIds.map((id,i)=>[id,eligibility.decorate(exerciseSnaps[i].exists?exerciseSnaps[i].data():bases.exercises.get(id),equipment)]));
   const days=normalizedDays.map(day=>({day:day.day,kind:day.kind,muscleGroups:day.muscleGroups,entries:day.entries.map((row,index)=>{
    const ex=exercises.get(row.exerciseId);
    const detail={exerciseId:row.exerciseId,muscleGroup:eligibility.associations.get(row.exerciseId).category};
    if(!ex?.trainerEligible)invalidPrescription('exercise_not_trainer_eligible',day,detail);
    if(row.equipmentId && !ex.equipmentOptions.includes(row.equipmentId))invalidPrescription('equipment_not_verified',day,detail);
    return {occurrenceId:`${day.day}-${index+1}`,exerciseId:ex.id,name:ex.name,muscleGroup:ex.gymCategory,equipmentId:row.equipmentId,sets:row.sets,repetitions:row.repetitions,restSeconds:row.restSeconds,superset:row.superset};
   })}));
   const program={id,ownerUid:input.memberUid,trainerUid:actor,trainerName:coach.fullName||coach.displayName||'',memberName:member.data().fullName||'',kind:'personalized',revision:1,
    title:{en:`${input.durationWeeks}-week training program`,ar:`برنامج تدريبي لمدة ${input.durationWeeks} أسابيع`},durationWeeks:input.durationWeeks,goal:input.goal,startDate:input.startDate,endAt:endDate(input.startDate,input.durationWeeks),assignedAt:now,superseded:false,
    snapshot:{schemaVersion:1,days},notes:input.notes.trim(),requestDigest:digest};
   if(old?.exists){if(old.data().ownerUid!==input.memberUid)fail('program_owner_mismatch',409);tx.update(old.ref || db.collection('assignedPrograms').doc(old.id),{superseded:true,replacedBy:id,replacedAt:now});}
   tx.create(ref,program);
   tx.update(owner,{activeProgramId:id,activeProgramEnd:program.endAt,programInitialized:true});
   tx.create(owner.collection('notifications').doc('workout-'+id),{kind:'workout_assigned',programId:id,createdAt:now,readAt:null,pushState:'pending'});
   return {id,replayed:false};
  });
 }
 async function read(uid,id){
  const profile=(await db.collection('users').doc(uid).get()).data();
  const target=id||profile?.activeProgramId;
  if(!target)return {program:null};
  if(!validId(target))fail('invalid_program');
  const value=(await db.collection('assignedPrograms').doc(target).get()).data();
  if(!value||value.ownerUid!==uid)fail('program_not_found',404);
  const {requestDigest,...safe}=value;
  return {program:{...safe,assignedAt:value.assignedAt?.toDate?.().toISOString()||value.assignedAt,endAt:value.endAt?.toDate?.().toISOString()||value.endAt,status:status(value)}};
 }
 return {assign,read};
}
module.exports={createAssignments,validateInput,status,defaultProgram,writeDefault};
