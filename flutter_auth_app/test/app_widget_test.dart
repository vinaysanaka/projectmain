import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_auth_app/screens/login_screen.dart';

void main() {
  testWidgets('Login Screen Blank Input Boundary Rejection Test', (
    WidgetTester tester,
  ) async {
    // 1. Build our login widget structure inside the test environment
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // 2. Locate the login button element
    final loginButtonFinder = find.text('Login');
    expect(loginButtonFinder, findsOneWidget);

    // 3. Simulate tapping the button with blank fields
    await tester.tap(loginButtonFinder);
    await tester.pump(); // Redraw UI frames

    // 4. Verify that validation warnings surface correctly on screen
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
  });
}
