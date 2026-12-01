import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'token_storage.dart';

class ApiClient {
  static const _configuredBaseUrl = String.fromEnvironment('AUTH_API_BASE_URL');

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      if (kReleaseMode &&
          Uri.tryParse(_configuredBaseUrl)?.scheme.toLowerCase() != 'https') {
        throw StateError(
          'Release builds require AUTH_API_BASE_URL to use HTTPS.',
        );
      }
      return _configuredBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    }
    if (kReleaseMode) {
      throw StateError(
        'Set AUTH_API_BASE_URL to the deployed HTTPS API before building '
        'a release.',
      );
    }
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  static final Dio client = _createDio();

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: const {'Content-Type': 'application/json', 'Accept': '*/*'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await TokenStorage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );

    return dio;
  }
}
