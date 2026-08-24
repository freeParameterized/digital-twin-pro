import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:free_inventory_management_system/compat/io.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, kDebugMode, TargetPlatform;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'compat/iframe.dart';
import 'models/inventory_state.dart';
import 'widgets/digital_twin_canvas.dart';
import 'services/auth_service.dart';
import 'services/debug_logger.dart';
import 'services/gemini_service.dart';
import 'services/project_manager.dart';
import 'firebase_options.dart';
import 'config/env_loader.dart';
import 'compat/desktop_sqlite.dart';

void main() async {
  // 1. Ensure Flutter bindings are ready
  WidgetsFlutterBinding.ensureInitialized();

  // 2. .env stays on disk for Windows/Android. Do not bundle it into GitHub Pages.
  await loadLocalEnv();

  // Register DebugLogger early
  final logger = DebugLogger();
  logger.log("APPLICATION STARTING...");

  // 3. Initialize Firebase from generated options (web included).
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Create and autoload project
  final projectManager = ProjectManager();
  await projectManager.autoLoadProject();

  initDesktopSqlite();

  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  
  // AI Diagnostics - moved right before runApp as requested
  await GeminiService.printAvailableModels();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => InventoryState()..initialize()),
        Provider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => DebugLogger()),
        ChangeNotifierProvider.value(value: projectManager),
      ],
      child: const DigitalTwinApp(),
    ),
  );
}

class DigitalTwinApp extends StatelessWidget {
  const DigitalTwinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Digital Twin Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        primaryColor: const Color(0xFF00FF41),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // Windows bypass: Skip sign-in entirely
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return Consumer<InventoryState>(
        builder: (context, state, _) {
          return const DigitalTwinCanvas();
        },
      );
    }

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // If no user is logged in, show the LoginScreen (SignInScreen)
        if (!snapshot.hasData) {
          return const SignInScreen();
        }
        // If logged in, show the main canvas
        return Consumer<InventoryState>(
          builder: (context, state, _) {
            return const DigitalTwinCanvas();
          },
        );
      },
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  bool get _iframeBlocked => kIsWeb && runningInIframe();

  Future<void> _openStandaloneDemo() async {
    await launchUrl(Uri.base, mode: LaunchMode.externalApplication);
  }

  Future<void> _googleSignIn() async {
    if (_iframeBlocked) {
      await _openStandaloneDemo();
      return;
    }
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black, Colors.blueGrey[900]!],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.inventory_2, size: 80, color: Color(0xFF00FF41)),
                const SizedBox(height: 20),
                const Text(
                  "DIGITAL TWIN STORAGE",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Color(0xFF00FF41),
                  ),
                ),
                const SizedBox(height: 40),
                _buildScrollableText("DISCLAIMER", AuthService.disclaimer),
                const SizedBox(height: 20),
                _buildScrollableText("TERMS & CONDITIONS", AuthService.termsAndConditions),
                const SizedBox(height: 40),
                if (_iframeBlocked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      "Google sign-in cannot run inside this phone frame. Open the demo in a new tab to use a real account, or skip below.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.orange.shade200, fontSize: 12),
                    ),
                  ),
                ElevatedButton(
                  onPressed: _googleSignIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.login),
                      const SizedBox(width: 10),
                      Text(
                        _iframeBlocked ? "Open demo to sign in" : "Sign in with Google",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const DigitalTwinCanvas()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.play_arrow),
                      const SizedBox(width: 10),
                      const Text("Resume Demo / Skip Sign-In", style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                const Text(
                  "By clicking, you confirm you are 18+ and agree to the terms.",
                  style: TextStyle(fontSize: 10, color: Colors.white54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScrollableText(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
        ),
        const SizedBox(height: 8),
        Container(
          height: 120,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white10),
          ),
          child: SingleChildScrollView(
            child: Text(
              content,
              style: const TextStyle(fontSize: 11, color: Colors.white60, height: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
