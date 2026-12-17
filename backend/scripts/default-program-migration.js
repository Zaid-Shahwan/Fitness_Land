'use strict';
// Preview first. No backend startup, login or renewal path invokes this script.
const {createHash}=require('node:crypto');
const {FieldPath}=require('firebase-admin/firestore');
const {writeDefault}=require('../services/training/assignments');
async function preview(db){
 const candidates=[];let cursor;
 do{
  let query=db.collection('users').where('role','==','member').orderBy(FieldPath.documentId()).limit(50);
  if(cursor)query=query.startAfter(cursor);
  const page=await query.get();
  for(const doc of page.docs){const p=doc.data();if(p.isActive!==true||p.programInitialized||p.activeProgramId||!p.memberId)continue;
   const [member,history]=await Promise.all([db.collection('members').doc(p.memberId).get(),db.collection('assignedPrograms').where('ownerUid','==',doc.id).limit(1).get()]);
   if(member.data()?.uid===doc.id&&!history.docs.length)candidates.push({uid:doc.id,memberId:p.memberId});
  }
  cursor=page.docs.length===50?page.docs.at(-1).id:null;
 }while(cursor);
 const digest=createHash('sha256').update(JSON.stringify(candidates)).digest('hex');
 return {candidates,count:candidates.length,digest};
}
async function apply(db,plan,now=new Date()){
 let created=0;
 for(const item of plan.candidates){const result=await db.runTransaction(async tx=>{
  const owner=db.collection('users').doc(item.uid);
  const [profile,member,history]=await Promise.all([tx.get(owner),tx.get(db.collection('members').doc(item.memberId)),tx.get(db.collection('assignedPrograms').where('ownerUid','==',item.uid).limit(1))]);
  const p=profile.data();
  if(p?.role!=='member'||p.isActive!==true||p.memberId!==item.memberId||p.activeProgramId||p.programInitialized||member.data()?.uid!==item.uid||history.docs.length)return false;
  tx.update(owner,writeDefault(tx,db,item.uid,now));return true;
 });if(result)created++;}
 return {created,skipped:plan.count-created};
}
if(require.main===module){(async()=>{
 const args=process.argv.slice(2),project=args.find(x=>x.startsWith('--project='))?.slice(10);
 const local=project==='demo-fitness-land'&&/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST||'');
 if(!local && !args.includes('--approved-production-migration'))throw Error('Use local emulators; production requires separate approval and explicit flag.');
 if(!project)throw Error('Explicit --project required.');
 const {initializeApp,deleteApp}=require('firebase-admin/app'),{getFirestore}=require('firebase-admin/firestore');
 const app=initializeApp({projectId:project});try{
  const db=getFirestore(app),plan=await preview(db);
  if(!args.includes('--apply')){console.log(JSON.stringify(plan,null,2));return;}
  if(args.find(x=>x.startsWith('--digest='))?.slice(9)!==plan.digest)throw Error('Preview digest changed; review a new preview.');
  console.log(JSON.stringify(await apply(db,plan)));
 }finally{await deleteApp(app);}
})().catch(()=>{console.error('Migration refused or failed. No credentials or member data logged.');process.exitCode=1;});}
module.exports={preview,apply};
