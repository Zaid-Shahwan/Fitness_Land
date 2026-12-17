'use strict';

const { createHash } = require('node:crypto');
const { FieldPath } = require('firebase-admin/firestore');

const fail = (code, status = 400) => { throw Object.assign(new Error(code), { code, status }); };
const validId = id => typeof id === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(id);
const validEventId = value => (typeof value === 'string' && /^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$/.test(value)) ? value : null;

const ROLE_CATEGORIES = Object.freeze({
  member: Object.freeze(['all', 'workouts', 'membership', 'announcements', 'security']),
  trainer: Object.freeze(['all', 'workouts', 'members', 'announcements', 'security', 'system']),
  admin: Object.freeze(['all', 'members', 'trainers', 'membership', 'announcements', 'security', 'system'])
});

const hasRole = role => typeof role === 'string' && Object.prototype.hasOwnProperty.call(ROLE_CATEGORIES, role);
const categoriesFor = role => hasRole(role) ? ROLE_CATEGORIES[role] : null;

const KIND_REGISTRY = new Map();
const KINDS_BY_ROLE = new Map();

function registerKind(role, kind, category, preference, defaults) {
  const entry = Object.freeze({
    category,
    preference,
    defaults: Object.freeze({
      title: defaults.title || '',
      titleAr: defaults.titleAr || '',
      body: defaults.body || '',
      bodyAr: defaults.bodyAr || ''
    })
  });
  KIND_REGISTRY.set(`${role}\0${kind}`, entry);
  if (!KINDS_BY_ROLE.has(role)) KINDS_BY_ROLE.set(role, []);
  KINDS_BY_ROLE.get(role).push(kind);
}

registerKind('member', 'workout_assigned', 'workouts', null, {
  title: 'Your workout plan is ready!',
  titleAr: 'جدول تمارينك جاهز!',
  body: 'Your trainer has assigned a new workout program. Open Workouts to view your plan.',
  bodyAr: 'قام مدربك بإعداد جدول تمارين جديد لك. افتح قسم التمارين للاطلاع عليه.'
});
registerKind('member', 'workout_replaced', 'workouts', null, {
  title: 'Your workout plan has been updated.',
  titleAr: 'تم تحديث جدول تمارينك.',
  body: 'Your trainer updated your assigned workout program.',
  bodyAr: 'قام مدربك بتحديث جدول التمارين الخاص بك.'
});
registerKind('member', 'expiry_7_days', 'membership', 'reminders', {
  title: 'Membership expires in 7 days.',
  titleAr: 'ينتهي الاشتراك خلال 7 أيام.'
});
registerKind('member', 'expiry_3_days', 'membership', 'reminders', {
  title: 'Membership expires in 3 days.',
  titleAr: 'ينتهي الاشتراك خلال 3 أيام.'
});
registerKind('member', 'expiry_1_day', 'membership', 'reminders', {
  title: 'Membership expires in 1 day.',
  titleAr: 'ينتهي الاشتراك خلال يوم واحد.'
});
registerKind('member', 'expired', 'membership', 'reminders', {
  title: 'Membership expired.',
  titleAr: 'انتهى الاشتراك.'
});
registerKind('member', 'expiry', 'membership', 'reminders', {
  title: 'Membership expires soon.',
  titleAr: 'ينتهي الاشتراك قريباً.'
});
registerKind('member', 'renewed', 'membership', 'renewals', {
  title: 'Membership renewed.',
  titleAr: 'تم تجديد الاشتراك.',
  body: 'Your membership has been renewed.',
  bodyAr: 'تم تجديد اشتراكك.'
});
registerKind('member', 'announcement', 'announcements', 'announcements', {
  title: 'Announcement',
  titleAr: 'إعلان'
});
registerKind('member', 'password_changed', 'security', null, {
  title: 'Your password was changed.',
  titleAr: 'تغيرت كلمة المرور.'
});
registerKind('member', 'password_reset', 'security', null, {
  title: 'Your password was reset.',
  titleAr: 'تمت إعادة تعيين كلمة المرور.'
});
registerKind('member', 'reset_code_issued', 'security', null, {
  title: 'Reception issued a password reset code.',
  titleAr: 'أصدر الاستقبال رمزاً لإعادة تعيين كلمة المرور.'
});

