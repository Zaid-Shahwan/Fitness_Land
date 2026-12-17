const test=require('node:test'),assert=require('node:assert/strict');
const memory=require('./helpers/training-memory');
const {createCoaching}=require('../services/training/coaching');
test('member search is bounded, searches names/numbers and exposes no credentials or payments',async()=>{
 const {db,records}=memory();
 for(let i=0;i<55;i++){const id=`FL${String(i).padStart(3,'0')}`;records.set('members/'+id,{uid:`u${i}`,fullName:`Member ${i}`,status:'active',payment:999,password:'secret'});records.set('users/u'+i,{role:'member',isActive:true,memberId:id});}
 records.set('users/u1',{role:'admin',isActive:true,memberId:'FL001'});
 const service=createCoaching({db});const page=await service.members({q:'Member'});
 assert.equal(page.items.length,49);assert.equal(page.nextCursor,'FL049');assert.deepEqual(Object.keys(page.items[0]).sort(),['activeProgramId','fullName','membershipNumber','uid']);
 assert.equal((await service.members({q:'FL054',cursor:page.nextCursor})).items.length,1);
 assert.equal((await service.members({q:'Member 1'})).items.some(x=>x.uid==='u1'),false);
 await assert.rejects(service.members({cursor:'../secret'}));
});
test('dashboard uses real counts and distinguishes programs awaiting review',async()=>{
 const {db,records}=memory();const now=new Date('2026-12-01');
 records.set('users/one',{role:'member',isActive:true,activeProgramEnd:new Date('2027-01-01')});
 records.set('users/two',{role:'member',isActive:true});
 records.set('assignedPrograms/a',{trainerUid:'coach',superseded:false,startDate:'2026-12-01',endAt:new Date('2027-01-01'),assignedAt:now,title:{en:'Plan'},memberName:'Member'});
 const result=await createCoaching({db}).dashboard('coach',now);
 assert.equal(result.members,2);assert.equal(result.awaiting,1);assert.equal(result.active,1);assert.equal(result.completed,0);assert.equal(result.activity.length,1);
});
