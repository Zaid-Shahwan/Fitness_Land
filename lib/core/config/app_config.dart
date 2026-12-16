import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();
  static const _configuredUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );
  static String get apiBaseUrl {
    final uri = Uri.tryParse(_configuredUrl);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment ||
        !['http', 'https'].contains(uri.scheme) ||
        (kReleaseMode && uri.scheme != 'https')) {
      throw StateError(
        'Set API_BASE_URL to a valid HTTPS backend URL for release builds.',
      );
    }
    return _configuredUrl;
  }
}