registerKind('trainer', 'member_assigned', 'members', null, {
  title: 'A new member was assigned to you.',
  titleAr: 'تم تعيين عضو جديد لك.'
});
registerKind('trainer', 'member_workout_changed', 'workouts', null, {
  title: 'A member workout program changed.',
  titleAr: 'تغير برنامج تمارين أحد أعضائك.'
});
registerKind('trainer', 'workout_saved', 'workouts', null, {
  title: 'Workout program saved.',
  titleAr: 'تم حفظ برنامج التمارين.'
});
registerKind('trainer', 'member_membership_event', 'members', null, {
  title: 'Member membership update.',
  titleAr: 'تحديث اشتراك عضو.'
});
registerKind('trainer', 'announcement', 'announcements', null, {
  title: 'Announcement',
  titleAr: 'إعلان'
});
registerKind('trainer', 'password_changed', 'security', null, {
  title: 'Your password was changed.',
  titleAr: 'تغيرت كلمة المرور.'
});
registerKind('trainer', 'password_reset', 'security', null, {
  title: 'Your password was reset.',
  titleAr: 'تمت إعادة تعيين كلمة المرور.'
});
registerKind('trainer', 'system_notice', 'system', null, {
  title: 'System notice',
  titleAr: 'إشعار النظام'
});

registerKind('admin', 'member_registered', 'members', null, {
  title: 'New member registered.',
  titleAr: 'تم تسجيل عضو جديد.'
});
registerKind('admin', 'member_activated', 'members', null, {
  title: 'Member activated.',
  titleAr: 'تم تفعيل العضو.'
});
registerKind('admin', 'member_status_changed', 'members', null, {
  title: 'Member status changed.',
  titleAr: 'تغيرت حالة العضو.'
});
registerKind('admin', 'member_cleanup_eligible', 'members', null, {
  title: 'Member is eligible for cleanup.',
  titleAr: 'العضو مؤهل للحذف المجدول.'
});
registerKind('admin', 'trainer_created', 'trainers', null, {
  title: 'Trainer created.',
  titleAr: 'تم إنشاء مدرب.'
});
registerKind('admin', 'trainer_activated', 'trainers', null, {
  title: 'Trainer activated.',
  titleAr: 'تم تفعيل المدرب.'
});
registerKind('admin', 'trainer_deactivated', 'trainers', null, {
  title: 'Trainer deactivated.',
  titleAr: 'تم تعطيل المدرب.'
});
registerKind('admin', 'membership_expired', 'membership', null, {
  title: 'Membership expired.',
  titleAr: 'انتهى اشتراك.'
});
registerKind('admin', 'membership_renewed', 'membership', null, {
  title: 'Membership renewed.',
  titleAr: 'تم تجديد اشتراك.'
});
registerKind('admin', 'announcement_published', 'announcements', null, {
  title: 'Announcement published.',
  titleAr: 'تم نشر إعلان.'
});
registerKind('admin', 'security_event', 'security', null, {
  title: 'Security event.',
  titleAr: 'حدث أمني.'
});
registerKind('admin', 'system_event', 'system', null, {
  title: 'System event.',
  titleAr: 'حدث في النظام.'
});

const PUSH_STATES = new Set(['pending', 'attempting', 'no_device', 'failed_or_partial', 'accepted_by_fcm', 'failed']);
const RESERVED_DATA_KEYS = new Set([
  'owneruid', 'recipientrole', 'uid', 'role', 'kind', 'category', 'readat', 'createdat', 'eventid',
  'eventdigest', 'pushstate', 'pushaccepted', 'pushfailed', 'pushattemptat',
  '__proto__', 'constructor', 'prototype'
]);
const DATA_KEY_PATTERN = /^[A-Za-z][A-Za-z0-9_]{0,39}$/;
const MAX_STORED_DATA_KEYS = 20;
const MAX_STORED_STRING = 500;

