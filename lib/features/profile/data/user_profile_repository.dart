import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/models/user_profile.dart';

/// All Firestore access for `users/{uid}` lives here.
class UserProfileRepository {
  UserProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  Stream<UserProfile?> watchProfile(String uid) {
    return _doc(uid).snapshots().map((snap) {
      final data = snap.data();
      return data == null ? null : UserProfile.fromMap(snap.id, data);
    });
  }

  /// Creates the profile document for a new account. The role is always
  /// `member`; firestore.rules rejects any other value on create.
  Future<void> createIfMissing({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    final ref = _doc(uid);
    final snapshot = await ref.get();
    if (snapshot.exists) return;
    await ref.set({
      'email': email,
      'displayName': displayName,
      'role': UserRole.member.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
