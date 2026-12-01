import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_auth_app/core/api_client.dart';
import 'package:flutter_auth_app/core/token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('adds the saved JWT to API requests', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStorage.saveToken('test-jwt');

    RequestOptions? request;
    ApiClient.client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(
            Response<List<dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: const [],
            ),
          );
        },
      ),
    );

    await ApiClient.client.get<List<dynamic>>('/api/documents');

    expect(request?.headers['Authorization'], 'Bearer test-jwt');
    expect(request?.uri.path, '/api/documents');
  });
}
