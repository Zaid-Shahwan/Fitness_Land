const express = require('express');
const trainer = require('../middleware/trainer');
const {createLibrary, muscles, equipmentTypes, randomUUID} = require('../services/training/library');
module.exports = function createTrainingRouter({db,auth,messaging}) {
  const router=express.Router(), service=createLibrary({db});
  router.use(trainer({db,auth}));
  router.use((req,res,next)=>{res.set('Cache-Control','no-store');next();});
  const run=fn=>async(req,res)=>{try {res.json(await fn(req));}catch(e){res.status(e.status || 503).json({error:e.code || 'service_unavailable',...(e.status===422 ? {details:e.details}: {})});}};
  const assignments=require('../services/training/assignments').createAssignments({db});
  router.post('/workflow/assign',run(async req=>{
    const result=await assignments.assign(req.body,req.user.uid);
    try { await require('../services/training/workout-notifications').createWorkoutNotifications({db,messaging}).dispatch(req.body.memberUid,result.id); } catch (_) { /* Assignment and inbox event are already durable. */ }
    return result;
  }));
  const coaching=require('../services/training/coaching').createCoaching({db});
  router.get('/workflow/dashboard',run(req=>coaching.dashboard(req.user.uid)));
  router.get('/workflow/members',run(req=>coaching.members(req.query)));
  const progress=require('../services/training/progress').createTrainingProgress({db});
  const sessions=require('../services/training/sessions').createSessions({db});
  async function eligible(uid){
    if(!require('../services/training/coaching').validId(uid))throw Object.assign(new Error(),{code:'member_not_found',status:404});
    const p=(await db.collection('users').doc(uid).get()).data();
    const m=p?.memberId?(await db.collection('members').doc(p.memberId).get()).data():null;
    if(p?.role!=='member'||p.isActive!==true||m?.uid!==uid||!['active','expired'].includes(m?.status))throw Object.assign(new Error(),{code:'member_not_found',status:404});
  }
  router.get('/workflow/members/:uid/progress',run(async req=>{await eligible(req.params.uid);return progress.summary(req.params.uid);}));
  router.get('/workflow/members/:uid/history',run(async req=>{await eligible(req.params.uid);const page=await sessions.history(req.params.uid,req.query);return {...page,items:page.items.map(value=>Object.fromEntries(['id','trackingVersion','programId','programRevision','programTitle','day','date','startedAt','completedAt','endedAt','durationSeconds','status','prescription','actual','summary','personalRecords','logs'].filter(k=>value[k]!==undefined).map(k=>[k,value[k]])))};}));
  router.get('/options',run(async()=>({muscles:require('../services/training/eligibility').categories,equipmentTypes})));
  router.get('/:kind',run(req=>service.list(req.params.kind,req.query)));
  router.get('/:kind/:id',run(req=>service.get(req.params.kind,req.params.id)));
  router.get('/:kind/:id/revisions',run(req=>service.revisions(req.params.kind,req.params.id)));
  router.get('/:kind/:id/revisions/:revision',run(req=>service.revision(req.params.kind,req.params.id,req.params.revision)));
  router.post('/:kind',run(req=>service.save(req.params.kind,`custom-${randomUUID()}`,req.body,req.user.uid)));
  router.put('/:kind/:id',run(req=>service.save(req.params.kind,req.params.id,req.body,req.user.uid)));
  return router;
};
