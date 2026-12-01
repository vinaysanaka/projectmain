import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../models/document_model.dart';
import '../services/document_service.dart';
import 'login_screen.dart';
import 'scanner_preview_screen.dart';
import '../services/auth_service.dart';

class WelcomeScreen extends StatefulWidget {
  final String? email; // Optional email parameter

  const WelcomeScreen({super.key, this.email});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with WidgetsBindingObserver {
  final DocumentService _documentService = DocumentService();
  List<DocumentModel> _documents = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDocuments();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSessionAfterResume();
    }
  }

  Future<void> _checkSessionAfterResume() async {
    try {
      final email = await AuthService().restoreSessionEmail();
      if (email != null || !mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not verify the login session: $error')),
      );
    }
  }

  Future<void> _loadDocuments() async {
    setState(() => _isLoading = true);
    try {
      final docs = await _documentService.getMyDocuments();
      if (mounted) {
        setState(() {
          _documents = docs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load documents: $e')));
      }
    }
  }

  Future<void> _printDocument(DocumentModel doc) async {
    try {
      await _documentService.printPdf(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Print failed: $e')));
    }
  }

  Future<void> _shareDocument(DocumentModel doc) async {
    try {
      await _documentService.sharePdf(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Share failed: $e')));
    }
  }

  Future<void> _openDocument(DocumentModel doc) async {
    try {
      final file = await _documentService.downloadPdf(doc);
      if (!mounted) return;
      await OpenFilex.open(file.path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open PDF: $e')));
    }
  }

  Future<void> _downloadDocument(DocumentModel doc) async {
    try {
      final path = await _documentService.exportPdf(doc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? 'Download cancelled.'
                : 'Saved ${doc.title}.pdf${path.isEmpty ? '' : ' to $path'}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Download failed: $e')));
    }
  }

  Future<void> _deleteDocument(DocumentModel doc) async {
    try {
      await _documentService.deleteDocument(doc.id);
      await _loadDocuments();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  Future<void> _createDocument() async {
    await _openDocumentScreen();
  }

  Future<void> _uploadDocument() async {
    await _openDocumentScreen(openFilePickerOnStart: true);
  }

  Future<void> _openDocumentScreen({bool openFilePickerOnStart = false}) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ScannerPreviewScreen(openFilePickerOnStart: openFilePickerOnStart),
      ),
    );
    if (created == true && mounted) await _loadDocuments();
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildDashboard();
  }

  Widget _buildDashboard() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My PDFs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDocuments,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _createDocument,
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Scan document'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _uploadDocument,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Upload from device'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadDocuments,
                    child: _documents.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 100),
                              Icon(
                                Icons.folder_open,
                                size: 72,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              const Center(
                                child: Text(
                                  'No PDFs yet',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Center(
                                child: Text(
                                  'Scan a document or upload a PDF, image, or '
                                  'text file from your device.',
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _documents.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final doc = _documents[index];
                              return Card(
                                elevation: 2,
                                child: ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Colors.redAccent,
                                    child: Icon(
                                      Icons.picture_as_pdf,
                                      color: Colors.white,
                                    ),
                                  ),
                                  title: Text(
                                    '${doc.title}.pdf',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${doc.formattedDate}\n'
                                    '${doc.pageCount} page(s) • ${doc.formattedSize}',
                                  ),
                                  onTap: () => _openDocument(doc),
                                  isThreeLine: true,
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (action) {
                                      if (action == 'print') {
                                        _printDocument(doc);
                                      } else if (action == 'share') {
                                        _shareDocument(doc);
                                      } else if (action == 'download') {
                                        _downloadDocument(doc);
                                      } else if (action == 'delete') {
                                        _deleteDocument(doc);
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'print',
                                        child: Row(
                                          children: [
                                            Icon(Icons.print_outlined),
                                            SizedBox(width: 12),
                                            Text('Print'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'share',
                                        child: Row(
                                          children: [
                                            Icon(Icons.share_outlined),
                                            SizedBox(width: 12),
                                            Text('Share'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'download',
                                        child: Row(
                                          children: [
                                            Icon(Icons.download),
                                            SizedBox(width: 12),
                                            Text('Download'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete_outline),
                                            SizedBox(width: 12),
                                            Text('Delete'),
                                          ],
                                        ),
                                      ),
                                    ],
                                    icon: const Icon(Icons.more_vert),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
