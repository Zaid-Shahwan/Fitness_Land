const test=require('node:test'),assert=require('node:assert/strict');
const memory=require('./helpers/training-memory');
const {createAssignments,validateInput,status,writeDefault}=require('../services/training/assignments');
const now=new Date('2026-12-01T10:00:00Z');
function fixture(){const f=memory();f.records.set('users/coach',{role:'trainer',isActive:true,fullName:'Coach'});f.records.set('users/member',{role:'member',isActive:true,memberId:'FL001'});f.records.set('members/FL001',{uid:'member',status:'active',fullName:'Member'});f.service=createAssignments(f);return f;}
function input(){return {requestId:'request-one',memberUid:'member',expectedProgramId:null,durationWeeks:8,goal:'strength',startDate:'2026-12-01',notes:'',days:Array.from({length:7},(_,i)=>({day:i+1,kind:i===0?'training':'rest',muscleGroups:i===0?['back']:[],entries:i===0?[{exerciseId:'deadlift',equipmentId:null,sets:4,repetitions:[12,10,8,6],restSeconds:60,superset:null}]:[]}))};}
test('assignment retry is idempotent, durable notice created once and replacement preserves snapshots',async()=>{
 const f=fixture(),body=input();const [first,second]=await Promise.all([f.service.assign(body,'coach',now),f.service.assign(body,'coach',now)]);
 assert.equal(first.id,second.id);assert.equal([...f.records.keys()].filter(k=>k.includes('/notifications/')).length,1);
 assert.deepEqual(f.records.get('assignedPrograms/'+first.id).snapshot.days[0].entries[0].repetitions,[12,10,8,6]);
 await assert.rejects(f.service.assign({...body,notes:'changed'},'coach',now),{code:'idempotency_conflict'});
 await assert.rejects(f.service.assign({...body,requestId:'two'},'coach',now),{code:'program_changed'});
 const next=await f.service.assign({...body,requestId:'two',expectedProgramId:first.id},'coach',now);
 assert.equal(f.records.get('assignedPrograms/'+first.id).replacedBy,next.id);
 assert.equal(f.records.get('assignedPrograms/'+first.id).snapshot.days[0].entries.length,1);
 assert.equal((await f.service.read('member',first.id)).program.status,'replaced');
 await assert.rejects(f.service.read('another',next.id),{code:'program_not_found'});
});
test('assignment checks current role, member status, catalog eligibility, equipment and repetition counts',async()=>{
 for(const mutate of [b=>b.days[0].entries[0].exerciseId='push-up',b=>b.days[0].entries[0].repetitions.pop(),b=>b.days[0].kind='rest',b=>b.days[0].entries[0].equipmentId='999',b=>b.days[0].entries[0].superset=1,b=>b.days[0].muscleGroups=['chest'],b=>b.startDate='2026-02-31']){
  const f=fixture(),b=input();mutate(b);await assert.rejects(f.service.assign(b,'coach',now));assert.equal([...f.records.keys()].filter(k=>k.startsWith('assignedPrograms/')).length,0);
 }
 const f=fixture();f.records.get('users/coach').isActive=false;await assert.rejects(f.service.assign(input(),'coach',now),{code:'trainer_access_required'});
 f.records.get('users/coach').isActive=true;const b=input();b.days[0].entries[0].equipmentId='46';await assert.rejects(f.service.assign(b,'coach',now),{code:'equipment_not_verified'});
 f.records.set('trainingEquipment/46',{status:'verified',exerciseIds:['deadlift']});assert.ok((await f.service.assign(b,'coach',now)).id);
});
test('multi-muscle and superset prescriptions retain day order and reject empty training weeks',()=>{
 const b=input();b.days[0].muscleGroups.push('chest');b.days[0].entries.push({...b.days[0].entries[0],exerciseId:'flat-dumbbell-press',superset:1});b.days[0].entries[0].superset=1;
 // Select an actual supported chest ID, never expand the eligibility list.
 b.days[0].entries[1].exerciseId=[...require('../services/training/eligibility').associations].find(([,a])=>a.category==='chest')[0];
 assert.doesNotThrow(()=>validateInput(b,now));
 for(const d of b.days){d.kind='rest';d.entries=[];d.muscleGroups=[];}assert.throws(()=>validateInput(b,now),{code:'no_training_days'});
});
test('four configured days and three empty days persist as a mixed week and replay once',async()=>{
 const f=fixture(),body=input(),template=body.days[0];
 body.days=body.days.map(day=>[1,2,3,5].includes(day.day)
  ? {...structuredClone(template),day:day.day}
  : {...day,kind:day.day===6?'rest':'training'});
 const before=structuredClone(body);
 const first=await f.service.assign(body,'coach',now);
 assert.deepEqual(f.records.get('assignedPrograms/'+first.id).snapshot.days.map(d=>d.kind),
  ['training','training','training','rest','training','rest','rest']);
 assert.deepEqual(body,before);
 assert.equal((await f.service.assign(body,'coach',now)).replayed,true);
 assert.equal([...f.records.keys()].filter(key=>key.includes('/notifications/')).length,1);
});
test('empty drafts, incomplete selected groups and incomplete prescriptions are rejected before writes',async()=>{
 const cases=[
  [body=>{body.days=body.days.map(d=>({...d,kind:'training',muscleGroups:[],entries:[]}));},{code:'no_training_days'}],
  [body=>body.days[0].muscleGroups.push('chest'),{code:'muscle_group_without_exercises',details:{day:1,muscleGroup:'chest'}}],
  [body=>{body.days[4].kind='training';body.days[4].muscleGroups=['back'];},{code:'muscle_group_without_exercises',details:{day:5,muscleGroup:'back'}}],
  [body=>body.days[0].entries[0].repetitions.pop(),{code:'invalid_sets',details:{day:1,muscleGroup:'back',exerciseId:'deadlift'}}],
  [body=>{body.days[0].kind='rest';},{code:'rest_day_has_exercises',details:{day:1}}]
 ];
 for(const [change,error] of cases){
  const f=fixture(),body=input();change(body);
  await assert.rejects(f.service.assign(body,'coach',now),error);
  assert.equal([...f.records.keys()].some(key=>key.startsWith('assignedPrograms/')||key.includes('/notifications/')),false);
 }
});
test('default snapshot lasts eight weeks and ends awaiting review, never cycles',async()=>{
 const f=fixture();await f.db.runTransaction(async tx=>{tx.update(f.db.collection('users').doc('member'),writeDefault(tx,f.db,'member',now));});
 const value=f.records.get('assignedPrograms/default-member');assert.equal(value.snapshot.days.flatMap(d=>d.entries).length,25);
 assert.equal(status(value,new Date('2027-02-01')),'completed');assert.equal(f.records.get('users/member').programInitialized,true);
 await assert.rejects(f.db.runTransaction(async tx=>writeDefault(tx,f.db,'member',now)));
});


