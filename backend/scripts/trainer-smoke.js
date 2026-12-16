// Local-only integration check. Never imports server.js, .env or service-account files.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const projectId = 'demo-fitness-land';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const dbHost = process.env.FIRESTORE_EMULATOR_HOST;
if (process.env.GCLOUD_PROJECT !== projectId || ![authHost, dbHost].every(h => /^127\.0\.0\.1:\d+$/.test(h || ''))) {
  throw Error('Requires demo-fitness-land and loopback Auth/Firestore emulators.');
}
const express = require('express');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { createAdminTrainersRouter, createTrainerRouter } = require('../routes/trainers');
const createAuthRouter = require('../routes/auth');
const createAdminMiddleware = require('../middleware/admin');
const firebase = initializeApp({ projectId });
const auth = getAuth(firebase), db = getFirestore(firebase);
let stage = 'initialize';
async function main() {
  const app = express();
  app.use(express.json({limit:'256kb'}));
  app.use('/trainer/training', require('../routes/training')({db,auth}));
  app.use('/admin/trainers', createAdminTrainersRouter({ db, auth }));
  app.use('/trainer', createTrainerRouter({ db, auth }));
  app.use('/auth', createAuthRouter({ db, auth }));
  app.get('/admin/probe', createAdminMiddleware({ db, auth }), (req,res)=>res.json({ok:true}));
  const server = await new Promise(resolve=>{const s=app.listen(0,'127.0.0.1',()=>resolve(s));});
  const base=`http://127.0.0.1:${server.address().port}`;
  async function request(url, {token,body,status=200}={}) {
    stage = new URL(url).pathname.replace(/trainer_[A-Za-z0-9_-]+/g, ':trainer');
    const response=await fetch(url,{method:body===undefined?'GET':'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});
    assert.equal(response.status,status,`${new URL(url).pathname}: unexpected status`);
    return response.json();
  }
  const identity=(action,body,status=200)=>request(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:${action}?key=demo-key`,{body,status});
  const password='Local-only-Password-42!';
  const prefix=randomUUID().slice(0,8);
  try {
    const admin=await auth.createUser({email:`admin-${prefix}@example.test`,password,emailVerified:true});
    await db.collection('users').doc(admin.uid).set({role:'admin',isActive:true});
    const adminToken=(await identity('signInWithPassword',{email:admin.email,password,returnSecureToken:true})).idToken;
    const input={fullName:'Local Trainer',email:`trainer-${prefix}@example.test`};
    const created=(await request(base+'/admin/trainers',{token:adminToken,body:input})).trainer;
    assert.equal(created.status,'pendingSetup');
    const retry=(await request(base+'/admin/trainers',{token:adminToken,body:input})).trainer;
    assert.equal(retry.uid,created.uid);
    await request(base+'/admin/trainers',{token:adminToken,body:{...input,email:admin.email},status:409});
    assert.equal((await db.collection('users').doc(admin.uid).get()).data().role,'admin');
    await request(base+`/admin/trainers/${created.uid}/setup-email`,{token:adminToken,body:{locale:'en'}});
    // Emulator-only inspection; never print action codes, links or tokens.
    const codes=await request(`http://${authHost}/emulator/v1/projects/${projectId}/oobCodes`);
    const reset=codes.oobCodes.find(c=>c.email===input.email&&c.requestType==='PASSWORD_RESET');
    assert.ok(reset,'setup email must be issued by the Auth emulator');
    await identity('resetPassword',{oobCode:reset.oobCode,newPassword:password});
    let signed=await identity('signInWithPassword',{email:input.email,password,returnSecureToken:true});
    // Explicitly exercise the unverified state regardless of emulator reset semantics.
    await auth.updateUser(created.uid,{emailVerified:false});
    signed=await identity('signInWithPassword',{email:input.email,password,returnSecureToken:true});
    await request(base+'/trainer/profile',{token:signed.idToken,status:403});
    assert.equal((await request(base+'/auth/session',{token:signed.idToken})).requiresVerification,true);
    const pending=(await request(base+`/admin/trainers/${created.uid}`,{token:adminToken})).trainer;
    assert.equal(pending.status,'pendingVerification');
    await identity('sendOobCode',{requestType:'VERIFY_EMAIL',idToken:signed.idToken});
    const verificationCodes=await request(`http://${authHost}/emulator/v1/projects/${projectId}/oobCodes`);
    const verification=verificationCodes.oobCodes.find(c=>c.email===input.email&&c.requestType==='VERIFY_EMAIL');
    assert.ok(verification);
    await identity('update',{oobCode:verification.oobCode});
    const trainerToken=(await identity('signInWithPassword',{email:input.email,password,returnSecureToken:true})).idToken;
    assert.equal((await request(base+'/trainer/profile',{token:trainerToken})).trainer.uid,created.uid);
    const timings=[];
    let first;
    for(let i=0;i<11;i++) {
      const start=performance.now();
      first=await request(base+'/trainer/training/exercises',{token:trainerToken});
      timings.push(performance.now()-start);
    }
    assert.equal(first.items.length,50);
    const second=await request(base+'/trainer/training/exercises?cursor='+encodeURIComponent(first.nextCursor),{token:trainerToken});
    assert.equal(second.items.length,6);
    const templates=await request(base+'/trainer/training/templates',{token:trainerToken});
    assert.equal(templates.items.length,5);
    const reference=await request(base+'/trainer/training/templates/gym-plan-default',{token:trainerToken});
    assert.equal(reference.days.flatMap(d=>d.entries).length,25);
    await request(base+'/trainer/training/exercises',{token:adminToken,status:403});
    await request(docsPlaceholder(),{token:trainerToken,status:403});
    function docsPlaceholder(){return `http://${dbHost}/v1/projects/${projectId}/databases/(default)/documents/trainingExercises/curl`;}
    const {createLibrary}=require('../services/training/library');
    const service=createLibrary({db});
    const edit=await service.save('exercises','curl',{expectedRevision:1,active:false},created.uid);
    assert.equal(edit.revision,2);
    assert.equal((await service.revision('exercises','curl','1')).active,true);
    assert.equal((await service.get('exercises','curl')).active,false);
    await assert.rejects(service.save('exercises','curl',{expectedRevision:1,active:true},created.uid),{code:'revision_conflict'});
    const sorted=timings.slice(1).sort((a,b)=>a-b);
    console.log('PERFORMANCE: '+JSON.stringify({environment:'loopback Auth+Firestore emulators; Node '+process.version,firstCatalogRequestMs:timings[0],warmMedianMs:sorted[5],warmMaxMs:sorted.at(-1),catalogPageBytes:Buffer.byteLength(JSON.stringify(first)),templateSummaryBytes:Buffer.byteLength(JSON.stringify(templates)),samples:timings.length}));
    await request(base+'/admin/probe',{token:trainerToken,status:403});
    await request(base+'/admin/trainers',{token:trainerToken,status:403});
    const docs=`http://${dbHost}/v1/projects/${projectId}/databases/(default)/documents/`;
    await request(docs+'trainerProvisioning/test',{token:trainerToken,status:403});
    await request(docs+'users/'+created.uid,{token:trainerToken,status:403});
    const list=await request(base+'/admin/trainers?q=local',{token:adminToken});
    assert.ok(list.trainers.some(t=>t.uid===created.uid));
    await request(base+`/admin/trainers/${created.uid}/active`,{token:adminToken,body:{active:false}});
    assert.equal((await auth.getUser(created.uid)).disabled,true);
    await request(base+'/trainer/profile',{token:trainerToken,status:401});
    await request(base+'/trainer/training/exercises',{token:trainerToken,status:401});
    await identity('signInWithPassword',{email:input.email,password,returnSecureToken:true},400);
    await request(base+`/admin/trainers/${created.uid}/active`,{token:adminToken,body:{active:true}});
    const fresh=(await identity('signInWithPassword',{email:input.email,password,returnSecureToken:true})).idToken;
    await request(base+'/trainer/profile',{token:fresh});
    console.log('PASS: local Phase 3 library, immutable revisions, source templates, and trainer provisioning, setup email/reset, verification, role isolation, rules, disable/revoke and reactivation.');
  } finally {
    await new Promise(resolve=>server.close(resolve));
    await deleteApp(firebase);
  }
}
main().catch(error=>{console.error(JSON.stringify({event:'trainer_smoke_failed',stage,type:error.name,code:/^[a-z-]+\/[a-z-]+$/.test(error.code || '')?error.code:undefined,actual:typeof error.actual==='number'?error.actual:undefined,expected:typeof error.expected==='number'?error.expected:undefined}));process.exitCode=1;});
