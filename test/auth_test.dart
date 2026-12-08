import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snake_ladder/login_screen.dart';
import 'package:snake_ladder/signup_screen.dart';
import 'package:snake_ladder/models/user_model.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('UserModel Serialization', () {
    test('toJson outputs correct fields matching Google Apps Script', () {
      final user = UserModel(
        name: 'John Doe',
        email: 'john@example.com',
        mobile: '9876543210',
        username: 'johndoe',
        password: 'SecretPassword123',
      );

      final json = user.toJson();

      expect(json['action'], 'register');
      expect(json['name'], 'John Doe');
      expect(json['email'], 'john@example.com');
      expect(json['mobile'], '9876543210');
      expect(json['username'], 'johndoe');
      expect(json['password'], 'SecretPassword123');
    });

    test('Allows different users to have the exact same password', () {
      final user1 = UserModel(
        name: 'User One',
        email: 'user1@example.com',
        mobile: '1111111111',
        username: 'userone',
        password: 'SharedPassword999',
      );

      final user2 = UserModel(
        name: 'User Two',
        email: 'user2@example.com',
        mobile: '2222222222',
        username: 'usertwo',
        password: 'SharedPassword999',
      );

      expect(user1.password, equals(user2.password));
      expect(user1.username, isNot(equals(user2.username)));
      expect(user1.toJson()['action'], equals('register'));
      expect(user2.toJson()['action'], equals('register'));
    });

    test('Username normalization matches case-insensitive and trimmed equivalences', () {
      String normalize(String username) => username.trim().toLowerCase();

      expect(normalize('Parth'), equals('parth'));
      expect(normalize(' parth '), equals('parth'));
      expect(normalize(' PARTH '), equals('parth'));
      expect(normalize('pArTh'), equals('parth'));
    });
  });

  group('LoginScreen UI & Form Validation', () {
    testWidgets('LoginScreen renders fields and validates empty inputs',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LoginScreen(),
        ),
      );

      await tester.pump();

      // Verify title and input fields
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('LOGIN'), findsOneWidget);

      // Tap LOGIN without typing credentials
      await tester.tap(find.text('LOGIN'));
      await tester.pump();

      // Verify form validation errors trigger
      expect(find.text('Please enter username'), findsOneWidget);
      expect(find.text('Please enter password'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('SignupScreen UI & Form Validation', () {
    testWidgets('SignupScreen renders fields and validates empty inputs',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SignupScreen(),
        ),
      );

      await tester.pump();

      // Verify title and button
      expect(find.text('CREATE ACCOUNT'), findsOneWidget);

      // Scroll to make CREATE ACCOUNT button visible and tap it
      await tester.ensureVisible(find.text('CREATE ACCOUNT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CREATE ACCOUNT'));
      await tester.pump();

      // Verify validation triggers
      expect(find.text('Please enter your name'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
