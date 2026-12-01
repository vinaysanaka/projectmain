import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';
import 'welcome_screen.dart';

class SessionStartupScreen extends StatefulWidget {
  const SessionStartupScreen({super.key});

  @override
  State<SessionStartupScreen> createState() => _SessionStartupScreenState();
}

class _SessionStartupScreenState extends State<SessionStartupScreen> {
  String? _email;
  Object? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final email = await AuthService().restoreSessionEmail();
      if (!mounted) return;
      setState(() {
        _email = email;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not check the saved login session.'),
                const SizedBox(height: 8),
                Text('Details: $_error'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _restoreSession,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final email = _email;
    return email == null ? const LoginScreen() : WelcomeScreen(email: email);
  }
}
