import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdminApiException implements Exception {
  const AdminApiException(this.code, {this.details});
  final String code;
  final Map<String, dynamic>? details;
}

class AdminApiService {
  AdminApiService({required FirebaseAuth auth, required String baseUrl})
    : _auth = auth,
      _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), '');
  final FirebaseAuth _auth;
  final String _baseUrl;
  Future<Map<String, dynamic>> trainingRequest(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) => _request(
    method,
    path,
    query: query,
    body: body,
    scope: 'trainer/training',
  );
  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Uint8List? bytes,
    String? fileName,
    String scope = 'admin',
  }) async {
    try {
      final token = await _auth.currentUser?.getIdToken();
      if (token == null) throw const AdminApiException('unauthorized');
      final request = http.Request(
        method,
        Uri.parse('$_baseUrl/$scope/$path').replace(queryParameters: query),
      );
      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });
      if (bytes != null) {
        request.headers['Content-Type'] = 'application/octet-stream';
        request.headers['X-File-Name'] = Uri.encodeComponent(fileName!);
        request.bodyBytes = bytes;
      } else if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final client = http.Client();
      late http.Response response;
      try {
        response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(Duration(seconds: method == 'GET' ? 20 : 90));
      } finally {
        client.close();
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) {
        throw const AdminApiException('service_unavailable');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AdminApiException(
          data['error']?.toString() ?? 'service_unavailable',
          details: data['details'] is Map<String, dynamic>
              ? data['details'] as Map<String, dynamic>
              : null,
        );
      }
      return data;
    } on AdminApiException {
      rethrow;
    } catch (_) {
      throw const AdminApiException('service_unavailable');
    }
  }

  Future<Map<String, dynamic>> getDashboard() => _request('GET', 'dashboard');
  Future<Map<String, dynamic>> getMembers({
    String? cursor,
    String query = '',
    String field = 'fullName',
    String status = '',
  }) => _request(
    'GET',
    'members',
    query: {'q': query, 'field': field, 'status': status, 'cursor': ?cursor},
  );
  Future<Map<String, dynamic>> upload(String name, Uint8List bytes) =>
      _request('POST', 'members/import/upload', fileName: name, bytes: bytes);
  Future<Map<String, dynamic>> preview(
    String uploadId,
    String sheetName,
    Map<String, int> mapping,
  ) => _request(
    'POST',
    'members/import/preview',
    body: {'uploadId': uploadId, 'sheetName': sheetName, 'mapping': mapping},
  );
  Future<Map<String, dynamic>> confirmImport(
    String importId,
    bool updateExisting,
  ) => _request(
    'POST',
    'members/import/confirm',
    body: {'importId': importId, 'updateExisting': updateExisting},
  );
  Future<Map<String, dynamic>> resumeImport(String id) =>
      _request('GET', 'members/import/$id/resume');
  Future<Map<String, dynamic>> getHistory() =>
      _request('GET', 'members/import/history');
  Future<Map<String, dynamic>> getReport(String id) =>
      _request('GET', 'members/import/$id/report');
  Future<Map<String, dynamic>> updateMember(
    String id,
    Map<String, dynamic> fields,
  ) => _request('PATCH', 'members/$id', body: fields);
  Future<Map<String, dynamic>> renew(
    String id,
    int days,
    String requestId, {
    String? planId,
  }) => _request(
    'POST',
    'members/$id/renew',
    body: {'days': days, 'requestId': requestId, 'planId': ?planId},
  );
  Future<Map<String, dynamic>> setStatus(String id, String status) =>
      _request('POST', 'members/$id/status', body: {'status': status});
  Future<Map<String, dynamic>> createMember(Map<String, dynamic> fields) =>
      _request('POST', 'members', body: fields);
  Future<Map<String, dynamic>> deleteMember(String id) =>
      _request('DELETE', 'members/$id');
  Future<Map<String, dynamic>> resetCode(String id) =>
      _request('POST', 'members/$id/reset-code', body: {});
  Future<Map<String, dynamic>> getPlans() => _request('GET', 'plans');
  Future<Map<String, dynamic>> publishAnnouncement(Map<String, dynamic> data) =>
      _request('POST', 'announcements', body: data);
  Future<Map<String, dynamic>> savePlan(String id, Map<String, dynamic> plan) =>
      _request('PUT', 'plans/$id', body: plan);
  Future<Map<String, dynamic>> getRenewals(String id, {String? cursor}) =>
      _request('GET', 'members/$id/renewals', query: {'cursor': ?cursor});
  Future<Map<String, dynamic>> getTrainers({
    String query = '',
    String? cursor,
  }) => _request('GET', 'trainers', query: {'q': query, 'cursor': ?cursor});
  Future<Map<String, dynamic>> createTrainer(String name, String email) =>
      _request('POST', 'trainers', body: {'fullName': name, 'email': email});
  Future<Map<String, dynamic>> getTrainer(String uid) =>
      _request('GET', 'trainers/$uid');
  Future<Map<String, dynamic>> setTrainerActive(String uid, bool active) =>
      _request('POST', 'trainers/$uid/active', body: {'active': active});
  Future<Map<String, dynamic>> sendTrainerSetup(String uid, String locale) =>
      _request('POST', 'trainers/$uid/setup-email', body: {'locale': locale});
  Future<Map<String, dynamic>> getTrainerProfile() =>
      _request('GET', 'profile', scope: 'trainer');
}
