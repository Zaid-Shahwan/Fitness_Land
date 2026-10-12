
const express = require('express');
const bcrypt = require('bcryptjs');

function normalizePhone(value) {
  const raw = String(value ?? '').trim();

  if (!raw || raw.length > 30) {
    return '';
  }

  let phone = raw.replace(/[\s()-]/g, '');

  if (phone.startsWith('00')) {
    phone = `+${phone.slice(2)}`;
  }

  // Convert common Jordanian local numbers to international format.
  if (/^07\d{8}$/.test(phone)) {
    phone = `+962${phone.slice(1)}`;
  } else if (/^9627\d{8}$/.test(phone)) {
    phone = `+${phone}`;
  }

  if (!/^\+[1-9]\d{7,14}$/.test(phone)) {
    return '';
  }

  return phone;
}

function createAuthRouter({ db, auth }) {
  const router = express.Router();

  // Member login: membership number + password.
  router.post('/login', async (req, res) => {
    try {
      const membershipNumber = String(
        req.body?.membershipNumber ?? ''
      ).trim().toUpperCase();

      const password = req.body?.password;

      if (
        !membershipNumber ||
        typeof password !== 'string' ||
        password.length === 0 ||
        password.length > 128
      ) {
        return res.status(400).json({
          error: 'invalid_request',
        });
      }

      const snapshot = await db
        .collection('memberCredentials')
        .where('membershipNumber', '==', membershipNumber)
        .limit(1)
        .get();

      if (snapshot.empty) {
        return res.status(401).json({
          error: 'invalid_credentials',
        });
      }

      const credential = snapshot.docs[0].data();

      if (
        credential.isActive !== true ||
        typeof credential.uid !== 'string' ||
        typeof credential.passwordHash !== 'string'
      ) {
        return res.status(401).json({
          error: 'invalid_credentials',
        });
      }

      const passwordMatches = await bcrypt.compare(
        password,
        credential.passwordHash
      );

      if (!passwordMatches) {
        return res.status(401).json({
          error: 'invalid_credentials',
        });
      }

      const customToken = await auth.createCustomToken(
        credential.uid
      );

      return res.json({ customToken });
    } catch (error) {
      console.error('Login failed:', error.message);

      return res.status(500).json({
        error: 'server_error',
      });
    }
  });

  // Check whether a member can begin phone verification.
  // This endpoint does not send an SMS or activate the account.
  router.post('/activation/check', async (req, res) => {
    try {
      const membershipNumber = String(
        req.body?.membershipNumber ?? ''
      ).trim().toUpperCase();

      const initialPassword = req.body?.initialPassword;
      const phoneNumber = normalizePhone(req.body?.phoneNumber);

      if (
        !/^[A-Z0-9-]{3,30}$/.test(membershipNumber) ||
        typeof initialPassword !== 'string' ||
        initialPassword !== membershipNumber ||
        !phoneNumber
      ) {
        return res.status(400).json({
          error: 'invalid_request',
        });
      }

      const memberRef = db
        .collection('members')
        .doc(membershipNumber);

      const memberSnapshot = await memberRef.get();

      if (!memberSnapshot.exists) {
        return res.status(404).json({
          error: 'member_not_found',
        });
      }

      const member = memberSnapshot.data();
      const registeredPhone = normalizePhone(member.phoneNumber);

      if (
        member.status !== 'pending_activation' ||
        !registeredPhone ||
        registeredPhone !== phoneNumber
      ) {
        return res.status(400).json({
          error: 'activation_not_available',
        });
      }

      return res.json({
        eligible: true,
        message: 'member_eligible_for_phone_verification',
      });
    } catch (error) {
      console.error('Activation check failed:', error.message);

      return res.status(500).json({
        error: 'server_error',
      });
    }
  });

  // Complete activation only after Firebase Phone Authentication
  // has verified the member's phone number.
  router.post('/activation/complete', async (req, res) => {
    try {
      const membershipNumber = String(
        req.body?.membershipNumber ?? ''
      ).trim().toUpperCase();

      const newPassword = req.body?.newPassword;
      const phoneIdToken = req.body?.phoneIdToken;

      if (
        !/^[A-Z0-9-]{3,30}$/.test(membershipNumber) ||
        typeof newPassword !== 'string' ||
        newPassword.length < 8 ||
        newPassword.length > 128 ||
        typeof phoneIdToken !== 'string' ||
        phoneIdToken.length === 0
      ) {
        return res.status(400).json({
          error: 'invalid_request',
        });
      }

      // Verify the token issued by Firebase after phone verification.
      const decodedToken = await auth.verifyIdToken(
        phoneIdToken,
        true
      );

      const verifiedPhone = normalizePhone(
        decodedToken.phone_number
      );

      if (!verifiedPhone || !decodedToken.uid) {
        return res.status(401).json({
          error: 'phone_verification_required',
        });
      }

      const memberRef = db
        .collection('members')
        .doc(membershipNumber);

      const credentialRef = db
        .collection('memberCredentials')
        .doc(membershipNumber);

      const credentialsForUid = await db
        .collection('memberCredentials')
        .where('uid', '==', decodedToken.uid)
        .limit(1)
        .get();

      if (!credentialsForUid.empty) {
        const existing = credentialsForUid.docs[0];

        if (existing.id !== membershipNumber) {
          return res.status(409).json({
            error: 'phone_account_already_linked',
          });
        }
      }

      const passwordHash = await bcrypt.hash(newPassword, 12);

      await db.runTransaction(async (transaction) => {
        const memberSnapshot = await transaction.get(memberRef);
        const credentialSnapshot = await transaction.get(
          credentialRef
        );

        if (!memberSnapshot.exists) {
          const error = new Error('member_not_found');
          error.code = 'MEMBER_NOT_FOUND';
          throw error;
        }

        const member = memberSnapshot.data();
        const registeredPhone = normalizePhone(member.phoneNumber);

        if (
          member.status !== 'pending_activation' ||
          !registeredPhone ||
          registeredPhone !== verifiedPhone
        ) {
          const error = new Error('activation_not_available');
          error.code = 'ACTIVATION_NOT_AVAILABLE';
          throw error;
        }

        if (credentialSnapshot.exists) {
          const error = new Error('credentials_already_exist');
          error.code = 'CREDENTIALS_EXIST';
          throw error;
        }

        const now = new Date();

        transaction.create(credentialRef, {
          membershipNumber,
          uid: decodedToken.uid,
          passwordHash,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        });

        transaction.update(memberRef, {
          status: 'active',
          uid: decodedToken.uid,
          activatedAt: now,
          updatedAt: now,
        });
      });

      // Return a token for the same verified Firebase UID.
      const customToken = await auth.createCustomToken(
        decodedToken.uid
      );

      return res.json({
        message: 'member_activated',
        customToken,
      });
    } catch (error) {
      if (error.code === 'MEMBER_NOT_FOUND') {
        return res.status(404).json({
          error: 'member_not_found',
        });
      }

      if (error.code === 'ACTIVATION_NOT_AVAILABLE') {
        return res.status(400).json({
          error: 'activation_not_available',
        });
      }

      if (error.code === 'CREDENTIALS_EXIST') {
        return res.status(409).json({
          error: 'account_already_activated',
        });
      }

      if (
        error.code === 'auth/argument-error' ||
        error.code === 'auth/id-token-expired' ||
        error.code === 'auth/invalid-id-token' ||
        error.code === 'auth/revoked-id-token' ||
        error.code === 'auth/user-disabled' ||
        error.code === 'auth/user-not-found'
      ) {
        return res.status(401).json({
          error: 'phone_verification_required',
        });
      }

      console.error(
        'Activation completion failed:',
        error.message
      );

      return res.status(500).json({
        error: 'server_error',
      });
    }
  });

  return router;
}

module.exports = createAuthRouter;