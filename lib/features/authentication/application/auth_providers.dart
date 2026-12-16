import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/firebase/firebase_providers.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(
    auth: ref.watch(firebaseAuthProvider),
    members: ref.watch(memberAuthApiProvider),
  ),
);

/// The signed-in user, or null. Loading until Firebase restores the session.
final authStateProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// Every signed-in account must pass backend authorization.
final accountAccessProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return {'allowed': false};
  // Refresh expiry/renewal while the app stays open. Rules enforce exact expiry.
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final access = await ref.watch(memberAuthApiProvider).getAccess();
  return {...access, '_sessionUid': user.uid};
});
