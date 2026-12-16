const test=require('node:test'),assert=require('node:assert/strict');
const memory=require('./helpers/training-memory');
const {createWorkoutNotifications}=require('../services/training/workout-notifications');
test('device ownership switches safely and old owner cannot remove new binding',async()=>{
 const f=memory(),service=createWorkoutNotifications(f),token='synthetic-token-1234567890';
 await service.register('one',{token});await service.register('two',{token});await service.register('one',{token},true);
 assert.equal([...f.records.values()][0].uid,'two');await service.register('two',{token},true);assert.equal(f.records.size,0);
});
test('push retry is claimed once; only intended account tokens receive it; inbox survives failure',async()=>{
 const f=memory();let sent=0;
 const service=createWorkoutNotifications({...f,messaging:{send:async m=>{sent++;assert.equal(m.data.ownerUid,'one');assert.equal(m.token,'synthetic-token-1111111111');throw Error('offline');}}});
 await service.register('one',{token:'synthetic-token-1111111111'});await service.register('two',{token:'synthetic-token-2222222222'});
 f.records.set('users/one/notifications/workout-plan',{kind:'workout_assigned',programId:'plan',createdAt:new Date(),readAt:null,pushState:'pending'});
 await Promise.all([service.dispatch('one','plan'),service.dispatch('one','plan')]);assert.equal(sent,1);
 assert.equal((await service.inbox('one')).unread,1);assert.equal((await service.inbox('two')).items.length,0);
 await assert.rejects(service.read('two','workout-plan'),{code:'notice_not_found'});
 await service.read('one','workout-plan');await service.read('one','workout-plan');assert.equal((await service.inbox('one')).unread,0);
 assert.equal(f.records.get('users/one/notifications/workout-plan').pushState,'failed_or_partial');
});
test('FCM acceptance is not called device delivery',async()=>{
 const f=memory(),service=createWorkoutNotifications({...f,messaging:{send:async()=> 'provider-message-id'}});
 await service.register('one',{token:'synthetic-token-1111111111',locale:'ar'});f.records.set('users/one/notifications/workout-plan',{kind:'workout_assigned',programId:'plan',pushState:'pending'});
 await service.dispatch('one','plan');const event=f.records.get('users/one/notifications/workout-plan');assert.equal(event.pushState,'accepted_by_fcm');assert.equal(event.delivered,undefined);
});
