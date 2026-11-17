import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_auth_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Full Application End-to-End Integration Flow', () {
    testWidgets('Complete User Registration, Failure Handling, and Login Success Loop',
            (WidgetTester tester) async {

          debugPrint(' STEP 1: Launching Application Core Engine...');
          app.main();
          await tester.pumpAndSettle();

          debugPrint(' STEP 2: Navigating to the Registration Panel...');
          final navLink = find.text("Don't have an account? Register here");
          expect(navLink, findsOneWidget);
          await tester.tap(navLink);
          await tester.pumpAndSettle();
          await Future.delayed(const Duration(milliseconds: 500));

          debugPrint(' STEP 3: Typing Registration Credentials...');
          final regEmail = find.byKey(const Key('reg_email_field'));
          final regPass = find.byKey(const Key('reg_password_field'));

          await tester.tap(regEmail);
          await tester.enterText(regEmail, 'tester@automated.com');
          await tester.tap(regPass);
          await tester.enterText(regPass, 'testing12345');
          await tester.pumpAndSettle();

          debugPrint(' STEP 4: Submitting and Saving Registration Data...');
          final saveBtn = find.byKey(const Key('reg_save_button'));
          await tester.tap(saveBtn);
          await tester.pumpAndSettle();
          await Future.delayed(const Duration(seconds: 2));

          debugPrint(' STEP 5: Executing Negative Verification Check...');
          final loginEmail = find.byKey(const Key('login_email_field'));
          final loginPass = find.byKey(const Key('login_password_field'));
          final loginBtn = find.byKey(const Key('login_submit_button'));

          await tester.tap(loginEmail);
          await tester.enterText(loginEmail, 'tester@automated.com');
          await tester.tap(loginPass);
          await tester.enterText(loginPass, 'wrong_password_xyz');
          await tester.pumpAndSettle();

          await tester.tap(loginBtn);
          await tester.pumpAndSettle();
          await Future.delayed(const Duration(milliseconds: 500));

          expect(find.textContaining('Incorrect password'), findsOneWidget);
          debugPrint(' Error line validation checked successfully!');

          debugPrint(' STEP 6: Executing Positive Database Login Match Flow...');
          await tester.tap(loginPass);
          await tester.enterText(loginPass, 'testing12345');
          await tester.pumpAndSettle();

          await tester.tap(loginBtn);
          await tester.pumpAndSettle();
          await Future.delayed(const Duration(seconds: 2));

          debugPrint(' STEP 7: Verifying Dashboard Surface UI Elements...');
          expect(find.text('LOGIN SUCCESSFUL'), findsOneWidget);
          expect(find.text('tester@automated.com'), findsOneWidget);

          debugPrint(' STEP 8: Cleaning up state and logging out...');
          final logoutBtn = find.text('Log Out');
          await tester.tap(logoutBtn);
          await tester.pumpAndSettle();
          await Future.delayed(const Duration(seconds: 1));

          expect(find.text('Secure Login'), findsOneWidget);
          debugPrint(' ALL END-TO-END STEPS VERIFIED AND COMPLETED!');
        });
  });
}
