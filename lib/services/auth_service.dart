import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../compat/iframe.dart';
import '../config/env_loader.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  bool _guestSession = false;

  bool get isGuestSession => _guestSession;

  AuthService({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
      : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn(
          // Using the Web Client ID is the standard for the backend handshake.
          // This ensures the "Digital Twin" app is authorized by CAD PAL LLC.
          serverClientId: readSecret('GOOGLE_WEB_CLIENT_ID').isEmpty ? null : readSecret('GOOGLE_WEB_CLIENT_ID'),
        );

  /// Disclaimer for prohibited content
  static const String disclaimer = """
PROHIBITED CONTENT NOTICE:
By using the AI analysis feature, you agree NOT to upload images containing:
- Illegal substances or paraphernalia
- Weapons or explosive materials
- Explicit or pornographic content
- Private identifying information of others
- Any content that violates local or international laws.
Digital Twin Storage reserves the right to terminate access for violations.
""";

  /// Basic Terms and Conditions
  static const String termsAndConditions = """
BASIC TERMS & CONDITIONS:
1. Ownership: You own your data and photos.
2. Usage: We use Gemini AI to process your photos. Images are sent to Google for analysis.
3. Privacy: We do not sell your data to third parties.
4. Liability: The AI analysis is approximate. Always verify quantities manually.
5. Service: Trial mode may be limited or discontinued at any time.
""";

  /// Handles Google Sign-In and Firebase Auth.
  /// Web uses Firebase popup (google_sign_in bangs a null clientId on Pages).
  Future<UserCredential?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        if (runningInIframe()) {
          throw "Google sign-in cannot run inside the resume frame. Open the demo in a new tab.";
        }
        final provider = GoogleAuthProvider();
        return await _auth.signInWithPopup(provider);
      }

      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw "Google did not return an ID token. Check the Android SHA fingerprints and Web client ID.";
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: idToken,
      );

      return await _auth.signInWithCredential(credential);
    } catch (e) {
      debugPrint("Google Sign In Error: $e");

      if (e is String) rethrow;

      final raw = e.toString();
      if (raw.contains("Null check operator")) {
        throw "Google sign-in is not configured for this host. Use Resume Demo, or open the site in its own tab.";
      }

      if (e is PlatformException) {
        if (e.code == "sign_in_failed" || e.message?.contains("10") == true) {
          throw "Configuration Error: Verify SHA-1 in Firebase and GOOGLE_WEB_CLIENT_ID in .env.";
        }
        throw "Google Sign-In Error: ${e.message ?? e.code}";
      }

      throw raw.replaceFirst("Exception: ", "");
    }
  }

  /// Perform silent check on app start
  User? get currentUser => _auth.currentUser;

  Future<UserCredential?> signInAnonymously() async {
    try {
      return await _auth.signInAnonymously();
    } catch (e) {
      print("Anonymous Sign-In Error: $e");
      return null;
    }
  }

  void enterGuestSession() {
    _guestSession = true;
    notifyListeners();
  }

  Future<void> signOut() async {
    _guestSession = false;
    if (!kIsWeb) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    try {
      await _auth.signOut();
    } catch (_) {}
    notifyListeners();
  }

  bool get isTrialUser {
    return _auth.currentUser != null || _guestSession;
  }
}