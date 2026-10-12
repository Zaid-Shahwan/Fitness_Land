import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdminApiService {
  AdminApiService({
    required FirebaseAuth auth,
    required String baseUrl,
  }) : _auth = auth,
        _baseUrl = baseUrl;

  final FirebaseAuth _auth;
  final String _baseUrl;

  Future<Map<String, dynamic>> getMembers() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in first.');
    }

    final idToken = await user.getIdToken(true);

    if (idToken == null || idToken.isEmpty) {
      throw Exception('Could not get Firebase ID token.');
    }

    final uri = Uri.parse(
      '${_baseUrl.replaceFirst(RegExp(r'/+$'), '')}/admin/members',
    );

    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $idToken',
        'Accept': 'application/json',
      },
    );

    final dynamic decodedBody = jsonDecode(response.body);

    if (response.statusCode == 200 &&
        decodedBody is Map<String, dynamic>) {
      return decodedBody;
    }

    if (response.statusCode == 401) {
      throw Exception('Authentication failed. Please sign in again.');
    }

    if (response.statusCode == 403) {
      throw Exception('Admin access required.');
    }

    throw Exception(
      'Could not load members. Server status: ${response.statusCode}',
    );
  }
}