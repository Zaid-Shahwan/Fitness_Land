const express=require('express');
const {createVerifiedMiddleware}=require('../services/access');
const {activeMember}=require('../middleware/active-member');
const {createSessions}=require('../services/training/sessions');
module.exports=({db,auth})=>{
 const router=express.Router(),service=createSessions({db});
 router.use(createVerifiedMiddleware(auth),activeMember(db));
 const run=fn=>async(req,res)=>{try{res.json(await fn(req));}catch(e){res.status(e.status||503).json({error:e.status?e.code:'service_unavailable'});}};
 router.get('/current',run(req=>service.current(req.user.uid)));
 router.post('/start',run(req=>service.start(req.user.uid,req.body)));
 router.post('/:id/save',run(req=>service.save(req.user.uid,req.params.id,req.body)));
 router.get('/history',run(req=>service.history(req.user.uid,req.query)));
 return router;
};