const CREATE_FIELDS = new Set(['kind', 'eventId', 'title', 'titleAr', 'body', 'bodyAr', 'data']);
const MAX_TITLE_LENGTH = 200;
const MAX_BODY_LENGTH = 1000;
const CONTROL_SINGLE_LINE = /[\x00-\x1f\x7f]/;
const CONTROL_MULTI_LINE = /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/;

function isPlainObject(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return false;
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

function dateOf(value) {
  if (value === null || value === undefined) return null;
  try {
    let date;
    if (value instanceof Date) date = value;
    else if (typeof value.toDate === 'function') date = value.toDate();
    else if (typeof value === 'string' || typeof value === 'number') date = new Date(value);
    else return null;
    if (!(date instanceof Date) || !Number.isFinite(date.getTime())) return null;
    return date;
  } catch (_) {
    return null;
  }
}

const isoOf = value => {
  const date = dateOf(value);
  return date ? date.toISOString() : null;
};

const currentDate = value => dateOf(value) || new Date();

function safeText(value, fallback, max) {
  if (typeof value !== 'string') return fallback;
  const trimmed = value.trim();
  return trimmed ? trimmed.slice(0, max) : fallback;
}

function sanitizedStoredData(value) {
  const clean = {};
  if (!isPlainObject(value)) return clean;
  let kept = 0;
  for (const key of Object.keys(value)) {
    if (kept >= MAX_STORED_DATA_KEYS) break;
    if (!DATA_KEY_PATTERN.test(key) || RESERVED_DATA_KEYS.has(key.toLowerCase())) continue;
    const item = value[key];
    let safe;
    if (typeof item === 'string') safe = item.slice(0, MAX_STORED_STRING);
    else if (typeof item === 'number') {
      if (!Number.isFinite(item)) continue;
      safe = item;
    } else if (typeof item === 'boolean' || item === null) safe = item;
    else continue;
    clean[key] = safe;
    kept++;
  }
  return clean;
}

function createText(value, max, controlPattern) {
  if (value === undefined || value === null) return '';
  if (typeof value !== 'string') fail('invalid_notification');
  if (controlPattern.test(value)) fail('invalid_notification');
  const trimmed = value.trim();
  if (trimmed.length > max) fail('invalid_notification');
  return trimmed;
}

function createData(value) {
  if (value === undefined || value === null) return {};
  if (!isPlainObject(value)) fail('invalid_notification');
  const keys = Object.keys(value);
  if (keys.length > MAX_STORED_DATA_KEYS) fail('invalid_notification');
  const clean = {};
  for (const key of keys) {
    if (!DATA_KEY_PATTERN.test(key) || RESERVED_DATA_KEYS.has(key.toLowerCase())) fail('invalid_notification');
    const item = value[key];
    if (typeof item === 'string') {
      if (item.length > MAX_STORED_STRING || CONTROL_SINGLE_LINE.test(item)) fail('invalid_notification');
      clean[key] = item;
    } else if (typeof item === 'number') {
      if (!Number.isFinite(item)) fail('invalid_notification');
      clean[key] = item;
    } else if (typeof item === 'boolean' || item === null) {
      clean[key] = item;
    } else {
      fail('invalid_notification');
    }
  }
  return clean;
}

function digestOf(role, uid, kind, title, titleAr, body, bodyAr, data) {
  const entries = Object.keys(data).sort().map(key => [key, data[key]]);
  return createHash('sha256')
    .update(JSON.stringify([role, uid, kind, title, titleAr, body, bodyAr, entries]))
    .digest('hex');
}

function notificationDocId(role, uid, eventId) {
  const hash = createHash('sha256').update(JSON.stringify([role, uid, eventId])).digest('hex');
  return `n_${hash.slice(0, 40)}`;
}

function allowedByPreferences(role, entry, preferences) {
  if (role !== 'member' || entry.preference === null) return true;
  if (!preferences || typeof preferences !== 'object') return true;
  return preferences[entry.preference] !== false;
}

function visibleKinds(role, preferences) {
  if (!hasRole(role)) return [];
  const kinds = KINDS_BY_ROLE.get(role) || [];
  return kinds.filter(kind => {
    const entry = KIND_REGISTRY.get(`${role}\0${kind}`);
    return entry ? allowedByPreferences(role, entry, preferences) : false;
  });
}

function normalizeItem({ uid, role, id, data, preferences = null }) {
  if (!isPlainObject(data) || !hasRole(role) || typeof data.kind !== 'string') return null;
  const entry = KIND_REGISTRY.get(`${role}\0${data.kind}`);
  if (!entry || !allowedByPreferences(role, entry, preferences)) return null;
  const days = Number.isInteger(data.days) && data.days >= 1 && data.days <= 366 ? data.days : null;
  return {
    id,
    ownerUid: uid,
    recipientRole: role,
    kind: data.kind,
    category: entry.category,
    title: safeText(data.title, entry.defaults.title, 200),
    titleAr: safeText(data.titleAr, entry.defaults.titleAr, 200),
    body: safeText(data.body, entry.defaults.body, 1000),
    bodyAr: safeText(data.bodyAr, entry.defaults.bodyAr, 1000),
    createdAt: isoOf(data.createdAt),
    read: data.readAt != null,
    readAt: isoOf(data.readAt),
    eventId: validEventId(data.eventId),
    data: sanitizedStoredData(data.data),
    programId: validId(data.programId) ? data.programId : null,
    days,
    pushState: PUSH_STATES.has(data.pushState) ? data.pushState : null
  };
}

async function countUnreadFor(collection, role, preferences) {
  const kinds = visibleKinds(role, preferences);
  const counts = await Promise.all(kinds.map(async kind => {
    const [total, read] = await Promise.all([
      collection.where('kind', '==', kind).count().get(),
      collection.where('kind', '==', kind).where('readAt', '!=', null).count().get()
    ]);
    const totalCount = Number(total?.data?.()?.count) || 0;
    const readCount = Number(read?.data?.()?.count) || 0;
    return Math.max(0, totalCount - readCount);
  }));
  return counts.reduce((sum, count) => sum + count, 0);
}

function createNotifications({ db }) {
  const col = uid => db.collection('users').doc(uid).collection('notifications');

  async function inbox(uid, { role, category = 'all', cursor = null, preferences = null } = {}) {
    const categories = categoriesFor(role);
    if (!categories) fail('invalid_role');
    if (typeof category !== 'string' || !categories.includes(category)) fail('invalid_category');
    const hasCursor = cursor !== undefined && cursor !== null;
    if (hasCursor && !validId(cursor)) fail('invalid_cursor');

    const collection = col(uid);
    let cursorSnapshot = null;
    if (hasCursor) {
      cursorSnapshot = await collection.doc(cursor).get();
      if (!cursorSnapshot.exists || !dateOf(cursorSnapshot.data()?.createdAt)) fail('invalid_cursor');
    }

    let query = collection.orderBy('createdAt', 'desc').limit(50);
    if (cursorSnapshot) query = query.startAfter(cursorSnapshot);

    const items = [];
    let examined = 0;
    let lastExamined = null;
    let nextCursor = null;

    while (true) {
      const page = await query.get();
      if (!page.docs.length) {
        nextCursor = null;
        break;
      }
      let reachedItemLimit = false;
      for (let i = 0; i < page.docs.length; i++) {
        const doc = page.docs[i];
        examined++;
        lastExamined = doc;
        const item = normalizeItem({ uid, role, id: doc.id, data: doc.data(), preferences });
        if (item && (category === 'all' || item.category === category)) {
          items.push(item);
          if (items.length === 25) {
            const moreMayExist = i < page.docs.length - 1 || page.docs.length === 50;
            nextCursor = moreMayExist ? lastExamined.id : null;
            reachedItemLimit = true;
            break;
          }
        }
      }
      if (reachedItemLimit) break;
      if (page.docs.length < 50) {
        nextCursor = null;
        break;
      }
      if (examined >= 200) {
        nextCursor = lastExamined.id;
        break;
      }
      query = collection.orderBy('createdAt', 'desc').startAfter(page.docs.at(-1)).limit(50);
    }

    const unread = await countUnreadFor(collection, role, preferences);
    return { unread, items, nextCursor, categories: [...categories] };
  }

  async function read(uid, { role, id, preferences = null, now = new Date() } = {}) {
    if (!hasRole(role)) fail('invalid_role');
    if (!validId(id)) fail('invalid_notice');
    const collection = col(uid);
    const ref = collection.doc(id);
    const readAt = currentDate(now);
    return db.runTransaction(async tx => {
      const snap = await tx.get(ref);
      const data = snap.exists ? snap.data() : null;
      if (!data || !normalizeItem({ uid, role, id, data, preferences })) fail('notice_not_found', 404);
      if (data.readAt == null) tx.update(ref, { readAt });
      return { read: true };
    });
  }

  async function readAll(uid, { role, preferences = null, now = new Date() } = {}) {
    if (!hasRole(role)) fail('invalid_role');
    const collection = col(uid);
    const readAt = currentDate(now);
    let updated = 0;
    for (const kind of visibleKinds(role, preferences)) {
      let cursor = null;
      while (true) {
        let query = collection.where('kind', '==', kind).orderBy(FieldPath.documentId()).limit(200);
        if (cursor) query = query.startAfter(cursor);
        const page = await db.runTransaction(async tx => {
          const batch = await tx.get(query);
          let count = 0;
          for (const doc of batch.docs) {
            const data = doc.data();
            if (data && data.readAt == null && data.kind === kind &&
                normalizeItem({ uid, role, id: doc.id, data, preferences })) {
              tx.update(collection.doc(doc.id), { readAt });
              count++;
            }
          }
          return {
            count,
            lastId: batch.docs.length ? batch.docs.at(-1).id : null,
            done: batch.docs.length < 200
          };
        });
        updated += page.count;
        if (page.done) break;
        cursor = page.lastId;
      }
    }
    return { updated };
  }

  async function create({ uid, role, input, now = new Date() } = {}) {
    if (!hasRole(role)) fail('invalid_notification');
    if (!validId(uid)) fail('invalid_notification');
    if (!isPlainObject(input)) fail('invalid_notification');
    for (const key of Object.keys(input)) {
      if (!CREATE_FIELDS.has(key)) fail('invalid_notification');
    }
    const kind = input.kind;
    if (typeof kind !== 'string') fail('invalid_notification');
    const entry = KIND_REGISTRY.get(`${role}\0${kind}`);
    if (!entry) fail('invalid_notification');
    const eventId = validEventId(input.eventId);
    if (!eventId) fail('invalid_notification');

    const title = createText(input.title, MAX_TITLE_LENGTH, CONTROL_SINGLE_LINE);
    const titleAr = createText(input.titleAr, MAX_TITLE_LENGTH, CONTROL_SINGLE_LINE);
    const body = createText(input.body, MAX_BODY_LENGTH, CONTROL_MULTI_LINE);
    const bodyAr = createText(input.bodyAr, MAX_BODY_LENGTH, CONTROL_MULTI_LINE);
    if (!title && !titleAr && !body && !bodyAr) fail('invalid_notification');

    const data = createData(input.data);
    const digest = digestOf(role, uid, kind, title, titleAr, body, bodyAr, data);
    const id = notificationDocId(role, uid, eventId);
    const record = {
      ownerUid: uid,
      recipientRole: role,
      kind,
      category: entry.category,
      title,
      titleAr,
      body,
      bodyAr,
      createdAt: currentDate(now),
      readAt: null,
      eventId,
      eventDigest: digest,
      data
    };

    const ref = db.collection('users').doc(uid).collection('notifications').doc(id);
    return db.runTransaction(async tx => {
      const snap = await tx.get(ref);
      if (snap.exists) {
        const existing = snap.data();
        if (existing && existing.eventDigest === digest) return { created: false, id };
        fail('idempotency_conflict', 409);
      }
      tx.create(ref, record);
      return { created: true, id };
    });
  }

  return { inbox, read, readAll, create };
}

module.exports = { createNotifications, ROLE_CATEGORIES, KIND_REGISTRY, normalizeItem };
