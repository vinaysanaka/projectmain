import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_auth_app/services/document_service.dart';

void main() {
  test('posts conversions to the backend document endpoint', () async {
    final api = Dio(BaseOptions(baseUrl: 'http://localhost:8080'));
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
                'id': 1,
                'title': 'sample',
                'pageCount': 1,
                'fileSize': 100,
                'createdAt': '2026-11-30T00:00:00',
              },
            ),
          );
        },
      ),
    );

    await DocumentService(
      api: api,
    ).convertFile(fileName: 'sample.txt', fileBytes: Uint8List.fromList([65]));

    expect(request?.method, 'POST');
    expect(
      request?.uri.toString(),
      'http://localhost:8080/api/documents/convert',
    );
    api.close();
  });

  test('sends multiple selected files as repeated multipart fields', () async {
    final api = Dio(BaseOptions(baseUrl: 'http://localhost:8080'));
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
                'id': 2,
                'title': 'cover_combined',
                'pageCount': 2,
                'fileSize': 200,
                'createdAt': '2026-11-30T00:00:00',
              },
            ),
          );
        },
      ),
    );

    await DocumentService(api: api).convertFiles(
      files: [
        DocumentUploadFile(
          fileName: 'cover.jpg',
          bytes: Uint8List.fromList([1, 2]),
        ),
        DocumentUploadFile(
          fileName: 'notes.txt',
          bytes: Uint8List.fromList([3, 4]),
        ),
      ],
    );

    final form = request?.data as FormData;
    expect(form.files.map((entry) => entry.key), ['files', 'files']);
    expect(form.files.map((entry) => entry.value.filename), [
      'cover.jpg',
      'notes.txt',
    ]);
    api.close();
  });

  test('rejects selecting more than twenty files', () async {
    final api = Dio(BaseOptions(baseUrl: 'http://localhost:8080'));
    final files = List.generate(
      21,
      (index) => DocumentUploadFile(
        fileName: 'file-$index.txt',
        bytes: Uint8List.fromList([65]),
      ),
    );

    await expectLater(
      DocumentService(api: api).convertFiles(files: files),
      throwsA(
        isA<DocumentConversionException>().having(
          (error) => error.message,
          'message',
          'Select no more than 20 files at a time.',
        ),
      ),
    );
    api.close();
  });

  test('explains API connection errors with the configured URL', () async {
    final api = Dio(BaseOptions(baseUrl: 'http://192.168.1.20:8080'));
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            ),
          );
        },
      ),
    );
    final service = DocumentService(api: api);

    await expectLater(
      service.convertFile(
        fileName: 'sample.jpg',
        fileBytes: Uint8List.fromList([1]),
      ),
      throwsA(
        isA<DocumentConversionException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('http://192.168.1.20:8080'),
            contains('physical phone'),
            contains('Android emulator'),
          ),
        ),
      ),
    );
    api.close();
  });

  test(
    'shows server errors that can indicate database or storage failure',
    () async {
      final api = Dio(BaseOptions(baseUrl: 'http://localhost:8080'));
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 500,
                  data: {'message': 'Database unavailable'},
                ),
              ),
            );
          },
        ),
      );
      final service = DocumentService(api: api);

      await expectLater(
        service.convertFile(
          fileName: 'sample.jpg',
          fileBytes: Uint8List.fromList([1]),
        ),
        throwsA(
          isA<DocumentConversionException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('server could not save the PDF'),
              contains('Database unavailable'),
            ),
          ),
        ),
      );
      api.close();
    },
  );
}
