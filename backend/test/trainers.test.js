const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const { provisionTrainer, setTrainerActive, publicTrainer, completeTrainerSetup, sendSetup, firebaseSetupSender } = require('../services/trainers');
const { createAdminTrainersRouter, createTrainerRouter } = require('../routes/trainers');
const { createWorkoutsRouter } = require('../routes/workouts');
const { getAccess } = require('../services/access');
function fixture() {
  const records = new Map(), accounts = new Map(), revoked = [];
  let queue = Promise.resolve(), failProfile = false;
  function doc(path) { return { path, id: path.split('/').at(-1), get: async () => ({ exists:records.has(path), data:()=>records.get(path) }) }; }
  const db = { collection(name) { const filters=[];let limit=Infinity,cursor='';return {
    doc:id=>doc(`${name}/${id}`),where(k,op,v){filters.push([k,v]);return this;},orderBy(){return this;},limit(n){limit=n;return this;},startAfter(v){cursor=v;return this;},
    async get(){return {docs:[...records].filter(([k,v])=>k.startsWith(name+'/')&&k.split('/').length===2&&k.split('/')[1]>cursor&&filters.every(([key,value])=>v[key]===value)).sort(([a],[b])=>a.localeCompare(b)).slice(0,limit).map(([k,v])=>({id:k.split('/')[1],data:()=>v}))};}
  };},runTransaction(fn){ const p=queue.then(async()=>{const writes=[];const result=await fn({get:r=>r.get(),create(r,v){if(records.has(r.path))throw Error('exists');if(failProfile&&r.path.startsWith('users/')){failProfile=false;throw Error('offline');}writes.push(()=>records.set(r.path,v));},update(r,v){writes.push(()=>records.set(r.path,{...records.get(r.path),...v}));}});writes.forEach(f=>f());return result;});queue=p.catch(()=>{});return p;}};
  const notFound=()=>Object.assign(Error('missing'),{code:'auth/user-not-found'});
  const auth={async getUser(uid){if(!accounts.has(uid))throw notFound();return accounts.get(uid);},async getUserByEmail(email){const u=[...accounts.values()].find(u=>u.email===email);if(!u)throw notFound();return u;},
    async createUser(input){assert.ok(input.password.length>=32);assert.equal(input.emailVerified,false);if(accounts.has(input.uid))throw Object.assign(Error('exists'),{code:'auth/uid-already-exists'});const {password,...safe}=input;const u={...safe,disabled:false,metadata:{}};accounts.set(u.uid,u);return u;},
    async updateUser(uid,update){Object.assign(await this.getUser(uid),update);},async revokeRefreshTokens(uid){revoked.push(uid);},
    async verifyIdToken(token,checkRevoked){assert.equal(checkRevoked,true);const u=await this.getUser(token);if(u.disabled||revoked.includes(token))throw Error('revoked');return {uid:token,email_verified:u.emailVerified};}
  };
  function add(uid,role,verified=true){records.set('users/'+uid,{role,isActive:true,setupComplete:true,email:uid+'@example.test',displayName:uid});accounts.set(uid,{uid,email:uid+'@example.test',emailVerified:verified,metadata:{lastSignInTime:'2026-11-29'},disabled:false});}
  return {db,auth,records,accounts,revoked,add,failProfile(){failProfile=true;}};
}
const input={fullName:'Trainer Example',email:'trainer@example.test'};

test('trainer provisioning is resumable, concurrent/idempotent and never exposes secrets',async()=>{
 const f=fixture();f.failProfile();
 await assert.rejects(provisionTrainer({...f,input,adminUid:'admin'}));
 assert.equal(f.accounts.size,1);assert.equal([...f.records.keys()].filter(k=>k.startsWith('users/')).length,0);
 const results=await Promise.all([provisionTrainer({...f,input,adminUid:'admin'}),provisionTrainer({...f,input,adminUid:'admin'})]);
 assert.equal(results[0].uid,results[1].uid);assert.equal(f.accounts.size,1);assert.equal(results[0].status,'pendingSetup');
 assert.ok(!/password|hash|resetLink/.test(JSON.stringify(results)));
 assert.ok(!/password|resetLink/.test(JSON.stringify([...f.records.values()])));
 await assert.rejects(provisionTrainer({...f,input:{...input,role:'admin'},adminUid:'admin'}),{code:'invalid_trainer'});
});

test('existing administrator/member accounts and roles cannot be adopted or changed',async()=>{
 for(const role of ['admin','member']){const f=fixture();f.add('existing',role);const before=structuredClone([...f.records]);
 await assert.rejects(provisionTrainer({...f,input:{...input,email:'existing@example.test'},adminUid:'admin'}),{code:'trainer_exists'});
 assert.deepEqual(f.records.get('users/existing'),before[0][1]);assert.equal(f.accounts.size,1);
 await assert.rejects(setTrainerActive({...f,uid:'existing',active:false,adminUid:'admin'}),{code:'trainer_not_found'});
 }
});

test('deactivation blocks access before auth update, revokes tokens, and safely resumes failure',async()=>{
 const f=fixture();f.add('coach','trainer');
 f.auth.updateUser=async()=>{assert.equal(f.records.get('users/coach').isActive,false);throw Error('temporary');};
 await assert.rejects(setTrainerActive({...f,uid:'coach',active:false,adminUid:'admin'}));
 assert.deepEqual(await getAccess(f.db,{uid:'coach',email_verified:true}),{allowed:false});
 await assert.rejects(setTrainerActive({...f,uid:'coach',active:true,adminUid:'admin'}),{code:'operation_pending'});
 f.records.get('users/coach').managementLeaseUntil=0;
 f.auth.updateUser=async(uid,v)=>Object.assign(f.accounts.get(uid),v);
 const disabled=await setTrainerActive({...f,uid:'coach',active:false,adminUid:'admin'});
 assert.equal(disabled.status,'disabled');assert.equal(f.accounts.get('coach').disabled,true);assert.deepEqual(f.revoked,['coach']);
 const active=await setTrainerActive({...f,uid:'coach',active:true,adminUid:'admin'});
 assert.equal(active.status,'active');assert.equal(f.accounts.get('coach').disabled,false);assert.equal(f.revoked.length,2);
});

