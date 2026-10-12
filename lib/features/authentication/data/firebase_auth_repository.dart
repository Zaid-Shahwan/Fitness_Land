import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/auth_exception.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth auth,
    required UserProfileRepository profiles,
  }) : _auth = auth,
       _profiles = profiles;

  final FirebaseAuth _auth;
  final UserProfileRepository _profiles;

  @override
  Stream<AuthUser?> authStateChanges() => _auth.userChanges().map(_toAuthUser);

  AuthUser? _toAuthUser(User? user) {
    if (user == null) return null;

    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      emailVerified: user.emailVerified,
    );
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      final displayName = name.trim();
      await user.updateDisplayName(displayName);
      await _profiles.createIfMissing(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: displayName,
      );
      try {
        await user.sendEmailVerification();
      } catch (_) {
        // Not critical: the user can resend it from the profile screen.
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapCode(e.code));
    } on FirebaseException {
      // The account exists but the profile write failed (for example rules
      // not deployed yet). The profile is created on the next sign-in.
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        // Repairs accounts whose profile document was never created.
        try {
          await _profiles.createIfMissing(
            uid: user.uid,
            email: user.email ?? email.trim(),
            displayName: user.displayName ?? (user.email ?? email).split('@').first,
          );
        } catch (_) {
          // Sign-in itself succeeded; do not block it.
        }
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapCode(e.code));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists for this email.
      if (e.code == 'user-not-found') return;
      throw AuthException(_mapCode(e.code));
    }
  }

  @override
  Future<void> resendVerificationEmail() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapCode(e.code));
    }
  }

  AuthErrorCode _mapCode(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return AuthErrorCode.invalidCredentials;
      case 'email-already-in-use':
        return AuthErrorCode.emailInUse;
      case 'weak-password':
        return AuthErrorCode.weakPassword;
      case 'invalid-email':
        return AuthErrorCode.invalidEmail;
      case 'user-disabled':
        return AuthErrorCode.userDisabled;
      case 'too-many-requests':
        return AuthErrorCode.tooManyRequests;
      case 'network-request-failed':
        return AuthErrorCode.network;
      default:
        return AuthErrorCode.unknown;
    }
  }
}
