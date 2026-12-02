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
        if (mounted) {
          _pickFile();
        }
      });
    }
  }

  // --------------------------------------------------
  // PICK FILES
  // --------------------------------------------------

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

      setState(() {
        _selectedFiles = selectedFiles;
      });
    } catch (error) {
      _showMessage('Could not select the file: $error');
    }
  }

  // --------------------------------------------------
  // SCAN DOCUMENT
  // --------------------------------------------------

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

      if (!mounted) return;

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

  // --------------------------------------------------
  // CONVERT FILES TO PDF
  // --------------------------------------------------

  Future<void> _convertFile() async {
    final files = _selectedFiles;

    if (files.isEmpty) {
      _showMessage('Scan or select a file before converting.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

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
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // SHOW MESSAGE
  // --------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // --------------------------------------------------
  // FORMAT FILE SIZE
  // --------------------------------------------------

  String _formatSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // --------------------------------------------------
  // FILE ICON
  // --------------------------------------------------

  IconData _getFileIcon(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();

    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;

      case 'png':
      case 'jpg':
      case 'jpeg':
        return Icons.image_rounded;

      case 'txt':
        return Icons.description_rounded;

      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  // --------------------------------------------------
  // SCAN AND UPLOAD ACTION CARDS
  // --------------------------------------------------

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: 155,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: primary
                  ? const LinearGradient(
                      colors: [Color(0xFF2878F0), Color(0xFF6550D9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: primary ? null : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: primary
                  ? null
                  : Border.all(color: const Color(0xFFE5E8F2)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  size: 35,
                  color: primary ? Colors.white : const Color(0xFF5546C7),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primary ? Colors.white : const Color(0xFF20243A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: primary
                            ? Colors.white.withValues(alpha: 0.85)
                            : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SELECTED FILES SECTION
  // --------------------------------------------------

  Widget _buildSelectedFilesSection() {
    final totalSize = _selectedFiles.fold<int>(
      0,
      (total, file) => total + file.bytes.length,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8EAF3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.folder_copy_rounded,
                color: Color(0xFF5145C7),
                size: 25,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Selected Files',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                '${_selectedFiles.length} files',
                style: const TextStyle(
                  color: Color(0xFF5145C7),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            '${_formatSize(totalSize)} total size',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),

          const Divider(height: 25),

          ..._selectedFiles.map(
            (file) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECEBFF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _getFileIcon(file.fileName),
                      color: const Color(0xFF5145C7),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatSize(file.bytes.length),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            setState(() {
                              _selectedFiles.remove(file);
                            });
                          },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.redAccent,
                    ),
                    tooltip: 'Remove file',
                  ),
                ],
              ),
            ),
          ),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _isLoading
                  ? null
                  : () {
                      setState(() {
                        _selectedFiles.clear();
                      });
                    },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Clear all'),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY FILES SECTION
  // --------------------------------------------------

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5E8F2)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              color: Color(0xFFECEBFF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.insert_drive_file_outlined,
              color: Color(0xFF5145C7),
              size: 35,
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'No files selected yet',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),

          const SizedBox(height: 6),

          Text(
            'Scan a document or upload files to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // MAIN SCREEN UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),

      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6FC),
        elevation: 0,
        leading: const BackButton(color: Color(0xFF252943)),
        title: const Text(
          'Create PDF',
          style: TextStyle(
            color: Color(0xFF252943),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
          children: [
            // ------------------------------------------
            // GRADIENT WELCOME BANNER
            // ------------------------------------------

            Container(
              height: 185,
              padding: const EdgeInsets.all(22),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF2878F0),
                    Color(0xFF5145C7),
                    Color(0xFF382B91),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(25),
              ),
              child: Stack(
                children: [
                  // Decorative circle 1
                  Positioned(
                    right: -25,
                    top: -45,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.09),
                      ),
                    ),
                  ),

                  // Decorative circle 2
                  Positioned(
                    right: 25,
                    bottom: -65,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 2,
                        ),
                      ),
                    ),
                  ),

                  // Banner content
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 38,
                      ),

                      const Spacer(),

                      const Text(
                        'Your documents,\nready as PDFs!',
                        style: TextStyle(
                          fontSize: 23,
                          height: 1.3,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Text(
                        'Scan, upload and convert in seconds.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ------------------------------------------
            // CHOOSE AN OPTION
            // ------------------------------------------
            const Text(
              'Choose an option',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF252943),
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                _buildActionCard(
                  icon: Icons.document_scanner_rounded,
                  title: 'Scan Document',
                  subtitle: 'Use your camera',
                  primary: true,
                  onTap: _scanDocument,
                ),

                const SizedBox(width: 14),

                _buildActionCard(
                  icon: Icons.cloud_upload_rounded,
                  title: 'Upload Files',
                  subtitle: 'Choose from device',
                  onTap: _pickFile,
                ),
              ],
            ),

            const SizedBox(height: 28),

            // ------------------------------------------
            // SELECTED FILES OR EMPTY STATE
            // ------------------------------------------
            if (_selectedFiles.isNotEmpty)
              _buildSelectedFilesSection()
            else
              _buildEmptyState(),

            const SizedBox(height: 25),

            // ------------------------------------------
            // CONVERT TO PDF BUTTON
            // ------------------------------------------
            SizedBox(
              height: 58,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _selectedFiles.isEmpty || _isLoading
                      ? null
                      : const LinearGradient(
                          colors: [Color(0xFF2878F0), Color(0xFF5145C7)],
                        ),

                  color: _selectedFiles.isEmpty || _isLoading
                      ? Colors.grey.shade300
                      : null,

                  borderRadius: BorderRadius.circular(17),

                  boxShadow: _selectedFiles.isEmpty || _isLoading
                      ? []
                      : [
                          BoxShadow(
                            color: const Color(0xFF5145C7)
                                .withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                ),

                child: FilledButton.icon(
                  onPressed: _isLoading || _selectedFiles.isEmpty
                      ? null
                      : _convertFile,

                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),

                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded),

                  label: Text(
                    _isLoading ? 'Converting...' : 'Convert to PDF',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 15),

            // ------------------------------------------
            // FOOTER
            // ------------------------------------------
            Center(
              child: Text(
                'Your documents are organized in My PDFs',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