test('setup mail is trainer-only, cooldown protected, and sends no reset links to the caller',async()=>{
 const f=fixture();f.add('coach','trainer');f.add('member','member');const sent=[];
 const args={...f,sendEmail:async(...a)=>sent.push(a),uid:'coach',locale:'ar',now:200000};
 assert.deepEqual(await sendSetup(args),{sent:true});assert.deepEqual(sent,[['coach@example.test','ar']]);
 await assert.rejects(sendSetup(args),{code:'email_cooldown'});
 await assert.rejects(sendSetup({...args,uid:'member'}),{code:'trainer_not_found'});
 f.records.get('users/coach').isActive=false;
 await assert.rejects(sendSetup({...args,now:300000}),{code:'trainer_disabled'});
 let request;
 const sender=firebaseSetupSender({apiKey:'fake-key',fetchImpl:async(url,options)=>{request={url,options};return {ok:true};}});
 await sender('coach@example.test','ar');
 assert.deepEqual(JSON.parse(request.options.body),{requestType:'PASSWORD_RESET',email:'coach@example.test'});
 assert.equal(request.options.headers['X-Firebase-Locale'],'ar');
});

test('statuses reflect setup, verification, activity and fail-closed management operations',()=>{
 const p={displayName:'Coach',email:'coach@example.test',isActive:true,setupComplete:true};
 assert.equal(publicTrainer('c',{...p,setupComplete:false},{metadata:{lastSignInTime:'created-by-emulator'}}).status,'pendingSetup');
 assert.equal(publicTrainer('c',p,{metadata:{lastSignInTime:'today'},emailVerified:false}).status,'pendingVerification');
 assert.equal(publicTrainer('c',p,{metadata:{lastSignInTime:'today'},emailVerified:true}).status,'active');
 assert.equal(publicTrainer('c',{...p,managementPending:true},{emailVerified:true}).status,'disabled');
});

test('HTTP authorization matrix: trainers cannot use admin/member APIs; unverified/disabled/changed roles denied',async t=>{
 const f=fixture();f.add('admin','admin');f.add('coach','trainer');f.add('unverified','trainer',false);f.add('member','member');
 const app=express();app.use(express.json());app.use('/admin/trainers',createAdminTrainersRouter({...f,sendEmail:async()=>{}}));app.use('/trainer',createTrainerRouter(f));app.use('/auth/workouts',createWorkoutsRouter(f));
 const server=await new Promise(resolve=>{const s=app.listen(0,'127.0.0.1',()=>resolve(s));});t.after(()=>new Promise(resolve=>server.close(resolve)));
 const request=(path,uid,body)=>fetch(`http://127.0.0.1:${server.address().port}${path}`,{method:body?'POST':'GET',headers:{authorization:'Bearer '+uid,'content-type':'application/json'},body:body?JSON.stringify(body):undefined});
 for(const uid of ['member','coach','unverified']) assert.equal((await request('/admin/trainers',uid)).status,403);
 for(const uid of ['member','admin','unverified']) assert.equal((await request('/trainer/profile',uid)).status,403);
 assert.equal((await request('/trainer/profile','coach')).status,200);
 assert.equal((await request('/auth/workouts','coach')).status,403);
 assert.equal((await request('/admin/trainers','admin')).status,200);
 const created=await (await request('/admin/trainers','admin',input)).json();assert.equal(created.trainer.status,'pendingSetup');
 const data=await (await request('/admin/trainers?q=Trainer','admin')).json();assert.equal(data.trainers.length,1);
 assert.equal((await request('/admin/trainers/member/active','admin',{active:false})).status,404);
 assert.equal((await request('/admin/trainers','admin',{...input,role:'admin'})).status,400);
 assert.equal((await request('/trainer/members','coach')).status,404);
 f.records.get('users/coach').role='member';assert.equal((await request('/trainer/profile','coach')).status,403);
 f.records.get('users/coach').role='trainer';f.records.get('users/coach').isActive=false;assert.equal((await request('/trainer/profile','coach')).status,403);
 f.accounts.get('coach').disabled=true;assert.equal((await request('/trainer/profile','coach')).status,401);
 const access=await getAccess(f.db,{uid:'unverified',email_verified:false});assert.equal(access.allowed,false);assert.equal(access.requiresVerification,true);
});


test('setup completion requires a signed password provider session and is independent of creation metadata',async()=>{
 const f=fixture();f.add('coach','trainer');f.records.get('users/coach').setupComplete=false;
 await completeTrainerSetup(f.db,{uid:'coach',firebase:{sign_in_provider:'custom'}});
 assert.equal(f.records.get('users/coach').setupComplete,false);
 const token={uid:'coach',email_verified:false,firebase:{sign_in_provider:'password'}};
 assert.equal((await getAccess(f.db,token)).requiresVerification,true);
 assert.equal(f.records.get('users/coach').setupComplete,true);
 const stamp=f.records.get('users/coach').setupCompletedAt;
 await completeTrainerSetup(f.db,token);
 assert.equal(f.records.get('users/coach').setupCompletedAt,stamp);
 f.add('member','member');await completeTrainerSetup(f.db,{...token,uid:'member'});
 assert.equal(f.records.get('users/member').setupCompletedAt,undefined);
});
