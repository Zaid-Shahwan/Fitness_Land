const { getAccess } = require('./access');
const { dateOf } = require('./activation');
const { planTitlesAr } = require('./workout-library');

const gymDate = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'Asia/Amman', year: 'numeric', month: '2-digit', day: '2-digit',
});

function label(value) {
  return typeof value === 'string' ? value.trim().slice(0, 200) : '';
}

async function getMemberHome(db, token, now = new Date()) {
  const access = await getAccess(db, token);
  if (!access.allowed || access.role !== 'member') return null;

  const owner = db.collection('users').doc(token.uid);
  const [day, sessions, notices] = await Promise.all([
    owner.collection('workoutDays').doc(gymDate.format(now)).get(),
    owner.collection('workoutSessions').orderBy('completedAt', 'desc').limit(5).get(),
    db.collection('publishedAnnouncements').where('publishedAt', '<=', now)
      .orderBy('publishedAt', 'desc').limit(20).get(),
  ]);
  const data = day.data();
  let workout = null;
  if (label(data?.title)) {
    const total = Number.isSafeInteger(data.totalExercises) ? Math.max(0, data.totalExercises) : 0;
    const completed = Number.isSafeInteger(data.completedExercises) ? data.completedExercises : 0;
    workout = { title: label(data.title), total, completed: Math.min(total, Math.max(0, completed)) };
    if (Object.hasOwn(planTitlesAr, data.plan)) workout.titleAr = planTitlesAr[data.plan];
  }
  const activity = sessions.docs.map(doc => {
    const item = doc.data();
    return { title: label(item.title), date: dateOf(item.completedAt)?.toISOString(),
      ...(Object.hasOwn(planTitlesAr, item.plan) ? { titleAr: planTitlesAr[item.plan] } : {}) };
  }).filter(item => item.title && item.date);
  const announcements = notices.docs.map(doc => doc.data())
    .filter(item => !item.expiresAt || dateOf(item.expiresAt) > now)
    .map(item => ({ title: label(item.title), titleAr: label(item.titleAr) }))
    .filter(item => item.title || item.titleAr).slice(0, 3);
  return { workout, activity, announcements };
}

module.exports = { getMemberHome, gymDate };
