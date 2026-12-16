'use strict';
const {gymDate}=require('../member-home');
const {createAssignments,status}=require('./assignments');
const {fail}=require('./sessions');
const DAY=86400000;
const keyDate=ms=>new Date(ms).toISOString().slice(0,10);
function range(query={},now=new Date()){
 const end=gymDate.format(now),days=query.range || '30';if(!['7','30','90','all'].includes(days))fail('invalid_range');
 return {start:days==='all'?'1900-01-01':keyDate(+new Date(end)-(+days-1)*DAY),end};
}
function calendar(program,activity,today){
 if(!program)return {weekly:[],consistency:null,streak:0,scheduled:0,completedDates:0,elapsedDays:0,remainingDays:0,status:'unassigned'};
 const first=+new Date(program.startDate),last=first+program.durationWeeks*7*DAY,now=+new Date(today);
 const byDay=new Map(activity.map(a=>[a.date,a.programs?.[program.id] || {full:0,partial:0,finished:0}]));
 function state(date){const stamp=+new Date(date);if(stamp<first||stamp>=last)return 'outside';const d=program.snapshot.days.find(d=>d.day===Math.floor((stamp-first)/DAY)%7+1);const a=byDay.get(date);if(a?.full>0)return 'completed';if(a?.partial>0)return 'partial';if(d?.kind!=='training')return 'rest';return date<today?'missed':'upcoming';}
 let scheduled=0,due=0,completedDates=0,streak=0;
 for(let stamp=first;stamp<last;stamp+=DAY){const date=keyDate(stamp),d=program.snapshot.days.find(d=>d.day===Math.floor((stamp-first)/DAY)%7+1);if(d?.kind!=='training')continue;scheduled++;if(stamp>now)continue;const v=state(date);if(stamp<now||v==='completed'||v==='partial'){due++;if(v==='completed'){completedDates++;streak++;}else{streak=0;}}}
 const weekday=(new Date(today).getUTCDay()+6)%7,week=now-weekday*DAY;
 return {weekly:Array.from({length:7},(_,i)=>{const date=keyDate(week+i*DAY);return {date,state:state(date)};}),consistency:due?Math.round(completedDates/due*100):null,streak,scheduled,completedDates,elapsedDays:Math.max(0,Math.min(program.durationWeeks*7,Math.floor((now-first)/DAY)+1)),remainingDays:Math.max(0,Math.ceil((last-now)/DAY)),status:status(program,new Date(today+'T12:00:00+03:00'))};
}
function createTrainingProgress({db}){
 const owner=uid=>db.collection('users').doc(uid);
 async function summary(uid,now=new Date()){
  const assigned=await createAssignments({db}).read(uid);const program=assigned.program;
  const [count,stats,records,activity]=await Promise.all([
   owner(uid).collection('workoutSessions').count().get(),owner(uid).collection('trainingStats').doc('overview').get(),owner(uid).collection('trainingRecords').orderBy('lastDate','desc').limit(51).get(),
   program?owner(uid).collection('trainingActivity').where('date','>=',program.startDate).where('date','<=',gymDate.format(now)).orderBy('date').limit(85).get():Promise.resolve({docs:[]})]);
  return {programFinished:activity.docs.reduce((n,d)=>n+(d.data().programs?.[program?.id]?.finished||0),0),today:gymDate.format(now),finished:count.data().count,personalRecordCount:stats.data()?.personalRecords || 0,records:records.docs.slice(0,50).map(d=>({...d.data(),key:d.id})),recordsCursor:records.docs.length>50?records.docs[49].id:null,program,calendar:calendar(program,activity.docs.map(d=>d.data()),gymDate.format(now))};
 }
 async function records(uid,{cursor}={}){
  let q=owner(uid).collection('trainingRecords').orderBy('lastDate','desc');
  if(cursor){if(!/^[a-f0-9]{64}$/.test(cursor))fail('invalid_cursor');const doc=await owner(uid).collection('trainingRecords').doc(cursor).get();if(!doc.exists)fail('invalid_cursor');q=q.startAfter(doc);}
  const page=await q.limit(51).get();return {items:page.docs.slice(0,50).map(d=>({...d.data(),key:d.id})),cursor:page.docs.length>50?page.docs[49].id:null};
 }
 async function strength(uid,query,now=new Date()){
  if(!/^[a-f0-9]{64}$/.test(query.key||''))fail('invalid_exercise');const {start,end}=range(query,now);
  const collection=owner(uid).collection('trainingRecords').doc(query.key).collection('days');
  let q=collection.where('date','>=',start).where('date','<=',end).orderBy('date','desc');
  if(query.cursor){if(!/^\d{4}-\d{2}-\d{2}$/.test(query.cursor))fail('invalid_cursor');const c=await collection.doc(query.cursor).get();if(!c.exists)fail('invalid_cursor');q=q.startAfter(c);}
  const page=await q.limit(201).get();return {items:page.docs.slice(0,200).map(d=>d.data()),cursor:page.docs.length>200?page.docs[199].id:null};
 }
 async function measurements(uid,query={},now=new Date()){
  if(query.date){require('../../routes/progress').validDate(query.date,gymDate.format(now));const d=(await owner(uid).collection('measurements').doc(query.date).get()).data();return {measurement:{date:query.date,weightKg:d?.data?.weightKg??null,version:d?.version||0}};}
  const {start,end}=range(query,now);let q=owner(uid).collection('measurements').orderBy(require('firebase-admin/firestore').FieldPath.documentId()).startAt(start).endAt(end);
  if(query.cursor){if(!/^\d{4}-\d{2}-\d{2}$/.test(query.cursor)||query.cursor<start||query.cursor>end)fail('invalid_cursor');q=q.startAfter(query.cursor);}
  const page=await q.limit(201).get();return {items:page.docs.slice(0,200).filter(d=>Number.isFinite(d.data().data?.weightKg)).map(d=>({date:d.id,weightKg:d.data().data.weightKg,version:d.data().version})),cursor:page.docs.length>200?page.docs[199].id:null};
 }
 async function weight(uid,input,now=new Date()){
  const {date,weightKg,version}=input||{};require('../../routes/progress').validDate(date,gymDate.format(now));
  if(!Number.isInteger(version)||version<0||(weightKg!==null&&(!Number.isFinite(weightKg)||weightKg<=0||weightKg>1000)))fail('invalid_weight');
  const ref=owner(uid).collection('measurements').doc(date);
  return db.runTransaction(async tx=>{const previous=(await tx.get(ref)).data();if((previous?.version||0)!==version){if(previous?.version===version+1&&(previous?.data?.weightKg ?? null)===weightKg)return {version:previous.version};fail('measurement_changed',409);}
   const data={...(previous?.data||{})};if(weightKg===null)delete data.weightKg;else data.weightKg=weightKg;
   tx.set(ref,{data,version:version+1});return {version:version+1};});
 }
 return {summary,records,strength,measurements,weight};
}
module.exports={createTrainingProgress,calendar,range};
