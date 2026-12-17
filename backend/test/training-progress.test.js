const test=require('node:test'),assert=require('node:assert/strict');
const {calendar,range,createTrainingProgress}=require('../services/training/progress');
const memory=require('./helpers/training-memory');
test('consistency excludes rest/future days and partial is distinct from full',()=>{
 const program={id:'p',startDate:'2026-11-30',durationWeeks:1,endAt:new Date('2026-12-07'),snapshot:{days:Array.from({length:7},(_,i)=>({day:i+1,kind:[0,2,4].includes(i)?'training':'rest'}))}};
 const activity=[{date:'2026-11-30',programs:{p:{full:1,finished:1}}}];
 let v=calendar(program,activity,'2026-12-02');assert.equal(v.consistency,100);assert.equal(v.streak,1);assert.equal(v.weekly[1].state,'rest');assert.equal(v.weekly[2].state,'upcoming');assert.equal(v.weekly[4].state,'upcoming');
 activity.push({date:'2026-12-02',programs:{p:{partial:1,finished:1}}});v=calendar(program,activity,'2026-12-03');assert.equal(v.consistency,50);assert.equal(v.streak,0);assert.equal(v.weekly[2].state,'partial');
 assert.equal(calendar(null,[], '2026-12-02').consistency,null);
});
test('date options never invent missing points',()=>{assert.equal(range({range:'7'},new Date('2026-12-02T12:00:00Z')).start,'2026-11-26');assert.equal(range({range:'all'}).start,'1900-01-01');assert.throws(()=>range({range:'365'}));});
test('private decimal weight supports safe edit, deletion and idempotent retry',async()=>{
 const f=memory(),service=createTrainingProgress(f),now=new Date('2026-12-02T12:00:00Z');
 await service.weight('m',{date:'2026-12-01',weightKg:72.5,version:0},now);
 await service.weight('m',{date:'2026-12-01',weightKg:72.5,version:0},now);
 await assert.rejects(service.weight('m',{date:'2026-12-01',weightKg:71,version:0},now),{code:'measurement_changed'});
 await service.weight('m',{date:'2026-12-01',weightKg:null,version:1},now);
 assert.equal(f.records.get('users/m/measurements/2026-12-01').data.weightKg,undefined);
 assert.equal(f.records.has('users/other/measurements/2026-12-01'),false);
 await assert.rejects(service.weight('m',{date:'2026-12-01',weightKg:-2,version:2},now));
});
