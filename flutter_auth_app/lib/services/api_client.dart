import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  static const _configuredBaseUrl = String.fromEnvironment('AUTH_API_BASE_URL');

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      return _configuredBaseUrl;
    }

    if (kIsWeb) {
      return 'http://localhost:8080/api/auth';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api/auth';
    }

    return 'http://localhost:8080/api/auth';
  }

  static final Dio client = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: const {'Content-Type': 'application/json', 'Accept': '*/*'},
    ),
  );
}
