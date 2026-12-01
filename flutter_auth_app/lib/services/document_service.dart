import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../core/api_client.dart';
import '../models/document_model.dart';

const maxFilesPerConversion = 20;
const maxFileSizeBytes = 20 * 1024 * 1024;
const maxTotalUploadBytes = 99 * 1024 * 1024;

class DocumentUploadFile {
  const DocumentUploadFile({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;
}

class DocumentConversionException implements Exception {
  const DocumentConversionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DocumentService {
  DocumentService({Dio? api}) : _api = api ?? ApiClient.client;

  final Dio _api;

  Future<List<DocumentModel>> getMyDocuments() async {
    final response = await _api.get<List<dynamic>>('/api/documents');
    final data = response.data;
    if (data == null) {
      throw const FormatException('The document server returned no documents.');
    }
    return data
        .map(
          (document) => DocumentModel.fromJson(
            Map<String, dynamic>.from(document as Map),
          ),
        )
        .toList();
  }

  Future<DocumentModel> convertFile({
    required String fileName,
    required Uint8List fileBytes,
  }) {
    return convertFiles(
      files: [DocumentUploadFile(fileName: fileName, bytes: fileBytes)],
    );
  }

  Future<DocumentModel> convertFiles({
    required List<DocumentUploadFile> files,
  }) async {
    if (files.isEmpty) {
      throw const DocumentConversionException('Select at least one file.');
    }
    if (files.length > maxFilesPerConversion) {
      throw const DocumentConversionException(
        'Select no more than 20 files at a time.',
      );
    }

    final form = FormData();
    var totalBytes = 0;
    for (final file in files) {
      if (file.fileName.trim().isEmpty || file.bytes.isEmpty) {
        throw const DocumentConversionException(
          'A selected file is empty or has no name.',
        );
      }
      if (file.bytes.length > maxFileSizeBytes) {
        throw const DocumentConversionException(
          'Each file must be 20 MB or smaller.',
        );
      }
      totalBytes += file.bytes.length;
      if (totalBytes > maxTotalUploadBytes) {
        throw const DocumentConversionException(
          'The combined upload must be under 99 MB.',
        );
      }
      form.files.add(
        MapEntry(
          'files',
          MultipartFile.fromBytes(file.bytes, filename: file.fileName),
        ),
      );
    }

    late Response<Map<String, dynamic>> response;
    try {
      response = await _api.post<Map<String, dynamic>>(
        '/api/documents/convert',
        data: form,
        options: Options(
          sendTimeout: const Duration(minutes: 2),
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
    } on DioException catch (error) {
      throw DocumentConversionException(_conversionErrorMessage(error));
    }

    final data = response.data;
    if (data == null) {
      throw const FormatException('The document server returned no result.');
    }
    return DocumentModel.fromJson(data);
  }

  String _conversionErrorMessage(DioException error) {
    final status = error.response?.statusCode;
    final serverMessage = _serverMessage(error.response?.data);

    if (status == 401 || status == 403) {
      return 'Your session has expired. Log in again, then retry the conversion.';
    }
    if (status == 413) {
      return 'The upload exceeds the server limit (20 MB per file, 100 MB total).';
    }
    if (status == 400) {
      return serverMessage ??
          'The file is invalid or unsupported. Choose a PDF, PNG, JPG, JPEG, '
              'or TXT file.';
    }
    if (status != null && status >= 500) {
      return serverMessage == null
          ? 'The server could not save the PDF. Check the backend, MySQL '
                'database, and uploads folder, then retry.'
          : 'The server could not save the PDF: $serverMessage';
    }
    if (error.response == null &&
        (error.type == DioExceptionType.connectionError ||
            error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.sendTimeout ||
            error.type == DioExceptionType.receiveTimeout)) {
      return 'Cannot reach the document API at ${_api.options.baseUrl}. '
          'Start the backend and check the API URL and network connection. '
          "On a physical phone, use your computer's Wi-Fi IP address; "
          '10.0.2.2 is for the Android emulator.';
    }

    return status == null
        ? 'The document request failed. Check the API connection and retry.'
        : 'The document API returned HTTP $status'
              '${serverMessage == null ? '.' : ': $serverMessage'}';
  }

  String? _serverMessage(dynamic data) {
    if (data is String && data.trim().isNotEmpty) return data.trim();
    if (data is Map) {
      for (final key in ['detail', 'message', 'error', 'title']) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    return null;
  }

  Future<File> downloadPdf(DocumentModel document) async {
    final bytes = await _fetchPdf(document);
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/${document.title}.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<String?> exportPdf(DocumentModel document) async {
    final bytes = await _fetchPdf(document);
    return FilePicker.saveFile(
      dialogTitle: 'Save PDF',
      fileName: '${document.title}.pdf',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      bytes: bytes,
    );
  }

  Future<void> printPdf(DocumentModel document) async {
    final bytes = await _fetchPdf(document);
    await Printing.layoutPdf(
      name: '${document.title}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  Future<void> sharePdf(DocumentModel document) async {
    final bytes = await _fetchPdf(document);
    await Printing.sharePdf(bytes: bytes, filename: '${document.title}.pdf');
  }

  Future<Uint8List> _fetchPdf(DocumentModel document) async {
    final response = await _api.get<List<int>>(
      '/api/documents/${document.id}/download',
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('The downloaded PDF is empty.');
    }
    return Uint8List.fromList(bytes);
  }

  Future<void> deleteDocument(int id) async {
    await _api.delete<void>('/api/documents/$id');
  }
}
