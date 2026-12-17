'use strict';
const {createHash}=require('node:crypto');
const {bases}=require('./library');
const {gymDate}=require('../member-home');
const {status}=require('./assignments');
const hash=s=>createHash('sha256').update(s).digest('hex');
const validId=x=>typeof x==='string'&&/^[a-zA-Z0-9_-]{1,128}$/.test(x);
const fail=(code,status=400)=>{throw Object.assign(new Error(code),{code,status});};
const iso=x=>x?.toDate?.().toISOString() || (x instanceof Date?x.toISOString():x);
function sessionDay(program,number,choices={}){
 const day=program.snapshot.days.find(d=>d.day===number);
 if(!day||day.kind!=='training')fail('rest_day');
 const entries=day.entries.map((r,i)=>{
  const options=r.exerciseOptions || [r.exerciseId];
  const exerciseId=r.exerciseId || r.selectedExerciseId || choices[r.occurrenceId];
  if(!options.includes(exerciseId))fail('exercise_choice_required');
  const exercise=bases.exercises.get(exerciseId);
  if(!exercise)fail('unknown_exercise');
  const targets=r.repetitions?.map(n=>({min:n,max:n})) || Array.from({length:r.sets},(_,j)=>({min:r.reps.kind==='perSet'?r.reps.sequence[j]:r.reps.min,max:r.reps.kind==='perSet'?r.reps.sequence[j]:r.reps.max}));
  return {occurrenceId:r.occurrenceId || `${number}-${i+1}`,exerciseId,name:r.name || exercise.name,muscleGroup:r.muscleGroup || exercise.primaryMuscles[0],equipmentId:r.equipmentId || null,sets:r.sets,targets,restSeconds:typeof r.restSeconds==='number'?r.restSeconds:r.restSeconds?.min ?? null,bodyweight:exercise.equipmentType==='bodyweight'};
 });
 const groups=(day.muscleGroups||[]).filter(g=>['forearms','abs'].includes(g)&&!entries.some(e=>e.muscleGroup===g));
 return {entries,groups};
}
function emptyActual(prescription){return {exercises:prescription.entries.map(e=>({occurrenceId:e.occurrenceId,sets:Array.from({length:e.sets},(_,i)=>({setNumber:i+1,actualReps:null,actualWeightKg:null,completed:false}))})),groups:Object.fromEntries(prescription.groups.map(g=>[g,false]))};}
function validateActual(prescription,input){
 if(!input||!Array.isArray(input.exercises)||input.exercises.length!==prescription.entries.length||!input.groups||typeof input.groups!=='object'||Array.isArray(input.groups))fail('invalid_actual');
 if(Object.keys(input.groups).length!==prescription.groups.length||prescription.groups.some(g=>typeof input.groups[g]!=='boolean'))fail('invalid_groups');
 return {groups:Object.fromEntries(prescription.groups.map(g=>[g,input.groups[g]])),exercises:prescription.entries.map((e,index)=>{
  const row=input.exercises[index];if(row?.occurrenceId!==e.occurrenceId||!Array.isArray(row.sets)||row.sets.length!==e.sets)fail('prescription_changed');
  return {occurrenceId:e.occurrenceId,sets:row.sets.map((s,i)=>{
   if(s?.setNumber!==i+1||typeof s.completed!=='boolean'||(s.actualReps!==null&&(!Number.isInteger(s.actualReps)||s.actualReps<0||s.actualReps>1000))||(s.actualWeightKg!==null&&(!Number.isFinite(s.actualWeightKg)||s.actualWeightKg<0||s.actualWeightKg>1000))||(s.completed&&(s.actualReps===null||s.actualReps<1)))fail('invalid_set');
   return {setNumber:i+1,actualReps:s.actualReps,actualWeightKg:s.actualWeightKg,completed:s.completed};
  })};
 })};
}
function summarize(prescription,actual){
 let completedSets=0,completedExercises=0,repetitions=0,volume=0,totalSets=0;
 const performance={};
 prescription.entries.forEach((e,i)=>{
  totalSets+=e.sets;const done=actual.exercises[i].sets.filter(s=>s.completed);
  if(done.length===e.sets)completedExercises++;
  completedSets+=done.length;
  for(const s of done){repetitions+=s.actualReps;volume+=(s.actualWeightKg||0)*s.actualReps;}
  if(done.length){
   const key=hash(e.exerciseId+'|'+(e.equipmentId||'unspecified'));
   const old=performance[key]||{key,exerciseId:e.exerciseId,name:e.name,equipmentId:e.equipmentId,maxKg:null,bestReps:0,repetitions:0,volume:0};
   for(const s of done){if(s.actualWeightKg!==null&&(old.maxKg===null||s.actualWeightKg>old.maxKg||(s.actualWeightKg===old.maxKg&&s.actualReps>old.bestReps))){old.maxKg=s.actualWeightKg;old.bestReps=s.actualReps;}old.repetitions+=s.actualReps;old.volume+=(s.actualWeightKg||0)*s.actualReps;}
   performance[key]=old;
  }
 });
 const completedGroups=Object.values(actual.groups).filter(Boolean).length,totalGroups=prescription.groups.length;
 const units=totalSets+totalGroups,done=completedSets+completedGroups;
 return {completedSets,totalSets,completedExercises,totalExercises:prescription.entries.length,completedGroups,totalGroups,repetitions,volume:Math.round(volume*100)/100,percentage:units?Math.round(done/units*100):0,partial:done<units,performance};
}
function createSessions({db}){
 const owner=uid=>db.collection('users').doc(uid);
 const sessions=uid=>owner(uid).collection('trainingSessions');
 const serialize=s=>s?{...s,startedAt:iso(s.startedAt),endedAt:iso(s.endedAt),updatedAt:iso(s.updatedAt),...(s.completedAt?{completedAt:iso(s.completedAt)}:{})}:null;
 async function current(uid){const state=(await owner(uid).collection('trainingState').doc('current').get()).data();const today=(await owner(uid).collection('trainingActivity').doc(gymDate.format(new Date())).get()).data();return {todayFinished:today?.finished||0,session:state?.activeId?serialize((await sessions(uid).doc(state.activeId).get()).data()):null};}
 async function start(uid,input,now=new Date()){
  if(!validId(input?.requestId)||!validId(input.programId)||!Number.isInteger(input.day)||input.day<1||input.day>7||!Number.isInteger(input.programRevision))fail('invalid_session');
  const ref=sessions(uid).doc(input.requestId), state=owner(uid).collection('trainingState').doc('current');
  return db.runTransaction(async tx=>{
   const [p,previous,active,programSnap]=await Promise.all([tx.get(owner(uid)),tx.get(ref),tx.get(state),tx.get(db.collection('assignedPrograms').doc(input.programId))]);
   if(p.data()?.role!=='member'||p.data()?.isActive!==true)fail('member_required',403);
   if(previous.exists){const s=previous.data();if(s.programId!==input.programId||s.day!==input.day||s.programRevision!==input.programRevision)fail('request_conflict',409);return {session:serialize(s)};}
   if(active.data()?.activeId)fail('active_session_exists',409);
   const program=programSnap.data();
   if(!program||program.ownerUid!==uid||p.data().activeProgramId!==input.programId||program.revision!==input.programRevision||status(program,now)!=='active')fail('program_unavailable',409);
   const prescription=sessionDay(program,input.day,input.choices || {});
   const value={id:input.requestId,ownerUid:uid,programId:input.programId,programRevision:program.revision,programTitle:program.title,day:input.day,date:gymDate.format(now),startedAt:now,endedAt:null,updatedAt:now,status:'active',version:0,prescription,actual:emptyActual(prescription),lastOperation:null};
   tx.create(ref,value);tx.set(state,{activeId:ref.id});return {session:serialize(value)};
  });
 }
 async function save(uid,id,input,now=new Date()){
  if(!validId(id)||!validId(input?.operationId)||!Number.isInteger(input.version)||input.version<0||!['active','finished','cancelled'].includes(input.status))fail('invalid_session');
  const ref=sessions(uid).doc(id), state=owner(uid).collection('trainingState').doc('current');
  return db.runTransaction(async tx=>{
   const [snapshot,profile]=await Promise.all([tx.get(ref),tx.get(owner(uid))]);
   if(profile.data()?.role!=='member'||profile.data()?.isActive!==true)fail('member_required',403);
   const s=snapshot.data();if(!s||s.ownerUid!==uid)fail('session_not_found',404);
   const digest=hash(JSON.stringify(input));
   if(s.lastOperation===input.operationId){if(s.lastDigest!==digest)fail('operation_conflict',409);return {session:serialize(s)};}
   if(s.status!=='active'||s.version!==input.version)fail('session_changed',409);
   const actual=validateActual(s.prescription,input.actual),summary=summarize(s.prescription,actual);
   let endedAt=null;if(input.status!=='active'){
    endedAt=new Date(input.endedAt);if(typeof input.endedAt!=='string'||!Number.isFinite(+endedAt)||+endedAt<+new Date(iso(s.startedAt))||+endedAt>+now+300000)fail('invalid_end_time');
   }
   let records=[],stats,dayStats,metricDays=[];
   const date=s.date,metrics=Object.values(summary.performance);
   const statsRef=owner(uid).collection('trainingStats').doc('overview'), dayRef=owner(uid).collection('trainingActivity').doc(date);
   if(input.status==='finished'){
    [records,stats,dayStats,metricDays]=await Promise.all([
     Promise.all(metrics.map(m=>tx.get(owner(uid).collection('trainingRecords').doc(m.key)))),tx.get(statsRef),tx.get(dayRef),
     Promise.all(metrics.map(m=>tx.get(owner(uid).collection('trainingRecords').doc(m.key).collection('days').doc(date))))]);
   }
   const prs=[];
   if(input.status==='finished'){
    metrics.forEach((m,i)=>{
     const previous=records[i].data(),better=m.maxKg!==null&&(previous?.maxKg==null||m.maxKg>previous.maxKg||(m.maxKg===previous.maxKg&&m.bestReps>previous.bestReps));
     if(better)prs.push({...m,date,previous:previous?.maxKg==null?null:{maxKg:previous.maxKg,bestReps:previous.bestReps,date:previous.date}});
     const best=better?{...m,date,previous:previous?.maxKg==null?null:{maxKg:previous.maxKg,bestReps:previous.bestReps,date:previous.date}}:previous || {...m,date};
     tx.set(owner(uid).collection('trainingRecords').doc(m.key),{...best,lastDate:date});
     const old=metricDays[i].data();tx.set(owner(uid).collection('trainingRecords').doc(m.key).collection('days').doc(date),{date,maxKg:old?.maxKg==null&&m.maxKg==null?null:Math.max(old?.maxKg||0,m.maxKg||0),bestReps:Math.max(old?.bestReps||0,m.bestReps),repetitions:(old?.repetitions||0)+m.repetitions,volume:(old?.volume||0)+m.volume});
    });
    tx.set(statsRef,{finished:(stats.data()?.finished||0)+1,personalRecords:(stats.data()?.personalRecords||0)+prs.length});
    const oldPrograms=dayStats.data()?.programs || {},oldProgram=oldPrograms[s.programId] || {finished:0,full:0,partial:0};
    tx.set(dayRef,{programs:{...oldPrograms,[s.programId]:{finished:oldProgram.finished+1,full:oldProgram.full+(summary.partial?0:1),partial:oldProgram.partial+(summary.partial?1:0)}},date,finished:(dayStats.data()?.finished||0)+1,full:(dayStats.data()?.full||0)+(summary.partial?0:1),partial:(dayStats.data()?.partial||0)+(summary.partial?1:0)});
   }
   const value={...s,actual,summary,personalRecords:prs,status:input.status,version:s.version+1,lastOperation:input.operationId,lastDigest:digest,updatedAt:now,endedAt,durationSeconds:endedAt?Math.floor((+endedAt-+new Date(iso(s.startedAt)))/1000):null};
   tx.set(ref,value);
   if(input.status!=='active')tx.set(state,{activeId:null});
   if(input.status==='finished')tx.create(owner(uid).collection('workoutSessions').doc(id),{...value,title:s.programTitle.en,titleAr:s.programTitle.ar,completedAt:endedAt,trackingVersion:2});
   return {session:serialize(value)};
  });
 }
 async function history(uid,{cursor,start,end}={}){
  let q=owner(uid).collection('workoutSessions').orderBy('completedAt','desc');
  for(const v of [start,end])if(v!==undefined&&(!/^\d{4}-\d{2}-\d{2}$/.test(v)||(!Number.isFinite(+new Date(v))||new Date(v).toISOString().slice(0,10)!==v)))fail('invalid_range');
  if(start)q=q.where('completedAt','>=',new Date(start+'T00:00:00+03:00'));
  if(end)q=q.where('completedAt','<',new Date(+new Date(end+'T00:00:00+03:00')+86400000));
  if(cursor){if(!validId(cursor))fail('invalid_cursor');const c=await owner(uid).collection('workoutSessions').doc(cursor).get();if(!c.exists)fail('invalid_cursor');q=q.startAfter(c);}
  const page=await q.limit(21).get();return {items:page.docs.slice(0,20).map(d=>({...serialize(d.data()),id:d.id})),cursor:page.docs.length>20?page.docs[19].id:null};
 }
 return {current,start,save,history};
}
module.exports={createSessions,sessionDay,emptyActual,validateActual,summarize,iso,hash,fail};
