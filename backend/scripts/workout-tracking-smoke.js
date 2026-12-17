'use strict';
const assert=require('node:assert/strict'),{randomUUID}=require('node:crypto');
const projectId='demo-fitness-land';
if(!/^127\.0\.0\.1:\d+$/.test(process.env.FIREBASE_AUTH_EMULATOR_HOST||'')||!/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST||'')||(process.env.GCLOUD_PROJECT&&process.env.GCLOUD_PROJECT!==projectId))throw Error('Loopback demo emulators required');
const {initializeApp,deleteApp}=require('firebase-admin/app'),{getAuth}=require('firebase-admin/auth'),{getFirestore}=require('firebase-admin/firestore');
const express=require('express');
async function main(){
 const app=initializeApp({projectId}),auth=getAuth(app),db=getFirestore(app),prefix=randomUUID().slice(0,8),web=express();
 web.use(express.json({limit:'256kb'}));web.use('/auth/training-sessions',require('../routes/training-sessions')({db,auth}));web.use('/auth/training-progress',require('../routes/training-progress')({db,auth}));web.use('/trainer/training',require('../routes/training')({db,auth}));web.use('/auth/workouts',require('../routes/workouts').createWorkoutsRouter({db,auth}));web.use('/auth/workout-notifications',require('../routes/workout-notifications')({db,auth}));
 const server=await new Promise(resolve=>{const s=web.listen(0,'127.0.0.1',()=>resolve(s));});
 const base=`http://127.0.0.1:${server.address().port}`;
 async function identity(action,body){const response=await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:${action}?key=demo`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});assert.equal(response.status,200);return response.json();}
 async function request(path,token,body,expected=200){const response=await fetch(base+path,{method:body?'POST':'GET',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:body?JSON.stringify(body):undefined});if(response.status!==expected)console.log(JSON.stringify({failedPath:path,status:response.status}));assert.equal(response.status,expected,`${path} status`);return response.json();}
 try{
  const password='Local-only-Secret-42!',coach=await auth.createUser({email:`coach-${prefix}@example.test`,password,emailVerified:true});
  await db.collection('users').doc(coach.uid).set({role:'trainer',isActive:true,setupComplete:true,fullName:'Local Coach'});
  const trainerToken=(await identity('signInWithPassword',{email:coach.email,password,returnSecureToken:true})).idToken;
  const members=[];
  for(let i=0;i<2;i++){
   const id=`FL-${prefix}-${i}`.toUpperCase();await db.collection('members').doc(id).set({fullName:'Synthetic Member '+i,status:'pending_activation',startsAt:new Date(Date.now()-86400000),expiresAt:new Date(Date.now()+90*86400000)});
   await require('../services/activation').activateMember({db,auth,input:{membershipNumber:id,temporaryPassword:id,newPassword:password}});
   const {customToken}=await require('../services/activation').loginMember({db,auth,input:{membershipNumber:id,password}});
   const session=await identity('signInWithCustomToken',{token:customToken,returnSecureToken:true});members.push({id,uid:(await db.collection('members').doc(id).get()).data().uid,token:session.idToken});
  }
  const member=members[0],other=members[1];
  const defaultId=(await request('/auth/workouts',member.token)).assignedProgram.id;
  assert.equal(defaultId,'default-'+member.uid);
  const search=await request('/trainer/training/workflow/members?q='+encodeURIComponent(member.id),trainerToken);assert.equal(search.items[0].uid,member.uid);assert.equal(search.items[0].expiresAt,undefined);
  await request('/trainer/training/workflow/members',member.token,undefined,403);
  const today=new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Amman',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
  const body={requestId:'assign-'+prefix,memberUid:member.uid,expectedProgramId:defaultId,durationWeeks:8,goal:'strength',startDate:today,notes:'Local test',days:Array.from({length:7},(_,i)=>({day:i+1,kind:i===0?'training':'rest',muscleGroups:i===0?['back']:[],entries:i===0?[{exerciseId:'deadlift',equipmentId:null,sets:4,repetitions:[12,10,8,6],restSeconds:60,superset:null}]:[]}))};
  const [one,two]=await Promise.all([request('/trainer/training/workflow/assign',trainerToken,body),request('/trainer/training/workflow/assign',trainerToken,body)]);assert.equal(one.id,two.id);
  const plan=(await request('/auth/workouts/assigned',member.token)).program;assert.equal(plan.id,one.id);assert.deepEqual(plan.snapshot.days[0].entries[0].repetitions,[12,10,8,6]);
  await request('/auth/workouts/assigned?id='+one.id,other.token,undefined,404);await request('/auth/workouts/assigned',trainerToken,undefined,403);
  const inbox=await request('/auth/workout-notifications',member.token);assert.equal(inbox.unread,1);assert.equal(inbox.items.length,1);await request('/auth/workout-notifications/read',member.token,{id:inbox.items[0].id});assert.equal((await request('/auth/workout-notifications',member.token)).unread,0);
  await request('/auth/workout-notifications/read',other.token,{id:inbox.items[0].id},404);
  const startBody={requestId:'session-'+prefix,programId:plan.id,programRevision:plan.revision,day:1};
  const started=await request('/auth/training-sessions/start',member.token,startBody);
  assert.equal((await request('/auth/training-sessions/start',member.token,startBody)).session.id,started.session.id);
  await request('/auth/training-sessions/current',trainerToken,undefined,403);
  const actual=started.session.actual;actual.exercises[0].sets[0]={setNumber:1,actualReps:9,actualWeightKg:12.5,completed:true};
  const finish={operationId:'finish-'+prefix,version:0,status:'finished',endedAt:new Date().toISOString(),actual};
  const completed=await request('/auth/training-sessions/'+started.session.id+'/save',member.token,finish);
  assert.equal(completed.session.summary.volume,112.5);
  await request('/auth/training-sessions/'+started.session.id+'/save',member.token,finish);
  await request('/auth/training-sessions/'+started.session.id+'/save',other.token,finish,404);
  const stats=await request('/auth/training-progress/summary',member.token);assert.equal(stats.finished,1);
  assert.equal((await request('/auth/training-progress/summary',other.token)).finished,0);
  await request('/auth/training-progress/weight',member.token,{date:today,weightKg:75.5,version:0});
  assert.equal((await request('/auth/training-progress/weight?range=30',member.token)).items[0].weightKg,75.5);
  const coachStats=await request('/trainer/training/workflow/members/'+member.uid+'/progress',trainerToken);assert.equal(coachStats.finished,1);assert.equal(JSON.stringify(coachStats).includes('weightKg'),false);
  assert.equal((await request('/trainer/training/workflow/members/'+member.uid+'/history',trainerToken)).items.length,1);
  await request('/trainer/training/workflow/members/'+member.uid+'/history',other.token,undefined,403);
  await request('/auth/training-progress/weight',trainerToken,undefined,403);
  const batch=db.batch();for(let i=1;i<=205;i++){const date=new Date(+new Date(today)-i*86400000).toISOString().slice(0,10);batch.set(db.collection('users').doc(member.uid).collection('measurements').doc(date),{data:{weightKg:70+i/100},version:1});}await batch.commit();
  const weightPage=await request('/auth/training-progress/weight?range=all',member.token);assert.equal(weightPage.items.length,200);assert.ok(weightPage.cursor);
  const olderWeights=await request('/auth/training-progress/weight?range=all&cursor='+weightPage.cursor,member.token);assert.equal(olderWeights.items.length,6);assert.equal(olderWeights.cursor,null);assert.equal(new Set([...weightPage.items,...olderWeights.items].map(v=>v.date)).size,206);
  const durations=[];for(let i=0;i<5;i++){const start=performance.now();await request('/auth/training-progress/summary',member.token);durations.push(Math.round(performance.now()-start));}
  console.log(JSON.stringify({localSummaryMs:durations,summaryBytes:Buffer.byteLength(JSON.stringify(stats))}));
  const next=await request('/trainer/training/workflow/assign',trainerToken,{...body,requestId:'replacement-'+prefix,expectedProgramId:one.id});assert.notEqual(next.id,one.id);
  assert.equal((await request('/auth/workouts/assigned?id='+one.id,member.token)).program.status,'replaced');
  assert.equal((await request('/auth/training-sessions/history',member.token)).items[0].programId,one.id);
  await require('../services/membership-lifecycle').renewMembership({db,id:member.id,days:30,requestId:randomUUID().replaceAll('-',''),actor:'local-admin'});
  assert.equal((await request('/auth/workouts/assigned',member.token)).program.id,next.id);
  const dashboard=await request('/trainer/training/workflow/dashboard',trainerToken);assert.equal(dashboard.active,1);assert.equal(dashboard.activity.length,2);
  // Migration previews exclude activated members with existing assignments; retries never overwrite them.
  const migration=require('./default-program-migration');const before=await migration.preview(db);assert.equal(before.candidates.some(c=>c.uid===member.uid),false);assert.equal((await migration.apply(db,before)).created,before.count);
  await db.collection('users').doc(coach.uid).update({isActive:false});await request('/trainer/training/workflow/assign',trainerToken,body,403);
  await db.collection('users').doc(coach.uid).update({isActive:true});await auth.updateUser(coach.uid,{emailVerified:false});await request('/trainer/training/workflow/members',trainerToken,undefined,403);
  console.log('PASS: local assignment, activation default, role and member isolation, retry, history, renewal, dashboard, inbox and migration safeguards.');
 }finally{await new Promise(resolve=>server.close(resolve));await deleteApp(app);}
}
main().catch(error=>{console.error(JSON.stringify({event:'tracking_smoke_failed',type:error.name,code:typeof error.code==='number'?error.code:undefined,assertion:error.operator,actual:typeof error.actual==='number'?error.actual:undefined,expected:typeof error.expected==='number'?error.expected:undefined}));process.exitCode=1;});
