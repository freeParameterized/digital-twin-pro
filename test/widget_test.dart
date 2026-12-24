import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';
import 'package:provider/provider.dart';

import 'package:free_inventory_management_system/main.dart';
import 'package:free_inventory_management_system/services/auth_service.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthService(
          auth: MockFirebaseAuth(),
          googleSignIn: MockGoogleSignIn(),
        ),
        child: const MaterialApp(
          home: SignInScreen(),
        ),
      ),
    );

    expect(find.text('DIGITAL TWIN STORAGE'), findsOneWidget);
    expect(find.text('Resume Demo / Skip Sign-In'), findsOneWidget);
  });
}
