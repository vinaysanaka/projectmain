import 'package:dio/dio.dart';

import 'api_client.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService {
  AuthService({Dio? api}) : _api = api ?? ApiClient.client;

  final Dio _api;

  Future<String> registerUser(String email, String password) {
    return _post('/register', email, password);
  }

  Future<String> loginUser(String email, String password) {
    return _post('/login', email, password);
  }

  Future<String> _post(String path, String email, String password) async {
    try {
      final response = await _api.post<String>(
        path,
        data: {'email': email.trim(), 'password': password},
      );
      return response.data ?? 'Request completed successfully.';
    } on DioException catch (error) {
      final responseData = error.response?.data;
      if (responseData is String && responseData.trim().isNotEmpty) {
        throw AuthException(responseData.trim());
      }

      if (responseData is Map) {
        for (final key in ['detail', 'message', 'error', 'title']) {
          final message = responseData[key];
          if (message is String && message.trim().isNotEmpty) {
            throw AuthException(message.trim());
          }
        }
      }

      if (error.response == null) {
        throw const AuthException(
          'Could not connect to the authentication server. Check that the '
          'backend is running and the API URL is reachable.',
        );
      }

      throw AuthException(
        'The authentication server returned an unexpected response '
        '(${error.response?.statusCode ?? 'unknown status'}).',
      );
    }
  }
}
