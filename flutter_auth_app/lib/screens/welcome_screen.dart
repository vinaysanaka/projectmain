import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../models/document_model.dart';
import '../services/document_service.dart';
import 'login_screen.dart';
import 'scanner_preview_screen.dart';
import '../services/auth_service.dart';

class WelcomeScreen extends StatefulWidget {
  final String? email;

  const WelcomeScreen({super.key, this.email});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with WidgetsBindingObserver {
  final DocumentService _documentService = DocumentService();
  List<DocumentModel> _documents = [];
  bool _isLoading = true;
  String _searchQuery = '';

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
    const navy = Color(0xFF172B4D);
    const blue = Color(0xFF315FEA);

    final filteredDocuments = _documents.where((doc) {
      return doc.title.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    final totalPages = _documents.fold<int>(
      0,
      (total, doc) => total + doc.pageCount,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 20,

        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DocuScan',
              style: TextStyle(
                color: navy,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Your documents, all in one place',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),

        actions: [
          IconButton(
            onPressed: _loadDocuments,
            icon: const Icon(Icons.refresh_rounded, color: navy),
          ),

          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: navy),
            onSelected: (value) {
              if (value == 'logout') {
                _logout();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 10),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),

      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _loadDocuments,

          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),

            children: [
              // Welcome section

              const Text(
                'Welcome Back!',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Scan, convert and manage your documents easily.',
                style: TextStyle(color: Colors.black54, fontSize: 14),
              ),

              const SizedBox(height: 22),

              // Scan banner
              Container(
                padding: const EdgeInsets.all(20),

                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF315FEA), Color(0xFF6848D8)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: blue.withValues(alpha: 0.20),
                      blurRadius: 15,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Icon(
                      Icons.document_scanner_rounded,
                      color: Colors.white,
                      size: 42,
                    ),

                    const SizedBox(height: 15),

                    const Text(
                      'Turn Paper into PDF',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 7),

                    const Text(
                      'Scan documents or upload files '
                      'and convert them into PDF.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),

                    const SizedBox(height: 20),

                    Wrap(
                      spacing: 10,
                      runSpacing: 10,

                      children: [
                        ElevatedButton.icon(
                          onPressed: _createDocument,
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Scan Document'),

                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: blue,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 13,
                            ),
                          ),
                        ),

                        OutlinedButton.icon(
                          onPressed: _uploadDocument,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Upload File'),

                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              // Statistics
              const Text(
                'Your Overview',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Total PDFs',
                      _isLoading ? '—' : '${_documents.length}',
                      Icons.picture_as_pdf,
                      Colors.red,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _buildStatCard(
                      'Total Pages',
                      _isLoading ? '—' : '$totalPages',
                      Icons.description,
                      blue,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 25),

              // Documents heading
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'My Documents',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),

                  Text(
                    '${_documents.length} Files',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Search bar
              TextField(
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },

                decoration: InputDecoration(
                  hintText: 'Search your PDFs...',
                  prefixIcon: const Icon(Icons.search),

                  filled: true,
                  fillColor: Colors.white,

                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),

                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: Color(0xFFE8ECF4)),
                  ),

                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: blue),
                  ),
                ),
              ),

              const SizedBox(height: 15),

              // PDF list
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_documents.isEmpty)
                _buildEmptyState()
              else if (filteredDocuments.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(25),
                  child: Center(child: Text('No matching documents found')),
                )
              else
                ...filteredDocuments.map((doc) => _buildPDFCard(doc)),
            ],
          ),
        ),
      ),
    );
  }

  // Statistics card

  Widget _buildStatCard(
    String title,
    String count,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),

      child: Row(
        children: [
          Icon(icon, color: color, size: 30),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  count,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  title,
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Empty documents screen

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(25),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),

      child: const Column(
        children: [
          Icon(Icons.folder_open_rounded, size: 65, color: Color(0xFF315FEA)),

          SizedBox(height: 15),

          Text(
            'No Documents Yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          SizedBox(height: 8),

          Text(
            'Start scanning or uploading files. '
            'Your PDF documents will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // PDF document card

  Widget _buildPDFCard(DocumentModel doc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8ECF4)),
      ),

      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),

        leading: Container(
          height: 48,
          width: 48,

          decoration: BoxDecoration(
            color: const Color(0xFFFFEEEE),
            borderRadius: BorderRadius.circular(13),
          ),

          child: const Icon(Icons.picture_as_pdf, color: Colors.red, size: 28),
        ),

        title: Text(
          '${doc.title}.pdf',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),

        subtitle: Text(
          '${doc.formattedDate}\n'
          '${doc.pageCount} Pages • ${doc.formattedSize}',
          style: const TextStyle(color: Colors.grey, fontSize: 11, height: 1.5),
        ),

        isThreeLine: true,

        onTap: () => _openDocument(doc),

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
            PopupMenuItem(value: 'print', child: Text('Print')),

            PopupMenuItem(value: 'share', child: Text('Share')),

            PopupMenuItem(value: 'download', child: Text('Download')),

            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }
}
