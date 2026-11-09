import 'package:flutter/foundation.dart';

/// Minimal view of the signed-in account, independent of Firebase types.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool emailVerified;
}
