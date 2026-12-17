import 'package:cloud_firestore/cloud_firestore.dart';

/// Roles are stored in Firestore but can only be changed by an
/// administrator (enforced by firestore.rules, never by the client).
enum UserRole {
  member,
  staff,
  trainer,
  admin;

  /// Unknown or missing values fall back to the least-privileged role.
  static UserRole parse(Object? value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.member,
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final UserRole role;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    DateTime? toDate(Object? value) =>
        value is Timestamp ? value.toDate() : null;
    return UserProfile(
      uid: uid,
      email: (map['email'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      role: UserRole.parse(map['role']),
      createdAt: toDate(map['createdAt']),
      updatedAt: toDate(map['updatedAt']),
    );
  }
}
