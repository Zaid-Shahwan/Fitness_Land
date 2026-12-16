import 'package:firebase_auth/firebase_auth.dart';
import 'member_auth_api.dart';
import '../../workouts/workout_notifications.dart';

import '../../../core/errors/auth_exception.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth auth,
    required MemberAuthApi members,
  }) : _auth = auth,
       _members = members;
  final MemberAuthApi _members;
  final FirebaseAuth _auth;
  DateTime? _lastVerificationSent;
  String? _lastVerificationUid;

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
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapCode(e.code));
    }
  }

  @override
  Future<void> signInMember({
    required String membershipNumber,
    required String password,
  }) => _members.signIn(membershipNumber: membershipNumber, password: password);

  @override
  Future<void> signOut() async {
    await WorkoutPushRegistration.detach(_members);
    await _auth.signOut();
  }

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
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      if (user.emailVerified) return;
      if (_lastVerificationUid == user.uid &&
          _lastVerificationSent != null &&
          DateTime.now().difference(_lastVerificationSent!).inSeconds < 60) {
        throw const AuthException(AuthErrorCode.tooManyRequests);
      }
      await user.sendEmailVerification();
      _lastVerificationSent = DateTime.now();
      _lastVerificationUid = user.uid;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapCode(e.code));
    }
  }

  @override
  Future<bool> refreshVerification() async {
    try {
      await _auth.currentUser?.reload();
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      await user.getIdToken(true);
      return user.emailVerified;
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
