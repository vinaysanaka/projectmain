import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

import '../services/document_service.dart';

class ScannerPreviewScreen extends StatefulWidget {
  const ScannerPreviewScreen({super.key, this.openFilePickerOnStart = false});

  final bool openFilePickerOnStart;

  @override
  State<ScannerPreviewScreen> createState() => _ScannerPreviewScreenState();
}

class _ScannerPreviewScreenState extends State<ScannerPreviewScreen> {
  final DocumentService _documentService = DocumentService();
  List<DocumentUploadFile> _selectedFiles = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.openFilePickerOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFile();
      });
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg', 'txt'],
        allowMultiple: true,
        withData: true,
      );
      if (result == null) return;

      if (result.files.length > maxFilesPerConversion) {
        _showMessage(
          'Select no more than $maxFilesPerConversion files at a time.',
        );
        return;
      }

      final totalSize = result.files.fold<int>(
        0,
        (total, file) => total + file.size,
      );
      if (result.files.any((file) => file.size > maxFileSizeBytes)) {
        _showMessage('Each file must be 20 MB or smaller.');
        return;
      }
      if (totalSize > maxTotalUploadBytes) {
        _showMessage('The combined upload must be under 99 MB.');
        return;
      }

      final selectedFiles = <DocumentUploadFile>[];
      for (final file in result.files) {
        final bytes =
            file.bytes ??
            (file.path == null ? null : await File(file.path!).readAsBytes());
        if (bytes == null || bytes.isEmpty) {
          _showMessage('Could not read ${file.name}. Select the files again.');
          return;
        }
        selectedFiles.add(
          DocumentUploadFile(fileName: file.name, bytes: bytes),
        );
      }
      if (!mounted) return;
      setState(() => _selectedFiles = selectedFiles);
    } catch (error) {
      _showMessage('Could not select the file: $error');
    }
  }

  Future<void> _scanDocument() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      _showMessage('Document scanning is currently available on Android.');
      return;
    }

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormat: DocumentFormat.pdf,
        pageLimit: 20,
        mode: ScannerMode.full,
        isGalleryImport: true,
      ),
    );
    try {
      final result = await scanner.scanDocument();
      final pdfPath = result.pdf?.uri;
      if (pdfPath == null || pdfPath.isEmpty) return;

      final bytes = await File(pdfPath).readAsBytes();
      if (bytes.isEmpty) {
        _showMessage('The scanner returned an empty PDF.');
        return;
      }
      setState(() {
        _selectedFiles = [
          DocumentUploadFile(fileName: 'scanned_document.pdf', bytes: bytes),
        ];
      });
    } catch (error) {
      _showMessage('Could not scan the document: $error');
    } finally {
      await scanner.close();
    }
  }

  Future<void> _convertFile() async {
    final files = _selectedFiles;
    if (files.isEmpty) {
      _showMessage('Scan or select a file before converting.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final document = await _documentService.convertFiles(files: files);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${document.title}.pdf saved to My PDFs.')),
      );
      Navigator.pop(context, true);
    } on DocumentConversionException catch (error) {
      _showMessage(error.message);
    } on DioException catch (error) {
      _showMessage('The document request failed: ${error.message}');
    } catch (error) {
      _showMessage('Could not prepare the file for conversion: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Create a PDF'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Scan a paper or upload a file',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Create one PDF from a scan or up to $maxFilesPerConversion '
              'PDF, image, or text files. '
              'The file picker can browse phone folders and cloud locations '
              'such as Google Drive. Open its menu to switch between them.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _scanDocument,
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scan document'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _pickFile,
              icon: const Icon(Icons.upload_file),
              label: const Text('Select up to 20 files'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            ),
            const SizedBox(height: 20),
            if (_selectedFiles.isNotEmpty)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.folder_copy_outlined),
                      title: Text('${_selectedFiles.length} file(s) selected'),
                      subtitle: Text(
                        '${_formatSize(_selectedFiles.fold<int>(0, (total, file) => total + file.bytes.length))} total',
                      ),
                      trailing: IconButton(
                        tooltip: 'Clear selected files',
                        onPressed: _isLoading
                            ? null
                            : () => setState(() => _selectedFiles = []),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    ..._selectedFiles.map(
                      (file) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.insert_drive_file_outlined),
                        title: Text(
                          file.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(_formatSize(file.bytes.length)),
                        trailing: IconButton(
                          tooltip: 'Remove ${file.fileName}',
                          onPressed: _isLoading
                              ? null
                              : () => setState(
                                  () => _selectedFiles = _selectedFiles
                                      .where((selected) => selected != file)
                                      .toList(),
                                ),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isLoading || _selectedFiles.isEmpty
                  ? null
                  : _convertFile,
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined),
              label: Text(_isLoading ? 'Converting…' : 'Convert to PDF'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
