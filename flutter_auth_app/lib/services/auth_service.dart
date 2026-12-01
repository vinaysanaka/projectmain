import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/token_storage.dart';
import '../models/auth_response.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AuthService {
  AuthService({Dio? api}) : _api = api ?? ApiClient.client;

  final Dio _api;

  Future<String?> restoreSessionEmail() async {
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) return null;

    final email = emailFromUnexpiredJwt(token);
    if (email == null) {
      await TokenStorage.clearToken();
    }
    return email;
  }

  Future<AuthResponse> registerUser(String email, String password) {
    return _post('/api/auth/register', email, password, saveToken: false);
  }

  String? emailFromUnexpiredJwt(String token, {DateTime? now}) {
    final parts = token.split('.');
    if (parts.length != 3 || parts.any((part) => part.isEmpty)) return null;

    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map) return null;

      final subject = payload['sub'];
      final expirySeconds = payload['exp'];
      if (subject is! String ||
          subject.trim().isEmpty ||
          expirySeconds is! num ||
          !expirySeconds.isFinite) {
        return null;
      }

      final currentSeconds =
          (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch / 1000;
      return expirySeconds > currentSeconds ? subject.trim() : null;
    } on FormatException {
      return null;
    }
  }

  Future<AuthResponse> loginUser(String email, String password) async {
    final response = await _post(
      '/api/auth/login',
      email,
      password,
      saveToken: true,
    );
    if (response.token.isEmpty) {
      throw const AuthException(
        'The authentication server did not return a login token.',
      );
    }
    return response;
  }

  Future<void> logout() async {
    await TokenStorage.clearToken();
  }

  Future<AuthResponse> _post(
    String path,
    String email,
    String password, {
    required bool saveToken,
  }) async {
    try {
      final response = await _api.post<dynamic>(
        path,
        data: {'email': email.trim(), 'password': password},
      );

      final data = response.data;
      if (data == null) {
        throw const AuthException('Empty response received from server.');
      }

      final authResponse = data is Map
          ? AuthResponse.fromJson(Map<String, dynamic>.from(data))
          : data is String
          ? AuthResponse.fromMessage(data)
          : throw const AuthException(
              'The authentication server returned an unexpected response.',
            );
      if (saveToken && authResponse.token.isNotEmpty) {
        await TokenStorage.saveToken(authResponse.token);
      }

      return authResponse;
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
