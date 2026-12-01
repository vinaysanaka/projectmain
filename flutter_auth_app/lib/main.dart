import 'package:flutter/material.dart';

import 'screens/session_startup_screen.dart';

void main() {
  runApp(const DocScannerApp());
}

class DocScannerApp extends StatelessWidget {
  const DocScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF315CBB),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DocScanner',
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: const SessionStartupScreen(),
    );
  }
}
