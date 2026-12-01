import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_auth_app/core/token_storage.dart';
import 'package:flutter_auth_app/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dio api;
  late AuthService authService;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    api = Dio(BaseOptions(baseUrl: 'http://localhost:8080'));
    authService = AuthService(api: api);
  });

  tearDown(() {
    api.close();
  });

  test(
    'registration posts credentials and returns the backend message',
    () async {
      RequestOptions? request;
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            request = options;
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 201,
                data: {
                  'token': 'registration-token-must-not-be-saved',
                  'email': 'person@example.com',
                  'message': 'User registered successfully!',
                },
              ),
            );
          },
        ),
      );

      final response = await authService.registerUser(
        '  person@example.com ',
        'correct-horse',
      );

      expect(response.message, 'User registered successfully!');
      expect(await TokenStorage.getToken(), isNull);
      expect(request?.path, '/api/auth/register');
      expect(request?.method, 'POST');
      expect(
        request?.uri.toString(),
        'http://localhost:8080/api/auth/register',
      );
      expect(request?.data, {
        'email': 'person@example.com',
        'password': 'correct-horse',
      });
    },
  );

  test('login posts to the backend and returns its success message', () async {
    RequestOptions? request;
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'token': 'login-token',
                'email': 'person@example.com',
                'message': 'Login successful!',
              },
            ),
          );
        },
      ),
    );

    final response = await authService.loginUser(
      'person@example.com',
      ' pass word ',
    );

    expect(response.message, 'Login successful!');
    expect(await TokenStorage.getToken(), 'login-token');
    expect(request?.path, '/api/auth/login');
    expect(request?.uri.toString(), 'http://localhost:8080/api/auth/login');
    expect(request?.data['password'], ' pass word ');
  });

  test('login rejects a successful response without a token', () async {
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'email': 'person@example.com',
                'message': 'Login successful!',
              },
            ),
          );
        },
      ),
    );

    await expectLater(
      authService.loginUser('person@example.com', 'correct-horse'),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'The authentication server did not return a login token.',
        ),
      ),
    );
  });

  test('restores the email from a saved JWT that has not expired', () async {
    final token = _jwtFor(
      subject: 'person@example.com',
      expiresAt: DateTime.utc(2030).millisecondsSinceEpoch ~/ 1000,
    );
    await TokenStorage.saveToken(token);

    expect(await authService.restoreSessionEmail(), 'person@example.com');
    expect(await TokenStorage.getToken(), token);
  });

  test('clears a saved JWT that has expired', () async {
    final token = _jwtFor(
      subject: 'person@example.com',
      expiresAt: DateTime.utc(2020).millisecondsSinceEpoch ~/ 1000,
    );
    await TokenStorage.saveToken(token);

    expect(await authService.restoreSessionEmail(), isNull);
    expect(await TokenStorage.getToken(), isNull);
  });

  test(
    'server errors are surfaced as readable authentication errors',
    () async {
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response<String>(
                  requestOptions: options,
                  statusCode: 409,
                  data: 'Error: Email is already in use!',
                ),
              ),
            );
          },
        ),
      );

      await expectLater(
        authService.registerUser('person@example.com', 'correct-horse'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Error: Email is already in use!',
          ),
        ),
      );
    },
  );
}

String _jwtFor({required String subject, required int expiresAt}) {
  String encodeSegment(String value) =>
      base64Url.encode(utf8.encode(value)).replaceAll('=', '');

  return '${encodeSegment('{"alg":"HS256","typ":"JWT"}')}'
      '.${encodeSegment('{"sub":"$subject","exp":$expiresAt}')}.signature';
}
