import 'auth_user.dart';

abstract class AuthRepository {
  /// Emits the current user (or null) immediately, then on every change.
  Stream<AuthUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});

  Future<void> signInMember({
    required String membershipNumber,
    required String password,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);

  Future<void> resendVerificationEmail();

  Future<bool> refreshVerification();
}
