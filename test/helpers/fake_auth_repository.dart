import 'dart:async';

import 'package:fitness_land/core/errors/auth_exception.dart';
import 'package:fitness_land/features/authentication/domain/auth_repository.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';

/// In-memory AuthRepository for widget tests (no Firebase needed).
/// Password "wrong-pass" always fails with invalid credentials.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initialUser}) : _user = initialUser;

  AuthUser? _user;
  final _controller = StreamController<AuthUser?>.broadcast();

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  void _emit(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (password == 'wrong-pass') {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    }
    _emit(AuthUser(uid: 'u1', email: email.trim(), emailVerified: true));
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _emit(AuthUser(uid: 'u1', email: email.trim(), displayName: name.trim()));
  }

  @override
  Future<void> signOut() async => _emit(null);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> resendVerificationEmail() async {}
}
