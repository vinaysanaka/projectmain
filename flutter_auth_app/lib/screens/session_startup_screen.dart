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

  static const Color primaryBlue = Color(0xFF315FEA);
  static const Color darkBlue = Color(0xFF172B4D);
  static const Color purple = Color(0xFF6848D8);

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  // Restore previous login session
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
      return _buildLoadingScreen();
    }

    if (_error != null) {
      return _buildErrorScreen();
    }

    final email = _email;

    return email == null ? const LoginScreen() : WelcomeScreen(email: email);
  }

  // Loading / Splash Screen
  Widget _buildLoadingScreen() {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [primaryBlue, purple, darkBlue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),

        child: SafeArea(
          child: Stack(
            children: [
              // Background decoration

              Positioned(top: -70, right: -60, child: _buildCircle(200)),

              Positioned(bottom: -80, left: -60, child: _buildCircle(220)),

              // Main content
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(25),

                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [
                      // Application logo

                      Container(
                        height: 115,
                        width: 115,

                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),

                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 25,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),

                        child: const Icon(
                          Icons.document_scanner_rounded,
                          size: 65,
                          color: primaryBlue,
                        ),
                      ),

                      const SizedBox(height: 25),

                      // App name
                      const Text(
                        'DocuScan',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Scan. Convert. Organize.',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.white70,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 55),

                      // Loading indicator
                      const SizedBox(
                        height: 38,
                        width: 38,

                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'Checking your session...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Please wait while we prepare your documents.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),

              // Footer
              const Positioned(
                bottom: 20,
                left: 0,
                right: 0,

                child: Text(
                  'Your documents, your workspace.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Decorative circles
  Widget _buildCircle(double size) {
    return Container(
      height: size,
      width: size,

      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.07),
      ),
    );
  }

  // Error Screen
  Widget _buildErrorScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),

      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(25),

          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(25),

            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),

              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 5),
                ),
              ],
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                // Error icon

                Container(
                  height: 75,
                  width: 75,

                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),

                  child: const Icon(
                    Icons.wifi_off_rounded,
                    color: Colors.redAccent,
                    size: 38,
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Session Verification Failed',
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF172B4D),
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'We could not check your saved login session. '
                  'Please try again.',
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  'Details: $_error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),

                const SizedBox(height: 25),

                // Retry button
                SizedBox(
                  width: double.infinity,
                  height: 50,

                  child: ElevatedButton.icon(
                    onPressed: _restoreSession,

                    icon: const Icon(Icons.refresh),

                    label: const Text(
                      'Try Again',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      foregroundColor: Colors.white,

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
