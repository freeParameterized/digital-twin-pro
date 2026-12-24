import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';
import 'package:provider/provider.dart';

import 'package:free_inventory_management_system/config/build_flags.dart';
import 'package:free_inventory_management_system/main.dart';
import 'package:free_inventory_management_system/services/auth_service.dart';

void main() {
  test('guest default follows the edition, before and after sign-out', () async {
    // Personal build: always a guest, no sign-in wall. Store build: signed
    // out until the person signs in or taps "skip".
    final auth = AuthService(auth: MockFirebaseAuth(), googleSignIn: MockGoogleSignIn());
    expect(auth.isGuestSession, kHomeBuild);
    await auth.signOut();
    expect(auth.isGuestSession, kHomeBuild);
  });

  test('Google sign-in leaves guest mode', () async {
    final auth = AuthService(auth: MockFirebaseAuth(mockUser: MockUser(uid: 'u', email: 'me@example.com')), googleSignIn: MockGoogleSignIn());
    final cred = await auth.signInWithGoogle();
    expect(cred?.user, isNotNull);
    expect(auth.isGuestSession, isFalse);
  });

  testWidgets('sign-in screen (store edition) renders its title and both choices', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthService(auth: MockFirebaseAuth(), googleSignIn: MockGoogleSignIn()),
        child: const MaterialApp(home: SignInScreen()),
      ),
    );
    expect(find.text('DIGITAL TWIN STORAGE'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Resume Demo / Skip Sign-In'), findsOneWidget);
  });
}
