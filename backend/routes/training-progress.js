const express=require('express');
const {createVerifiedMiddleware}=require('../services/access');
const {activeMember}=require('../middleware/active-member');
module.exports=({db,auth})=>{
 const router=express.Router(),service=require('../services/training/progress').createTrainingProgress({db});
 router.use(createVerifiedMiddleware(auth),activeMember(db));
 const run=fn=>async(req,res)=>{try{res.json(await fn(req));}catch(e){res.status(e.status||503).json({error:e.status?e.code || e.message:'service_unavailable'});}};
 router.get('/summary',run(req=>service.summary(req.user.uid)));
 router.get('/records',run(req=>service.records(req.user.uid,req.query)));
 router.get('/strength',run(req=>service.strength(req.user.uid,req.query)));
 router.get('/weight',run(req=>service.measurements(req.user.uid,req.query)));
 router.post('/weight',run(req=>service.weight(req.user.uid,req.body)));
 return router;
};
