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
    required String newPassword,
    required String phoneIdToken,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/activation/complete');

    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'membershipNumber': membershipNumber.trim().toUpperCase(),
              'newPassword': newPassword,
              'phoneIdToken': phoneIdToken,
            }),
          )
          .timeout(const Duration(seconds: 20));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['customToken'] is! String) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }

      await _auth.signInWithCustomToken(decoded['customToken'] as String);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    } on FormatException {
      throw const AuthException(AuthErrorCode.unknown);
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }

  Future<void> checkActivation({
    required String membershipNumber,
    required String initialPassword,
    required String phoneNumber,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/activation/check');

    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'membershipNumber': membershipNumber.trim().toUpperCase(),
              'initialPassword': initialPassword,
              'phoneNumber': phoneNumber,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['eligible'] == true) {
        return;
      }

      if (response.statusCode == 404) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }

      throw const AuthException(AuthErrorCode.invalidCredentials);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    } on FormatException {
      throw const AuthException(AuthErrorCode.unknown);
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }

  Future<void> signIn({
    required String membershipNumber,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/login');

    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'membershipNumber': membershipNumber.trim().toUpperCase(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['customToken'] is! String) {
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }

      await _auth.signInWithCustomToken(decoded['customToken'] as String);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    } on FormatException {
      throw const AuthException(AuthErrorCode.unknown);
    } catch (_) {
      throw const AuthException(AuthErrorCode.network);
    }
  }
}
