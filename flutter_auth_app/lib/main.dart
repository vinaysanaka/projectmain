import 'package:flutter/material.dart';
import 'screens/login_screen.dart'; // Adjust this to match your exact screens folder path

void main() {
  // Ensures all native engine bindings are active before loading the app
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spring Boot Authentication',
      debugShowCheckedModeBanner: false, // Removes the red debug banner from the corner
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      // Starts your application directly on the live database-connected Login View
      home: const LoginScreen(),
    );
  }
}
