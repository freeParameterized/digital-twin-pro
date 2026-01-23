import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:free_inventory_management_system/services/auth_service.dart';

void main() {
  late AuthService authService;
  late MockGoogleSignIn googleSignIn;
  late MockFirebaseAuth firebaseAuth;

  setUp(() {
    googleSignIn = MockGoogleSignIn();
    // Pre-populate with a mock user for Test 1
    final mockUser = MockUser(
      isAnonymous: false,
      uid: 'test_uid',
      email: 'test@example.com',
      displayName: 'Test User',
    );
    firebaseAuth = MockFirebaseAuth(mockUser: mockUser);

    authService = AuthService(
      auth: firebaseAuth,
      googleSignIn: googleSignIn,
    );
  });

  group('AuthService Battle Tests (Firebase)', () {
    test('Test 1: Success Sign-In with Google', () async {
      // Setup Mock Behavior
      googleSignIn.setIsCancelled(false);
      
      // Trigger Sign-In
      final result = await authService.signInWithGoogle();

      // Expectations
      expect(result, isNotNull);
      expect(result!.user, isNotNull);
      expect(result.user!.uid, 'test_uid');
      expect(authService.currentUser, isNotNull);
    });

    test('Test 2: Cancellation Handles Gracefully', () async {
      // Setup Mock Behavior to cancel
      googleSignIn.setIsCancelled(true);

      // Trigger Sign-In
      final result = await authService.signInWithGoogle();

      // Expectations: Should return null and not crash
      expect(result, isNull);
    });

    test('Test 3: Already Signed In', () async {
      // Pre-populate MockFirebaseAuth with a signed-in user
      final signedInUser = MockUser(
        uid: 'already_signed_in_uid',
        email: 'logged@example.com',
      );
      final auth = MockFirebaseAuth(mockUser: signedInUser, signedIn: true);
      
      final service = AuthService(auth: auth, googleSignIn: googleSignIn);

      // Verify immediate state
      expect(service.currentUser, isNotNull);
      expect(service.currentUser!.uid, 'already_signed_in_uid');
      expect(service.isTrialUser, isTrue);
    });
  });
}
