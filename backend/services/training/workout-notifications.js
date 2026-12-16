'use strict';
const {createHash}=require('node:crypto');
const {fail,validId}=require('./coaching');
const hash=token=>createHash('sha256').update(token).digest('hex');
function createWorkoutNotifications({db,messaging}){
 async function register(uid,input,remove=false){
  if(typeof input?.token!=='string'||input.token.length<20||input.token.length>4096)fail('invalid_device');
  const ref=db.collection('notificationDevices').doc(hash(input.token));
  await db.runTransaction(async tx=>{
   const existing=await tx.get(ref);
   if(remove){if(existing.data()?.uid===uid)tx.delete(ref);return;}
   tx.set(ref,{uid,token:input.token,locale:input.locale==='ar'?'ar':'en',updatedAt:new Date(),expiresAt:new Date(Date.now()+30*86400000)});
  });return {saved:true};
 }
 async function inbox(uid,{cursor}={}){
  if(cursor&&!validId(cursor))fail('invalid_cursor');
  const collection=db.collection('users').doc(uid).collection('notifications');
  let query=collection.where('kind','==','workout_assigned').orderBy('createdAt','desc').limit(25);
  if(cursor){const doc=await collection.doc(cursor).get();if(!doc.exists)fail('invalid_cursor');query=query.startAfter(doc);}
  const [page,unread]=await Promise.all([query.get(),collection.where('kind','==','workout_assigned').where('readAt','==',null).count().get()]);
  return {unread:unread.data().count,items:page.docs.map(d=>({id:d.id,programId:d.data().programId,read:d.data().readAt!=null,date:d.data().createdAt?.toDate?.().toISOString()||d.data().createdAt})),nextCursor:page.docs.length===25?page.docs.at(-1).id:null};
 }
 async function read(uid,id){
  if(!validId(id))fail('invalid_notice');
  const ref=db.collection('users').doc(uid).collection('notifications').doc(id);
  await db.runTransaction(async tx=>{const event=(await tx.get(ref)).data();if(event?.kind!=='workout_assigned')fail('notice_not_found',404);if(!event.readAt)tx.update(ref,{readAt:new Date()});});return {read:true};
 }
 async function dispatch(uid,programId){
  if(!messaging)return;
  const event=db.collection('users').doc(uid).collection('notifications').doc('workout-'+programId);
  const claimed=await db.runTransaction(async tx=>{
   const data=(await tx.get(event)).data();
   if(data?.kind!=='workout_assigned'||data.programId!==programId||data.pushState!=='pending')return false;
   tx.update(event,{pushState:'attempting',pushAttemptAt:new Date()});return true;
  });
  if(!claimed)return;
  try{
   const devices=await db.collection('notificationDevices').where('uid','==',uid).limit(10).get();
   const tokens=devices.docs.filter(d=>new Date(d.data().expiresAt?.toDate?.()||d.data().expiresAt)>new Date());
   if(!tokens.length){await event.update({pushState:'no_device'});return;}
   let accepted=0,failed=0;
   for(const device of tokens){
    // Recheck ownership immediately before sending; sign-out removes the binding.
    const current=(await db.collection('notificationDevices').doc(device.id).get()).data();
    if(current?.uid!==uid)continue;
    const ar=current.locale==='ar';
    try{
     await messaging.send({token:current.token,notification:{title:ar?'جدول تمارينك جاهز!':'Your workout plan is ready!',body:ar?'قام مدربك بإعداد جدول تمارين جديد لك. افتح قسم التمارين للاطلاع عليه.':'Your trainer has assigned a new workout program. Open Workouts to view your plan.'},data:{kind:'workout_assigned',programId,ownerUid:uid},android:{notification:{tag:'workout-'+programId},ttl:3600000}});
     accepted++;
    }catch(error){failed++;if(['messaging/registration-token-not-registered','messaging/invalid-registration-token'].includes(error.code))await register(uid,{token:current.token},true);}
   }
   await event.update({pushState:failed?'failed_or_partial':'accepted_by_fcm',pushAccepted:accepted,pushFailed:failed});
  }catch(_){await event.update({pushState:'failed'});}
 }
 return {register,inbox,read,dispatch};
}
module.exports={createWorkoutNotifications};