test('forearms and abs alone are training selections, retained in history without fabricated rows',async()=>{
 for(const groups of [['forearms'],['abs'],['forearms','abs']]){
  const f=fixture(),body=input();body.days[0].muscleGroups=groups;body.days[0].entries=[];
  const first=await f.service.assign(body,'coach',now);
  const saved=(await f.service.read('member',first.id)).program.snapshot.days[0];
  assert.equal(saved.kind,'training');assert.deepEqual(saved.muscleGroups,groups);assert.deepEqual(saved.entries,[]);
  assert.equal((await f.service.assign(body,'coach',now)).replayed,true);
  assert.equal([...f.records.keys()].filter(k=>k.includes('/notifications/')).length,1);
  await f.service.assign({...input(),requestId:'replacement',expectedProgramId:first.id},'coach',now);
  assert.deepEqual((await f.service.read('member',first.id)).program.snapshot.days[0],saved);
  assert.equal(f.records.get('assignedPrograms/'+first.id).superseded,true);
 }
});
test('group-only exceptions do not weaken other muscles or populated exercise validation',()=>{
 const body=input();body.days[0].muscleGroups=['back','forearms','abs'];
 assert.doesNotThrow(()=>validateInput(body,now));
 body.days[0].entries=[];
 assert.throws(()=>validateInput(body,now),{code:'muscle_group_without_exercises',details:{day:1,muscleGroup:'back'}});
 body.days[0].muscleGroups=['forearms','abs'];
 assert.equal(validateInput(body,now)[0].kind,'training');
 body.days[0].muscleGroups=[];
 assert.throws(()=>validateInput(body,now),{code:'no_training_days'});
});
