import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/firebase/firebase_providers.dart';
import '../../authentication/application/auth_providers.dart';
import '../data/user_profile_repository.dart';

final userProfileRepositoryProvider = Provider<UserProfileRepository>(
  (ref) => UserProfileRepository(ref.watch(firestoreProvider)),
);

/// Profile data comes from the verified backend session, never a raw document.
final memberProfileProvider = Provider.autoDispose
    .family<AsyncValue<Map<String, dynamic>?>, String>((ref, uid) {
      if (ref.watch(authStateProvider).value?.uid != uid) {
        return const AsyncData(null);
      }
      return ref.watch(accountAccessProvider).whenData((access) {
        final member = access['member'];
        return member is Map<String, dynamic> ? member : null;
      });
    });
