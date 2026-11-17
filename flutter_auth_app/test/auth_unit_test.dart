import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_auth_app/services/auth_service.dart';

void main() {
  late Dio api;
  late AuthService authService;

  setUp(() {
    api = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/auth'));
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
              Response<String>(
                requestOptions: options,
                statusCode: 201,
                data: 'User registered successfully!',
              ),
            );
          },
        ),
      );

      final message = await authService.registerUser(
        '  person@example.com ',
        'correct-horse',
      );

      expect(message, 'User registered successfully!');
      expect(request?.path, '/register');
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
            Response<String>(
              requestOptions: options,
              statusCode: 200,
              data: 'Login successful! Welcome person@example.com',
            ),
          );
        },
      ),
    );

    final message = await authService.loginUser(
      'person@example.com',
      ' pass word ',
    );

    expect(message, 'Login successful! Welcome person@example.com');
    expect(request?.path, '/login');
    expect(request?.uri.toString(), 'http://localhost:8080/api/auth/login');
    expect(request?.data['password'], ' pass word ');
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
