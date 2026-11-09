const express = require('express');
const crypto = require('crypto');

function createMembersRouter({ db, auth, requireAdmin }) {
  const router = express.Router();

  // List members
  router.get('/', requireAdmin, async (req, res) => {
    try {
      const snapshot = await db
        .collection('members')
        .orderBy('createdAt', 'desc')
        .limit(100)
        .get();

      const members = snapshot.docs.map((doc) => {
        const data = doc.data();

        return {
          id: doc.id,
          membershipNumber: data.membershipNumber,
          fullName: data.fullName,
          email: data.email,
          phoneNumber: data.phoneNumber,
          planId: data.planId,
          durationDays: data.durationDays,
          status: data.status,
          expiresAt: data.expiresAt,
          createdAt: data.createdAt,
        };
      });

      return res.json({
        members,
        count: members.length,
      });
    } catch (error) {
      console.error('Member listing failed:', error.message);
      return res.status(500).json({ error: 'server_error' });
    }
  });

  // Create a member
  router.post('/', requireAdmin, async (req, res) => {
    try {
      const membershipNumber = String(req.body?.membershipNumber ?? '').trim().toUpperCase();

      const fullName = String(req.body?.fullName ?? '').trim();
      const email = String(req.body?.email ?? '').trim().toLowerCase();
      const phoneNumber = String(req.body?.phoneNumber ?? '').trim();
      const planId = String(req.body?.planId ?? '').trim();
      const durationDays = req.body?.durationDays;

      if (
        !/^[A-Z0-9-]{1,30}$/.test(membershipNumber) ||
        fullName.length < 2 ||
        fullName.length > 100 ||
        (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) ||
        (phoneNumber.length > 0 && phoneNumber.length < 7) ||
        phoneNumber.length > 20 ||
        planId.length > 100 ||
        !Number.isInteger(durationDays) ||
        durationDays < 1 ||
        durationDays > 366
      ) {
        return res.status(400).json({
          error: 'invalid_member_data',
        });
      }

      const memberRef = db.collection('members').doc(membershipNumber);
      const emailRef = db.collection('memberEmails').doc(crypto.createHash('sha256').update(email).digest('hex'));

      await db.runTransaction(async (transaction) => {
        const existing = await transaction.get(memberRef);
        const emailIndex = email ? await transaction.get(emailRef) : { exists: false };
        const duplicates = email ? await transaction.get(db.collection('members').where('email', '==', email).limit(1)) : { empty: true };
        if (emailIndex.exists || !duplicates.empty) {
          const error = new Error('email_exists');
          error.code = 'EMAIL_EXISTS';
          throw error;
        }

        if (existing.exists) {
          const error = new Error('membership_number_exists');
          error.code = 'MEMBERSHIP_EXISTS';
          throw error;
        }

        const now = new Date();
        const expiresAt = new Date(
          now.getTime() + durationDays * 24 * 60 * 60 * 1000
        );

        if (email) transaction.create(emailRef, { memberId: membershipNumber });
        transaction.create(memberRef, {
          membershipNumber,
          fullName,
          email,
          phoneNumber,
          planId,
          durationDays,
          status: 'pending_activation',
          createdAt: now,
          updatedAt: now,
          startsAt: now,
          startDate: now.toISOString().slice(0, 10),
          expirationDate: new Date(expiresAt.getTime() - 1).toISOString().slice(0, 10),
          expiresAt,
          createdBy: req.user.uid,
        });
      });

      return res.status(201).json({
        message: 'member_created',
        memberId: memberRef.id,
        membershipNumber,
        status: 'pending_activation',
      });
    } catch (error) {
      if (error.code === 'EMAIL_EXISTS') {
        return res.status(409).json({ error: 'email_exists' });
      }
      if (error.code === 'MEMBERSHIP_EXISTS') {
        return res.status(409).json({
          error: 'membership_number_exists',
        });
      }

      console.error('Member creation failed:', error.message);
      return res.status(500).json({ error: 'server_error' });
    }
  });

  // Update a member
  router.patch('/:id', requireAdmin, async (req, res) => {
    try {
      const memberId = String(req.params.id ?? '').trim();

      if (!memberId || memberId.length > 150) {
        return res.status(400).json({
          error: 'invalid_member_id',
        });
      }

      const allowedFields = [
        'fullName',
        'phoneNumber',
        'planId',
      ];

      const updates = {};
      // Date changes belong to the audited, idempotent renewal endpoint.
      if (req.body?.durationDays !== undefined || req.body?.expiresAt !== undefined || req.body?.startsAt !== undefined) {
        return res.status(400).json({ error: 'use_renewal' });
      }

      for (const field of allowedFields) {
        if (req.body?.[field] !== undefined) {
          updates[field] = req.body[field];
        }
      }

      if (Object.keys(updates).length === 0) {
        return res.status(400).json({
          error: 'no_valid_fields',
        });
      }

      if (
        updates.fullName !== undefined &&
        (typeof updates.fullName !== 'string' ||
          updates.fullName.trim().length < 2 ||
          updates.fullName.trim().length > 100)
      ) {
        return res.status(400).json({
          error: 'invalid_full_name',
        });
      }

      if (
        updates.phoneNumber !== undefined &&
        (typeof updates.phoneNumber !== 'string' ||
          (updates.phoneNumber.trim().length > 0 && updates.phoneNumber.trim().length < 7) ||
          updates.phoneNumber.trim().length > 20)
      ) {
        return res.status(400).json({
          error: 'invalid_phone_number',
        });
      }

      if (
        updates.planId !== undefined &&
        (typeof updates.planId !== 'string' ||
          updates.planId.trim().length > 100)
      ) {
        return res.status(400).json({
          error: 'invalid_plan_id',
        });
      }

      if (updates.fullName !== undefined) {
        updates.fullName = updates.fullName.trim();
      }

      if (updates.phoneNumber !== undefined) {
        updates.phoneNumber = updates.phoneNumber.trim();
      }

      if (updates.planId !== undefined) {
        updates.planId = updates.planId.trim();
        updates.planName = '';
      }

      updates.updatedAt = new Date();

      const memberRef = db.collection('members').doc(memberId);

      await db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(memberRef);

        if (!snapshot.exists || snapshot.data().status === 'deleting') {
          const error = new Error('member_not_found');
          error.code = 'MEMBER_NOT_FOUND';
          throw error;
        }

        transaction.update(memberRef, updates);
      });

      return res.json({
        message: 'member_updated',
        memberId,
      });
    } catch (error) {
      if (error.code === 'MEMBER_NOT_FOUND') {
        return res.status(404).json({
          error: 'member_not_found',
        });
      }

      console.error('Member update failed:', error.message);
      return res.status(500).json({ error: 'server_error' });
    }
  });


  // Delete a member
  router.delete('/:id', requireAdmin, async (req, res) => {
    try {
      const memberId = String(req.params.id ?? '').trim();

      if (!memberId || memberId.length > 150) {
        return res.status(400).json({
          error: 'invalid_member_id',
        });
      }

      const memberRef = db.collection('members').doc(memberId);
      const marked = await db.runTransaction(async (tx) => {
        const snapshot = await tx.get(memberRef);
        const secret = await tx.get(db.collection('memberActivations').doc(memberId));
        if (!snapshot.exists) return null;
        const member = snapshot.data();
        tx.update(memberRef, { status: 'deleting', updatedAt: new Date() });
        if (member.uid) tx.set(db.collection('users').doc(member.uid), { isActive: false }, { merge: true });
        return { uid: member.uid || secret.data()?.activationUid || null, email: member.email };
      });
      if (!marked) return res.status(404).json({ error: 'member_not_found' });
      if (marked.uid) {
        try { await auth.deleteUser(marked.uid); }
        catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
      }
      await db.runTransaction(async (tx) => {
        const latest = await tx.get(memberRef);
        if (!latest.exists || latest.data().status !== 'deleting') throw new Error('member_changed');
        for (const name of ['memberCredentials', 'memberActivations', 'memberPasswordResets']) tx.delete(db.collection(name).doc(memberId));
        if (marked.uid) tx.delete(db.collection('users').doc(marked.uid));
        if (marked.email) tx.delete(db.collection('memberEmails').doc(crypto.createHash('sha256').update(marked.email).digest('hex')));
        tx.delete(memberRef);
        tx.create(db.collection('adminAudit').doc(), { action: 'member_deleted', memberId, createdBy: req.user.uid, createdAt: new Date() });
      });

      return res.json({
        message: 'member_deleted',
        memberId,
      });
    } catch (error) {
      console.error('Member deletion failed:', error.message);

      return res.status(500).json({
        error: 'server_error',
      });
    }
  });

  return router;
}

module.exports = createMembersRouter;
