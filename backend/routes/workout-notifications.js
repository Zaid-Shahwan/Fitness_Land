const express=require('express');
const {createVerifiedMiddleware}=require('../services/access');
const {activeMember}=require('../middleware/active-member');
module.exports=({db,auth})=>{
 const router=express.Router(),service=require('../services/training/workout-notifications').createWorkoutNotifications({db});
 router.use(createVerifiedMiddleware(auth),activeMember(db));
 const run=fn=>async(req,res)=>{try{res.json(await fn(req));}catch(e){res.status(e.status||503).json({error:e.code||'service_unavailable'});}};
 router.get('/',run(req=>service.inbox(req.user.uid,req.query)));
 router.post('/read',run(req=>service.read(req.user.uid,req.body.id)));
 router.post('/device',run(req=>service.register(req.user.uid,req.body)));
 router.post('/device/remove',run(req=>service.register(req.user.uid,req.body,true)));
 return router;
};
