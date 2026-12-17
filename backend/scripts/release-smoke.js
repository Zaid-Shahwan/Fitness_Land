const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const project = 'demo-fitness-land';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const dbHost = process.env.FIRESTORE_EMULATOR_HOST;
const storageHost = process.env.FIREBASE_STORAGE_EMULATOR_HOST;
if (process.env.GCLOUD_PROJECT !== project ||
    ![authHost, dbHost, storageHost].every(host => /^127\.0\.0\.1:\d+$/.test(host || ''))) {
  throw Error('Run with the local Auth, Firestore and Storage emulators and demo-fitness-land.');
}
const app = require('../server');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

async function smoke() {
  const server = await new Promise(resolve => { const s = app.listen(0, '127.0.0.1', () => resolve(s)); });
  const api = 'http://127.0.0.1:' + server.address().port;
  async function call(url, { token, body, status = 200, headers = {} } = {}) {
    const res = await fetch(url, { method: body === undefined ? 'GET' : 'POST',
      headers: { ...(token && { Authorization: 'Bearer ' + token }), 'Content-Type': 'application/json', ...headers },
      body: typeof body === 'string' ? body : JSON.stringify(body) });
    const result = await res.json();
    const code = typeof result.error === 'string' ? result.error : result.error?.status || '';
    assert.equal(res.status, status, new URL(url).pathname + ': unexpected HTTP status ' + code);
    return result;
  }
  const identity = (action, body) => call('http://' + authHost + '/identitytoolkit.googleapis.com/v1/accounts:' + action + '?key=demo', { body });
  const id = randomUUID().slice(0, 8).toUpperCase();
  const email = id + '@example.test';
  const password = 'Smoke-local-only-72';
  try {
    const admin = await identity('signUp', { email, password, returnSecureToken: true });
    await getFirestore().collection('users').doc(admin.localId).set({ role: 'admin', isActive: true });
    await call(api + '/admin/dashboard', { token: admin.idToken, status: 403 });
    await identity('sendOobCode', { requestType: 'VERIFY_EMAIL', idToken: admin.idToken });
    const codes = await call('http://' + authHost + '/emulator/v1/projects/' + project + '/oobCodes');
    const verification = codes.oobCodes.find(c => c.email?.toLowerCase() === email.toLowerCase() && c.requestType === 'VERIFY_EMAIL');
    assert.ok(verification, 'Auth emulator issued the verification email');
    await identity('update', { oobCode: verification.oobCode });
    const token = (await identity('signInWithPassword', { email, password, returnSecureToken: true })).idToken;
    await call(api + '/admin/dashboard', { token });
    const imp = api + '/admin/members/import/';
    const upload = await call(imp + 'upload', {token, headers:{'Content-Type':'application/octet-stream','X-File-Name':'smoke.csv'},
      body:'Number,Name,Start,End\n' + id + ',Demo Member,2024-01-01,2099-12-31'});
    const preview = await call(imp + 'preview', {token,body:{uploadId:upload.uploadId,sheetName:upload.sheets[0].name,
      mapping:{membershipNumber:0,fullName:1,startDate:2,expirationDate:3}}});
    await call(imp + 'confirm',{token,body:{importId:preview.importId,updateExisting:false}});
    const login = (pass, status=200) => call(api+'/auth/login',{body:{membershipNumber:id,password:pass},status});
    assert.deepEqual(await login(id),{setupRequired:true});
    await call(api+'/auth/activation/complete',{body:{membershipNumber:id,temporaryPassword:id,newPassword:password}});
    await login(id,401);
    const signed = await identity('signInWithCustomToken',{token:(await login(password)).customToken,returnSecureToken:true});
    const member = signed.idToken;
    const uid = (await getAuth().verifyIdToken(member)).uid;
    assert.equal((await call(api+'/auth/session',{token:member})).allowed,true);
    await call(api+'/admin/dashboard',{token:member,status:403});
    const doc = 'http://'+dbHost+'/v1/projects/'+project+'/databases/(default)/documents/';
    await call(doc+'users/'+uid,{token:member});
    await call(doc+'memberCredentials/'+id,{token:member,status:403});
    const object = 'http://'+storageHost+'/v0/b/'+project+'.appspot.com/o';
    const file = encodeURIComponent('users/'+uid+'/profile/avatar.png');
    const photo = await fetch(object+'?name='+file, {method:'POST',headers:{Authorization:'Firebase '+member,'Content-Type':'image/png'},body:Buffer.from([137,80,78,71])});
    assert.equal(photo.status,200,'own avatar upload');
    const other = await fetch(object+'/'+file,{headers:{Authorization:'Firebase '+token}});
    assert.equal(other.status,403,'other account cannot read photo');
    await call(api+'/auth/home',{token:member});
    await call(api+'/auth/progress',{token:member});
    await call(api+'/admin/members/'+id+'/status',{token,body:{status:'suspended'}});
    assert.equal((await call(api+'/auth/session',{token:member})).allowed,false);
    await call(doc+'users/'+uid,{token:member,status:403});
    assert.equal((await getAuth().getUser(uid)).disabled,false);
    await getFirestore().collection('members').doc(id).update({ expiresAt:new Date(Date.now()-86400000), status:'expired' });
    assert.equal((await call(api+'/auth/session',{token:member})).allowed,false);
    const renewal={days:30,requestId:randomUUID().replaceAll('-','')};
    await call(api+'/admin/members/'+id+'/renew',{token,body:renewal});
    assert.equal((await call(api+'/admin/members/'+id+'/renew',{token,body:renewal})).repeated,true);
    assert.equal((await call(api+'/auth/session',{token:member})).allowed,true);
    const reset=await call(api+'/admin/members/'+id+'/reset-code',{token,body:{}});
    const replacement='Updated-local-only-82';
    await call(api+'/auth/password/reset',{body:{membershipNumber:id,activationCode:reset.activationCode,newPassword:replacement}});
    assert.equal((await call(api+'/auth/session',{token:member})).allowed,false);
    await login(password,401);
    assert.ok((await login(replacement)).customToken);
    console.log('PASS: admin email verification, import, activation, data rules, suspension, expiry, renewal and password recovery.');
  } finally {
    await new Promise(resolve => server.close(resolve));
    await getFirestore().terminate();
  }
}
smoke().catch(err=>{console.error(err.message);process.exitCode=1;});
