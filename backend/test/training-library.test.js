const test=require('node:test'), assert=require('node:assert/strict'), express=require('express');
const {createLibrary,bases,validateExercise}=require('../services/training/library');
const createRouter=require('../routes/training');
function fixture(){
 const records=new Map(); let queue=Promise.resolve();let reads=0;
 const snap=(path)=>({id:path.split('/').at(-1),exists:records.has(path),data:()=>structuredClone(records.get(path))});
 const doc=path=>({path,id:path.split('/').at(-1),get:async()=>{reads++;return snap(path);},collection:name=>collection(path+'/'+name)});
 function collection(path){let filters=[],count=50,cursor='',order=null;return {
  doc:id=>doc(path+'/'+id),where(k,op,v){filters.push([k,v]);return this;},orderBy(k,d){order=[k,d];return this;},limit(n){count=n;return this;},startAfter(v){cursor=v;return this;},
  async get(){let entries=[...records].filter(([k,v])=>k.startsWith(path+'/')&&k.split('/').length===path.split('/').length+1&&k.split('/').at(-1)>cursor&&filters.every(([f,x])=>v[f]===x));entries.sort(([a,x],[b,y])=>order?.[0]==='revision'?(y.revision-x.revision):a.localeCompare(b));reads+=Math.min(entries.length,count);return {docs:entries.slice(0,count).map(([k])=>snap(k))};}
 };}
 const db={collection,getAll:async(...refs)=>Promise.all(refs.map(r=>r.get())),runTransaction(fn){const next=queue.then(async()=>{const writes=[];const result=await fn({get:r=>r.get(),set:(r,v)=>writes.push(()=>records.set(r.path,structuredClone(v))),create:(r,v)=>{if(records.has(r.path))throw Error('exists');writes.push(()=>records.set(r.path,structuredClone(v)));},delete:r=>writes.push(()=>records.delete(r.path))});writes.forEach(w=>w());return result;});queue=next.catch(()=>{});return next;}};
 const auth={verifyIdToken:async(uid,revoked)=>{assert.equal(revoked,true);if(uid==='revoked')throw Error('revoked');return {uid,email_verified:uid!=='unverified'};},getUser:async(uid)=>({emailVerified:uid!=='unverified',disabled:uid==='disabled'})};
 for(const role of ['trainer','member','admin','unverified','disabled'])records.set('users/'+role,{role:['unverified','disabled'].includes(role)?'trainer':role,isActive:true,setupComplete:true});
 return {db,auth,records,service:createLibrary({db}),reads:()=>reads};
}
function exercise(name='Unique movement'){const e=structuredClone(bases.exercises.get('curl'));delete e.id;delete e.revision;delete e.legacy;delete e.illustration;delete e.contentNote;return {...e,name:{en:name,ar:name+' عربي'},expectedRevision:0};}
function template(t){const fields=['name','durationWeeks','split','days','reviewFlags','guidance'];return Object.fromEntries(fields.filter(k=>Object.hasOwn(t,k)).map(k=>[k,structuredClone(t[k])]));}
test('expanded catalog preserves all 30 IDs, 37 equipment IDs, 123 source rows and tracking metadata',()=>{
 const old=require('../data/training/exercise-catalog.v1.json');
 assert.equal(bases.exercises.size,96);assert.equal(bases.equipment.size,37);
 for(const e of old.exercises){const current=bases.exercises.get(e.id);assert.deepEqual(current.name,e.name);assert.deepEqual(current.tracking,e.tracking);}
 for(const e of bases.exercises.values())assert.deepEqual(validateExercise(e),[]);
 assert.equal([...bases.templates.values()].filter(t=>t.id!=='gym-plan-default').flatMap(t=>t.days.flatMap(d=>d.entries)).length,123);
 assert.ok(bases.exercises.get('bridge').reviewFlags.includes('legacy-id-name-mapping-review'));
});
test('bounded catalog pagination, search and lightweight template summaries',async()=>{
 const f=fixture();const first=await f.service.list('exercises');assert.equal(first.items.length,50);assert.ok(f.reads()<=87);
 const second=await f.service.list('exercises',{cursor:first.nextCursor});assert.equal(second.items.length,6);
 assert.equal(second.nextCursor,null);
 const end=await f.service.list('exercises',{cursor:'custom:'});assert.equal(end.nextCursor,null);assert.equal(end.items.length,0);
 const found=await f.service.list('exercises',{q:'ضغط',muscle:'chest'});assert.ok(found.items.length);
 const t=(await f.service.list('templates')).items.find(t=>t.id==='gym-plan-default');assert.equal(t.exercises,25);assert.equal(t.trainingDays,5);assert.equal(t.restDays,2);assert.equal(t.days,undefined);
 await assert.rejects(f.service.list('exercises',{cursor:'garbage'}),{code:'invalid_cursor'});
});
test('free-text creation and renaming cannot bypass sources; revisions preserve history',async()=>{
 const f=fixture(); const results=await Promise.allSettled([f.service.save('exercises','custom-one',exercise(),'trainer'),f.service.save('exercises','custom-two',exercise(),'trainer')]);
 assert.ok(results.every(r=>r.status==='rejected' && r.reason.code==='source_exercise_creation_forbidden'));
 const e=await f.service.save('exercises','curl',{active:false,expectedRevision:1},'trainer');assert.equal(e.revision,2);
 assert.equal((await f.service.revision('exercises','curl','1')).active,true);
 await assert.rejects(f.service.save('exercises','curl',{active:true,expectedRevision:1},'trainer'),{code:'revision_conflict'});
 await assert.rejects(f.service.save('exercises','deadlift',{name:{en:'Unrelated',ar:'غير مرتبط'},expectedRevision:1},'trainer'),{code:'source_identity_read_only'});
 await assert.rejects(f.service.save('exercises','custom-four',{...exercise('Other'),role:'admin'},'trainer'),{code:'unsupported_field'});
});
test('source schedules remain intact, unresolved templates cannot publish, reviewed templates can',async()=>{
 const f=fixture(), source=structuredClone(bases.templates.get('arabic-month-2'));
 const saved=await f.service.save('templates','arabic-month-2',{...template(source),expectedRevision:1},'trainer');assert.equal(saved.revision,2);
 assert.deepEqual(bases.templates.get('arabic-month-2'),source);
 await assert.rejects(f.service.save('templates','arabic-month-2',{...template(saved),expectedRevision:2,publish:true},'trainer'),{code:'validation_failed'});
 const official=structuredClone(bases.templates.get('gym-plan-default'));
 await assert.rejects(f.service.save('templates','gym-plan-default',{...template(official),expectedRevision:1,publish:true},'trainer'),{code:'official_template_read_only'});
 await assert.rejects(f.service.save('templates','custom-plan',{duplicateOf:'gym-plan-default',expectedRevision:0},'trainer'),{code:'exercise_not_trainer_eligible'});
 const customized=structuredClone(official); for(const d of customized.days) for(const e of d.entries){e.exerciseOptions=['deadlift'];e.selectedExerciseId='deadlift';}
 const published=await f.service.save('templates','custom-reviewed',{...template(customized),expectedRevision:0,publish:true},'trainer');
 assert.equal(published.publicationStatus,'published');assert.equal(published.days.flatMap(d=>d.entries).length,25);
 assert.deepEqual(published.guidance,official.guidance);assert.equal(published.durationWeeks,8);
 const duplicate=await f.service.save('templates','custom-copy',{duplicateOf:'custom-reviewed',expectedRevision:0},'trainer');assert.equal(duplicate.publicationStatus,'draft');
 assert.equal((await f.service.revisions('templates','custom-reviewed')).items.length,1);
});
test('equipment review requires real catalog references; identifiers are never weights',async()=>{
 const f=fixture();await assert.rejects(f.service.save('equipment','999',{expectedRevision:0},'trainer'),{code:'unknown_equipment'});
 await assert.rejects(f.service.save('equipment','1',{expectedRevision:1,status:'verified',label:{en:'Pulldown',ar:'سحب'},reviewNote:'Checked',exerciseIds:['missing']},'trainer'),{code:'source_equipment_mismatch'});
 const e=await f.service.save('equipment','1',{expectedRevision:1,status:'verified',label:{en:'Pulldown',ar:'سحب'},reviewNote:'Checked against the machine label',exerciseIds:['wide-lat-pulldown']},'trainer');assert.equal(e.id,'1');assert.ok(e.sourceLocations.length);
 const x=await f.service.save('exercises','wide-lat-pulldown',{expectedRevision:1,equipmentIds:['1']},'trainer');assert.deepEqual(x.equipmentIds,['1']);assert.equal(x.targetWeightKg,undefined);
});
test('every Phase 3 endpoint rechecks current trainer authorization; no assignment or deletion endpoints',async t=>{
 const f=fixture(),app=express();app.use(express.json());app.use('/training',createRouter(f));
 const server=await new Promise(resolve=>{const s=app.listen(0,'127.0.0.1',()=>resolve(s));});t.after(()=>new Promise(resolve=>server.close(resolve)));
 const request=(uid,path,method='GET',body)=>fetch(`http://127.0.0.1:${server.address().port}/training/${path}`,{method,headers:{authorization:'Bearer '+uid,'content-type':'application/json'},body:body?JSON.stringify(body):undefined});
 for(const uid of ['member','admin','unverified','disabled'])for(const [path,method,body] of [['exercises','GET'],['templates/gym-plan-default','GET'],['equipment','GET'],['exercises','POST',exercise()]])assert.equal((await request(uid,path,method,body)).status,403);
 assert.equal((await request('trainer','exercises')).status,200);
 assert.equal((await request('trainer','exercises/curl','DELETE')).status,404);
 f.records.get('users/trainer').isActive=false;assert.equal((await request('trainer','exercises')).status,403);
 assert.equal((await request('revoked','exercises')).status,401);
});

