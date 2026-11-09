/// App-level authentication failures, independent of Firebase error codes.
enum AuthErrorCode {
  invalidCredentials,
  passwordSetupRequired,
  emailInUse,
  weakPassword,
  invalidEmail,
  userDisabled,
  tooManyRequests,
  network,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.code);

  final AuthErrorCode code;

  @override
  String toString() => 'AuthException($code)';
}
