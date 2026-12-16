import 'dart:convert';
import '../../workouts/workout_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../../../core/errors/auth_exception.dart';

class MemberAuthApi {
  MemberAuthApi({required FirebaseAuth auth, required String baseUrl})
    : _auth = auth,
      _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), '');
  final FirebaseAuth _auth;
  final String _baseUrl;

  Future<void> completeActivation({
    required String membershipNumber,
    required String temporaryPassword,
    required String newPassword,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/auth/activation/complete'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'membershipNumber': membershipNumber.trim().toUpperCase(),
              'temporaryPassword': temporaryPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 429) {
        throw const AuthException(AuthErrorCode.tooManyRequests);
      }
      if (response.statusCode >= 500) {
        throw const AuthException(AuthErrorCode.network);
      }
      if (response.statusCode != 200) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      await signIn(membershipNumber: membershipNumber, password: newPassword);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }

  Future<void> signIn({
    required String membershipNumber,
    required String password,
  }) async {
    final data = await _post('login', {
      'membershipNumber': membershipNumber.trim().toUpperCase(),
      'password': password,
    });
    if (data['setupRequired'] == true) {
      throw const AuthException(AuthErrorCode.passwordSetupRequired);
    }
    final token = data['customToken'];
    if (token is! String) throw const AuthException(AuthErrorCode.unknown);
    try {
      await _auth.signInWithCustomToken(token);
    } on FirebaseAuthException {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    }
  }

  Future<void> resetPassword({
    required String membershipNumber,
    required String activationCode,
    required String newPassword,
  }) async {
    await _post('password/reset', {
      'membershipNumber': membershipNumber.trim().toUpperCase(),
      'activationCode': activationCode.trim().toUpperCase(),
      'newPassword': newPassword,
    });
    await signIn(membershipNumber: membershipNumber, password: newPassword);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/auth/$path'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 429) {
        throw const AuthException(AuthErrorCode.tooManyRequests);
      }
      if (response.statusCode >= 500) {
        throw const AuthException(AuthErrorCode.network);
      }
      if (response.statusCode != 200) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const AuthException(AuthErrorCode.unknown);
      }
      return data;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }

  Future<Map<String, dynamic>> getAccess() => _get('session');
  Future<Map<String, dynamic>> getHome() => _get('home');
  Future<Map<String, dynamic>> account() => _get('account');
  Future<Map<String, dynamic>> updateAccount(Map<String, dynamic> patch) =>
      _get('account/settings', body: patch);
  Future<void> changePassword(String current, String replacement) async {
    await _get(
      'account/password',
      body: {'currentPassword': current, 'newPassword': replacement},
    );
    await WorkoutPushRegistration.detach(this);
    await _auth.signOut();
  }

  Future<Map<String, dynamic>> workoutNotifications({String? cursor}) => _get(
    'workout-notifications${cursor == null ? '' : '?cursor=${Uri.encodeQueryComponent(cursor)}'}',
  );
  Future<Map<String, dynamic>> readWorkoutNotification(String id) =>
      _get('workout-notifications/read', body: {'id': id});
  Future<Map<String, dynamic>> assignedProgram(String id) =>
      _get('workouts/assigned?id=${Uri.encodeQueryComponent(id)}');
  Future<Map<String, dynamic>> registerNotificationDevice(
    String token,
    String locale,
  ) => _get(
    'workout-notifications/device',
    body: {'token': token, 'locale': locale},
  );
  Future<Map<String, dynamic>> removeNotificationDevice(String token) =>
      _get('workout-notifications/device/remove', body: {'token': token});

  Future<Map<String, dynamic>> trainingSession(
    String uid,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (_auth.currentUser?.uid != uid) throw const WorkoutChanged();
    final result = await _get(
      'training-sessions/$path',
      body: body,
      expectedUid: uid,
    );
    if (_auth.currentUser?.uid != uid) throw const WorkoutChanged();
    return result;
  }

  Future<Map<String, dynamic>> trainingProgress(
    String uid,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (_auth.currentUser?.uid != uid) throw const WorkoutChanged();
    return _get('training-progress/$path', body: body, expectedUid: uid);
  }

  Future<Map<String, dynamic>> workouts() => _get('workouts');
  Future<Map<String, dynamic>> progress({String? start, String? end}) => _get(
    Uri(
      path: 'progress',
      queryParameters: start == null ? null : {'start': start, 'end': ?end},
    ).toString(),
  );
  Future<Map<String, dynamic>> saveMeasurement(Map<String, dynamic> entry) =>
      _get('progress/measurement', body: entry);
  Future<Map<String, dynamic>> saveGoals(List<String> goals, int version) =>
      _get('progress/goals', body: {'goals': goals, 'version': version});
  Future<Map<String, dynamic>> workoutHistory([String? cursor]) => _get(
    cursor == null
        ? 'workouts/history'
        : 'workouts/history?cursor=${Uri.encodeQueryComponent(cursor)}',
  );
  Future<Map<String, dynamic>> startWorkout(Map<String, dynamic> selection) =>
      _get('workouts/start', body: selection);
  Future<Map<String, dynamic>> logExercise(Map<String, dynamic> entry) =>
      _get('workouts/log', body: entry);

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? body,
    String? expectedUid,
  }) async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    }
    if (expectedUid != null && _auth.currentUser?.uid != expectedUid) {
      throw const WorkoutChanged();
    }
    try {
      final uri = Uri.parse('$_baseUrl/auth/$path');
      final headers = {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };
      final request = body == null
          ? http.get(uri, headers: headers)
          : http.post(
              uri,
              headers: {...headers, 'Content-Type': 'application/json'},
              body: jsonEncode(body),
            );
      final response = await request.timeout(const Duration(seconds: 15));
      if (path == 'account/password' && response.statusCode == 400) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      if (response.statusCode == 429) {
        throw const AuthException(AuthErrorCode.tooManyRequests);
      }
      if (response.statusCode == 409 && path.startsWith('progress/')) {
        throw const ProgressChanged();
      }
      if (response.statusCode == 409) throw const WorkoutChanged();
      if (response.statusCode != 200) {
        throw const AuthException(AuthErrorCode.network);
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const AuthException(AuthErrorCode.unknown);
      }
      return data;
    } on WorkoutChanged {
      rethrow;
    } on ProgressChanged {
      rethrow;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }
}

class WorkoutChanged implements Exception {
  const WorkoutChanged();
}

class ProgressChanged implements Exception {
  const ProgressChanged();
}