test('eligibility manifest preserves exact rows, excludes default-only and legacy custom records',async()=>{
 const {associations,allowedEquipment}=require('../services/training/eligibility');
 const manifest=require('../data/training/trainer-eligibility.v1.json');
 const source=require('../data/training/arabic-template-drafts.v1.json');
 assert.equal(associations.size,56);assert.equal(manifest.associations.length,94);
 assert.equal(manifest.associations.flatMap(a=>a.sourceAssociations).length,123);
 for(const a of manifest.associations)for(const loc of a.sourceAssociations){
  const row=source.templates.find(t=>t.id===loc.sourceId).days.flatMap(d=>d.entries).find(e=>e.occurrenceId===loc.occurrenceId);
  assert.equal(a.sourceLabel,row.sourceLabel);assert.equal(a.sourceCategory,row.sourceNote);assert.deepEqual(loc.equipmentIds,row.equipmentIds);
 }
 const f=fixture();f.records.set('trainingExercises/custom-old',{...bases.exercises.get('deadlift'),id:'custom-old',custom:true});
 const first=await f.service.list('exercises');const second=await f.service.list('exercises',{cursor:first.nextCursor});
 const all=[...first.items,...second.items]; assert.equal(all.length,56);assert.ok(all.every(e=>e.trainerEligible));
 assert.ok(!all.some(e=>['romanian-deadlift','burpee','custom-old'].includes(e.id)));
 assert.equal((await f.service.get('exercises','deadlift')).name.ar,'رفعة ميتة Dead lift');
 assert.equal((await f.service.get('exercises','romanian-deadlift')).trainerEligible,false);
 assert.deepEqual((await f.service.get('exercises','deadlift')).equipmentOptions,[]);
 assert.deepEqual(allowedEquipment('deadlift'),['46']);
 await assert.rejects(f.service.save('equipment','46',{expectedRevision:1,status:'verified',label:{en:'Wrong',ar:'خطأ'},reviewNote:'Test',exerciseIds:['burpee']},'trainer'),{code:'source_equipment_mismatch'});
 await f.service.save('equipment','46',{expectedRevision:1,status:'verified',label:{en:'Bar',ar:'بار'},reviewNote:'Reviewed source and equipment',exerciseIds:['deadlift']},'trainer');
 assert.deepEqual((await f.service.get('exercises','deadlift')).equipmentOptions,['46']);
 const t=structuredClone(bases.templates.get('arabic-month-2'));t.days[0].entries[0].exerciseOptions=['burpee'];
 await assert.rejects(f.service.save('templates','custom-bypass',{...template(t),expectedRevision:0},'trainer'),{code:'exercise_not_trainer_eligible'});
});

test('all original source image assets are byte-identical to the source manifest',()=>{
 const {readFileSync}=require('node:fs'),{createHash}=require('node:crypto'),path=require('node:path');
 for(const source of require('../data/training/sources.v1.json').sources){
  const name=source.language==='en'?'gym-plan-original':source.id;
  const bytes=readFileSync(path.join(__dirname,'../../assets/workouts',name+'.jpg'));
  assert.equal(createHash('sha256').update(bytes).digest('hex'),source.sha256);
 }
});
