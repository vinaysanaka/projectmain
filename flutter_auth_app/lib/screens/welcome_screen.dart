import 'package:flutter/material.dart';
import 'login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  final String email;
  const WelcomeScreen({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50], // Soft background tone
      appBar: AppBar(
        title: const Text('Welcome to my application', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white60,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Expanded spacer area containing our highly attractive styled heading
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Modern Animated-style Verified Badge Icon
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.indigo.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified, size: 80, color: Colors.indigo),
                    ),
                    const SizedBox(height: 24),

                    // Highly Attractive Heading Design with Custom Styling
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.indigo.shade800, Colors.indigo.shade500],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.indigo.withValues(alpha: 0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 8),
                          )
                        ],
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'LOGIN SUCCESSFUL',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900, // Fixed 'black' typo here
                              color: Colors.white,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Divider(color: Colors.white30, thickness: 1),
                          const SizedBox(height: 12),
                          Text(
                            email,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70, // Fixed 'white90' typo here
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Aligns the Logout Button perfectly into the Bottom-Left corner
              Row(
                mainAxisAlignment: MainAxisAlignment.start, // Forces alignment to the left
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                      );
                    },
                    icon: const Icon(Icons.logout, color: Colors.redAccent, size: 18),
                    label: const Text(
                        'Log Out',
                        style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)
                    ),
                    style: OutlinedButton.styleFrom(
                      // Fixed 'redWithOpacity' typo and modern syntax here
                      side: BorderSide(color: Colors.red.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
