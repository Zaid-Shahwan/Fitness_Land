const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { activateMember, loginMember, resetMemberPassword } = require('../services/activation');
const { getAccess } = require('../services/access');
const { newCode } = require('../services/member-import-data');
const { changePassword, profileUpdate } = require('../routes/member-account');
function fixture(id = '7') {
  const records = new Map([['members/' + id, { fullName: 'Test Member', status: 'pending_activation', expiresAt: new Date(Date.now()+86400000) }]]);
  const users = new Map(); let queue = Promise.resolve(); let failFinalize = false;
  const doc = path => ({ path, id: path.split('/').at(-1), get: async () => snap(path), collection: name => collection(path + '/' + name) });
  const snap = path => ({ exists: records.has(path), data: () => records.get(path), ref: doc(path) });
  const collection = name => ({ doc: (key = crypto.randomUUID()) => doc(name + '/' + key) });
  const db = { collection, runTransaction(callback) {
    const run = queue.then(async () => {
      const writes = [];
      const result = await callback({ get: async ref => snap(ref.path),
        set: (ref,data) => writes.push(() => records.set(ref.path,data)),
        create: (ref,data) => {
          if(failFinalize && ref.path.startsWith('users/')) {failFinalize=false;throw new Error('outage');}
          if(records.has(ref.path)) throw new Error('exists');
          writes.push(() => records.set(ref.path,data));
        },
        update: (ref,data) => writes.push(() => records.set(ref.path,{...records.get(ref.path),...data})),
        delete: ref => writes.push(() => records.delete(ref.path)),
      }); writes.forEach(write=>write()); return result;
    }); queue=run.catch(()=>{}); return run;
  } };
  const auth = { createUser: async user => { if(users.has(user.uid)) throw Object.assign(new Error(),{code:'auth/uid-already-exists'});users.set(user.uid,user);return user; },
    getUser: async uid => users.get(uid), createCustomToken: async (uid,claims) => JSON.stringify({uid,...claims}) };
  return {db,auth,records,users,id,fail:()=>{failFinalize=true;}, input:{membershipNumber:id,temporaryPassword:id,newPassword:'PersonalPass123!'}};
}
test('member password change requires the old password and invalidates other sessions and reset codes', async () => {
  const f = fixture();
  await activateMember(f);
  const login = password => loginMember({ ...f, input: { membershipNumber: f.id, password } });
  const token = JSON.parse((await login(f.input.newPassword)).customToken);
  const owner = f.db.collection('users').doc(token.uid);
  const resetPath = 'memberPasswordResets/' + f.id;
  f.records.set(resetPath, { uid: token.uid });
  const change = currentPassword => changePassword({ db: f.db, owner, token,
    input: { currentPassword, newPassword: 'NewPersonalPass1!' } });
  await assert.rejects(change('IncorrectPass1!'));
  assert.ok(f.records.has(resetPath));
  await change(f.input.newPassword);
  assert.equal(f.records.has(resetPath), false);
  assert.equal((await getAccess(f.db, token)).allowed, false);
  await assert.rejects(login(f.input.newPassword));
  assert.ok((await login('NewPersonalPass1!')).customToken);
  assert.equal([...f.records.values()].filter(v => v.kind === 'password_changed').length, 1);
});
test('profile updates permit only preferred name, inbox preferences and greeting privacy', () => {
  assert.deepEqual(profileUpdate({ preferredName: ' Sam ', reminders: false }), { preferredName: 'Sam', reminders: false });
  for (const body of [{role:'admin'}, {isActive:true}, {security:false}, {renewals:'false'}, {}]) {
    assert.throws(() => profileUpdate(body), /invalid_profile/);
  }
});
test('initial password only opens setup and returns no authentication token', async()=>{
 const f=fixture();const result=await loginMember({...f,input:{membershipNumber:f.id,password:f.id}});
 assert.deepEqual(result,{setupRequired:true});assert.equal(f.users.size,0);
});
test('unknown member and wrong initial password cannot create accounts', async()=>{
 const f=fixture();await assert.rejects(activateMember({...f,input:{...f.input,temporaryPassword:'wrong'}}));
 await assert.rejects(activateMember({...f,input:{...f.input,membershipNumber:'999',temporaryPassword:'999'}}));assert.equal(f.users.size,0);
});
test('personal password cannot equal the ID even when it meets length rules', async()=>{
 const f=fixture('123456789');await assert.rejects(activateMember({...f,input:{...f.input,newPassword:f.id}}));
});
test('setup is single use, stores no plaintext and disables the initial password', async()=>{
 const f=fixture();await activateMember(f);assert.equal(f.users.size,1);
 assert.equal(JSON.stringify([...f.records]).includes(f.input.newPassword),false);
 await assert.rejects(activateMember(f));
 await assert.rejects(loginMember({...f,input:{membershipNumber:f.id,password:f.id}}));
 const response=await loginMember({...f,input:{membershipNumber:f.id,password:f.input.newPassword}});
 const token=JSON.parse(response.customToken);assert.equal((await getAccess(f.db,token)).allowed,true);
});
test('simultaneous setup attempts create only one credential', async()=>{
 const f=fixture();const outcomes=await Promise.allSettled([activateMember(f),activateMember(f)]);
 assert.equal(outcomes.filter(r=>r.status==='fulfilled').length,1);assert.equal(f.users.size,1);
});
test('partial failure retries the reserved Firebase UID', async()=>{
 const f=fixture();f.fail();await assert.rejects(activateMember(f));await activateMember(f);assert.equal(f.users.size,1);
});
test('password reset consumes its code and invalidates old passwords and sessions', async()=>{
 const f=fixture();await activateMember(f);
 const old=JSON.parse((await loginMember({...f,input:{membershipNumber:f.id,password:f.input.newPassword}})).customToken);
 const code=newCode();f.records.set('memberPasswordResets/'+f.id,{...code.secret,uid:old.uid});
 const input={membershipNumber:f.id,activationCode:code.activationCode,newPassword:'Replacement123!'};
 await resetMemberPassword({...f,input});await assert.rejects(resetMemberPassword({...f,input}));
 await assert.rejects(loginMember({...f,input:{membershipNumber:f.id,password:f.input.newPassword}}));
 assert.equal((await getAccess(f.db,old)).allowed,false);
 const current=JSON.parse((await loginMember({...f,input:{membershipNumber:f.id,password:input.newPassword}})).customToken);
 assert.equal((await getAccess(f.db,current)).allowed,true);
});
test('expired reset code and suspended membership fail closed', async()=>{
 const f=fixture();await activateMember(f);const token=JSON.parse((await loginMember({...f,input:{membershipNumber:f.id,password:f.input.newPassword}})).customToken);
 const code=newCode();f.records.set('memberPasswordResets/'+f.id,{...code.secret,uid:token.uid,activationCodeExpiresAt:new Date(0)});
 await assert.rejects(resetMemberPassword({...f,input:{membershipNumber:f.id,activationCode:code.activationCode,newPassword:'NewPassword123!'}}));
 f.records.get('members/'+f.id).status='suspended';assert.equal((await getAccess(f.db,token)).allowed,false);
});
