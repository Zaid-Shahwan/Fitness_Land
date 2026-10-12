import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_land/core/config/app_config.dart';
import '../../features/authentication/data/member_auth_api.dart';
import 'admin_api_service.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final adminApiServiceProvider = Provider<AdminApiService>(
      (ref) => AdminApiService(
    auth: ref.watch(firebaseAuthProvider),
    baseUrl: AppConfig.apiBaseUrl,
  ),
);

final memberAuthApiProvider = Provider<MemberAuthApi>(
      (ref) => MemberAuthApi(
    auth: ref.watch(firebaseAuthProvider),
    baseUrl: AppConfig.apiBaseUrl,
  ),
);