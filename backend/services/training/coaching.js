'use strict';
const {FieldPath} = require('firebase-admin/firestore');
const fail = (code, status = 400) => { throw Object.assign(new Error(code), {code,status}); };
const validId = id => typeof id === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(id);
function createCoaching({db}) {
  async function members({q = '', cursor} = {}) {
    if (typeof q !== 'string' || q.length > 100 || (cursor && !validId(cursor))) fail('invalid_search');
    let query = db.collection('members').orderBy(FieldPath.documentId()).limit(50);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    const eligible = page.docs.filter(d => d.data().uid && ['active','expired'].includes(d.data().status));
    const profiles = eligible.length ? await db.getAll(...eligible.map(d => db.collection('users').doc(d.data().uid))) : [];
    const text = q.normalize('NFKC').trim().toLowerCase();
    const items = eligible.flatMap((d,i) => {
      const m=d.data(), p=profiles[i].data();
      if (p?.role !== 'member' || p.isActive !== true || p.memberId !== d.id ||
        !`${m.fullName} ${d.id}`.normalize('NFKC').toLowerCase().includes(text)) return [];
      return [{uid:m.uid,membershipNumber:d.id,fullName:m.fullName || '',activeProgramId:p.activeProgramId || null}];
    });
    return {items,nextCursor:page.docs.length === 50 ? page.docs.at(-1).id : null};
  }
  async function dashboard(trainerUid, now = new Date()) {
    const today=new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Amman',year:'numeric',month:'2-digit',day:'2-digit'}).format(now);
    const users = db.collection('users').where('role','==','member').where('isActive','==',true);
    const own = db.collection('assignedPrograms').where('trainerUid','==',trainerUid);
    const count = async q => (await q.count().get()).data().count;
    const [members, covered, active, completed, recent] = await Promise.all([
      count(users), count(users.where('activeProgramEnd','>',now)),
      count(own.where('superseded','==',false).where('startDate','<=',today).where('endAt','>',now).orderBy('startDate').orderBy('endAt')),
      count(own.where('superseded','==',false).where('endAt','<=',now)),
      own.orderBy('assignedAt','desc').limit(8).get(),
    ]);
    return {members,active,awaiting:Math.max(0,members-covered),completed,
      activity:recent.docs.map(d => ({id:d.id,memberName:d.data().memberName,title:d.data().title,assignedAt:d.data().assignedAt?.toDate?.().toISOString() || d.data().assignedAt}))};
  }
  return {members,dashboard};
}
module.exports = {createCoaching,fail,validId};
