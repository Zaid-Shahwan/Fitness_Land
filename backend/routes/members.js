const express = require('express');

function createMembersRouter({ db, requireAdmin }) {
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
      const membershipNumber = String(
        req.body?.membershipNumber ?? ''
      ).trim().toUpperCase();

      const fullName = String(req.body?.fullName ?? '').trim();
      const phoneNumber = String(req.body?.phoneNumber ?? '').trim();
      const planId = String(req.body?.planId ?? '').trim();
      const durationDays = req.body?.durationDays;

      if (
        !/^[A-Z0-9-]{3,30}$/.test(membershipNumber) ||
        fullName.length < 2 ||
        fullName.length > 100 ||
        phoneNumber.length < 7 ||
        phoneNumber.length > 20 ||
        !/^[A-Za-z0-9_-]{1,40}$/.test(planId) ||
        !Number.isInteger(durationDays) ||
        durationDays < 1 ||
        durationDays > 366
      ) {
        return res.status(400).json({
          error: 'invalid_member_data',
        });
      }

      const memberRef = db.collection('members').doc(membershipNumber);

      await db.runTransaction(async (transaction) => {
        const existing = await transaction.get(memberRef);

        if (existing.exists) {
          const error = new Error('membership_number_exists');
          error.code = 'MEMBERSHIP_EXISTS';
          throw error;
        }

        const now = new Date();
        const expiresAt = new Date(
          now.getTime() + durationDays * 24 * 60 * 60 * 1000
        );

        transaction.create(memberRef, {
          membershipNumber,
          fullName,
          phoneNumber,
          planId,
          durationDays,
          status: 'pending_activation',
          createdAt: now,
          updatedAt: now,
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
        'durationDays',
      ];

      const updates = {};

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
          updates.phoneNumber.trim().length < 7 ||
          updates.phoneNumber.trim().length > 20)
      ) {
        return res.status(400).json({
          error: 'invalid_phone_number',
        });
      }

      if (
        updates.planId !== undefined &&
        (typeof updates.planId !== 'string' ||
          !/^[A-Za-z0-9_-]{1,40}$/.test(updates.planId.trim()))
      ) {
        return res.status(400).json({
          error: 'invalid_plan_id',
        });
      }

      if (updates.durationDays !== undefined) {
        if (
          !Number.isInteger(updates.durationDays) ||
          updates.durationDays < 1 ||
          updates.durationDays > 366
        ) {
          return res.status(400).json({
            error: 'invalid_duration_days',
          });
        }

        updates.expiresAt = new Date(
          Date.now() + updates.durationDays * 24 * 60 * 60 * 1000
        );
      }

      if (updates.fullName !== undefined) {
        updates.fullName = updates.fullName.trim();
      }

      if (updates.phoneNumber !== undefined) {
        updates.phoneNumber = updates.phoneNumber.trim();
      }

      if (updates.planId !== undefined) {
        updates.planId = updates.planId.trim();
      }

      updates.updatedAt = new Date();

      const memberRef = db.collection('members').doc(memberId);

      await db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(memberRef);

        if (!snapshot.exists) {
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
      const snapshot = await memberRef.get();

      if (!snapshot.exists) {
        return res.status(404).json({
          error: 'member_not_found',
        });
      }

      await memberRef.delete();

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