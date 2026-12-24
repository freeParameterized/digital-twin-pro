import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/l10n.dart';
import 'services/pc_backup_mirror.dart';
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
import 'services/project_manager.dart';
import 'firebase_options.dart';
import 'config/env_loader.dart';
import 'compat/desktop_sqlite.dart';
import 'config/build_flags.dart';
import 'services/ai/adb_pairing.dart';
import 'services/ai/ai_settings.dart';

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

  // AI choice + keys (device keystore), then any key pushed over USB (personal build).
  await AiSettings.instance.load();
  await AppLanguage.instance.load();
  final pairMessage = await importPairingDrop();

  initDesktopSqlite();

  // Create and autoload project (reopens the last session)
  final projectManager = ProjectManager();
  await projectManager.autoLoadProject();

  // Restore rack size, labels and view settings BEFORE loading totes so the
  // shelf is built at the saved size.
  final inventory = InventoryState();
  inventory.restoreFromProjectConfig(projectManager.projectMetadata);
  inventory.initialize();

  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  
  logger.log("AI: ${AiSettings.instance.statusLine}");

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: inventory),
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => DebugLogger()),
        ChangeNotifierProvider.value(value: projectManager),
        ChangeNotifierProvider.value(value: AiSettings.instance),
        ChangeNotifierProvider.value(value: AppLanguage.instance),
      ],
      child: SessionKeeper(child: DigitalTwinApp(startupMessage: pairMessage)),
    ),
  );
}

/// Saves the session whenever the app leaves the foreground, and picks up a
/// key pushed over USB when it comes back.
class SessionKeeper extends StatefulWidget {
  final Widget child;
  const SessionKeeper({super.key, required this.child});

  @override
  State<SessionKeeper> createState() => _SessionKeeperState();
}

class _SessionKeeperState extends State<SessionKeeper> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.inactive || s == AppLifecycleState.detached) {
      _save();
    } else if (s == AppLifecycleState.resumed) {
      importPairingDrop().then((msg) {
        if (msg != null) appMessengerKey.currentState?.showSnackBar(SnackBar(content: Text(msg)));
      });
    }
  }

  Future<void> _save() async {
    try {
      final pm = Provider.of<ProjectManager>(context, listen: false);
      final state = Provider.of<InventoryState>(context, listen: false);
      if (!pm.hasOpenProject) return;
      pm.syncMetadataFromState(state.getUiStateForConfig());
      await pm.saveProject();
      await pm.saveRecentProjects();
      // Personal build: a readable copy of the project for USB backups.
      if (kHomeBuild) await PcBackupMirror.instance.mirror(pm.currentProjectDir);
    } catch (e) {
      debugPrint('SessionKeeper save failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();

class DigitalTwinApp extends StatefulWidget {
  final String? startupMessage;
  const DigitalTwinApp({super.key, this.startupMessage});

  @override
  State<DigitalTwinApp> createState() => _DigitalTwinAppState();
}

class _DigitalTwinAppState extends State<DigitalTwinApp> {
  @override
  void initState() {
    super.initState();
    final msg = widget.startupMessage;
    if (msg != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appMessengerKey.currentState?.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppLanguage>();
    return MaterialApp(
      scaffoldMessengerKey: appMessengerKey,
      title: kEditionName,
      debugShowCheckedModeBanner: false,
      locale: language.materialLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeListResolutionCallback: (locales, supported) => AppLanguage.resolve(locales),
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
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return const DigitalTwinCanvas();
    }
    // Home edition: straight into the app as a guest. Google sign-in lives in
    // Settings > Account and Firebase keeps that session across restarts.
    if (kHomeBuild) {
      return const DigitalTwinCanvas();
    }

    return Consumer<AuthService>(
      builder: (context, auth, _) {
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (auth.isGuestSession || snapshot.data != null) {
              return const DigitalTwinCanvas();
            }
            return const SignInScreen();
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
                _buildScrollableText(context.l10n.loginDisclaimer, AuthService.disclaimer),
                const SizedBox(height: 20),
                _buildScrollableText(context.l10n.loginTerms, AuthService.termsAndConditions),
                const SizedBox(height: 40),
                if (_iframeBlocked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      context.l10n.loginGoogleBlocked,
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
                        _iframeBlocked ? context.l10n.loginOpenDemo : context.l10n.loginWithGoogle,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    Provider.of<AuthService>(context, listen: false).enterGuestSession();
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
                      Text(context.l10n.loginSkip, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                Text(
                  context.l10n.loginConfirmAge,
                  style: const TextStyle(fontSize: 10, color: Colors.white54),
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
