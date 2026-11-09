import 'dart:convert';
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

  Future<Map<String, dynamic>> getAccess() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    }
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/auth/session'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const AuthException(AuthErrorCode.network);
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
}
