const test=require('node:test'),assert=require('node:assert/strict');
const memory=require('./helpers/training-memory');
const {createSessions,sessionDay,validateActual,emptyActual,summarize}=require('../services/training/sessions');
const {defaultProgram}=require('../services/training/assignments');
const now=new Date('2026-12-02T10:00:00Z');
function fixture(){const f=memory();f.records.set('users/m',{role:'member',isActive:true,activeProgramId:'p'});f.records.set('assignedPrograms/p',{ownerUid:'m',revision:1,title:{en:'Plan',ar:'برنامج'},startDate:'2026-12-01',endAt:new Date('2027-01-01'),snapshot:{days:[{day:1,kind:'training',muscleGroups:['back','abs'],entries:[{exerciseId:'deadlift',occurrenceId:'1-1',name:{en:'Deadlift',ar:'رفعة'},muscleGroup:'back',equipmentId:null,sets:2,repetitions:[12,8],restSeconds:60}]},{day:2,kind:'rest',entries:[]}]}});return {...f,service:createSessions(f)};}
const start={requestId:'s1',programId:'p',programRevision:1,day:1};
test('start is idempotent, owns immutable prescription, resume and partial finish survive replacement',async()=>{
 const f=fixture();const a=await f.service.start('m',start,now),b=await f.service.start('m',start,now);assert.equal(a.session.id,b.session.id);assert.equal((await f.service.current('m')).session.id,'s1');
 await assert.rejects(f.service.start('m',{...start,requestId:'s2'},now),{code:'active_session_exists'});
 await assert.rejects(f.service.start('other',start,now),{status:403});
 f.records.get('users/m').activeProgramId='new-program';
 const actual=a.session.actual;actual.exercises[0].sets[0]={setNumber:1,actualReps:11,actualWeightKg:20.5,completed:true};actual.groups.abs=true;
 const input={operationId:'op1',version:0,status:'finished',endedAt:new Date(+now+600000).toISOString(),actual};
 const saved=await f.service.save('m','s1',input,new Date(+now+600000));
 assert.equal(saved.session.summary.completedSets,1);assert.equal(saved.session.summary.completedExercises,0);assert.equal(saved.session.summary.volume,225.5);assert.equal(saved.session.summary.partial,true);assert.equal(saved.session.personalRecords.length,1);
 assert.deepEqual(saved.session.prescription.entries[0].targets,[{min:12,max:12},{min:8,max:8}]);
 await f.service.save('m','s1',input,new Date(+now+600000));assert.equal(f.records.get('users/m/trainingStats/overview').finished,1);assert.equal((await f.service.current('m')).session,null);
 assert.equal(f.records.get('users/m/workoutSessions/s1').programId,'p');
});
test('actual values validate, bodyweight and group-only completion do not invent sets',()=>{
 const p={entries:[],groups:['abs','forearms']},actual=emptyActual(p);actual.groups.abs=true;
 assert.equal(summarize(p,validateActual(p,actual)).percentage,50);
 const program=defaultProgram('m',now);const prescribed=sessionDay(program,1);const draft=emptyActual(prescribed);
 assert.equal(prescribed.entries[0].targets[0].min,6);assert.equal(prescribed.entries[0].targets[0].max,10);
 draft.exercises[0].sets[0].actualReps=8;draft.exercises[0].sets[0].completed=true;
 assert.doesNotThrow(()=>validateActual(prescribed,draft));assert.equal(summarize(prescribed,draft).volume,0);
 draft.exercises[0].sets[0].actualWeightKg=-1;assert.throws(()=>validateActual(prescribed,draft),{code:'invalid_set'});
 draft.exercises[0].sets.pop();assert.throws(()=>validateActual(prescribed,draft),{code:'prescription_changed'});
});
test('session concurrency, cancellation, rest, revision and future timestamps are guarded',async()=>{
 const f=fixture();await assert.rejects(f.service.start('m',{...start,day:2},now),{code:'rest_day'});
 await assert.rejects(f.service.start('m',{...start,programRevision:2},now),{code:'program_unavailable'});
 const {session}=await f.service.start('m',start,now);const update={operationId:'one',version:0,status:'active',actual:session.actual};
 await f.service.save('m','s1',update,now);await assert.rejects(f.service.save('m','s1',{...update,operationId:'two'},now),{code:'session_changed'});
 await assert.rejects(f.service.save('other','s1',update,now),{status:403});
 await assert.rejects(f.service.save('m','s1',{...update,version:1,operationId:'cancel',status:'cancelled',endedAt:'2027-01-01'},now),{code:'invalid_end_time'});
 await f.service.save('m','s1',{...update,version:1,operationId:'cancel',status:'cancelled',endedAt:now.toISOString()},now);
 assert.equal((await f.service.current('m')).session,null);assert.equal(f.records.has('users/m/workoutSessions/s1'),false);
});
test('PRs ignore unfinished sets and separate equipment; group-only sessions finish without records',async()=>{
 const f=fixture();let a=(await f.service.start('m',start,now)).session;
 a.actual.exercises[0].sets[0]={setNumber:1,actualReps:8,actualWeightKg:20,completed:true};
 a.actual.exercises[0].sets[1]={setNumber:2,actualReps:100,actualWeightKg:900,completed:false};
 const first=await f.service.save('m','s1',{operationId:'finish1',version:0,status:'finished',endedAt:now.toISOString(),actual:a.actual},now);
 assert.equal(first.session.personalRecords[0].maxKg,20);
 const plan=f.records.get('assignedPrograms/p');plan.snapshot.days[0].entries[0].equipmentId='different-machine';
 a=(await f.service.start('m',{...start,requestId:'s2'},now)).session;
 a.actual.exercises[0].sets[0]={setNumber:1,actualReps:5,actualWeightKg:10,completed:true};
 const second=await f.service.save('m','s2',{operationId:'finish2',version:0,status:'finished',endedAt:now.toISOString(),actual:a.actual},now);
 assert.equal(second.session.personalRecords[0].previous,null);
 plan.snapshot.days[0].entries=[];plan.snapshot.days[0].muscleGroups=['abs','forearms'];
 a=(await f.service.start('m',{...start,requestId:'s3'},now)).session;a.actual.groups={abs:true,forearms:true};
 const third=await f.service.save('m','s3',{operationId:'finish3',version:0,status:'finished',endedAt:now.toISOString(),actual:a.actual},now);
 assert.equal(third.session.summary.percentage,100);assert.equal(third.session.summary.completedSets,0);assert.equal(third.session.personalRecords.length,0);
});
