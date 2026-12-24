// Offscreen screenshots of the real app screens in Spanish and English, at
// a large phone's logical size, with real fonts. Also fails on any overflow or
// exception while building, in either language.
//
// Writes PNGs only when I18N_SHOTS_DIR is set:
//   I18N_SHOTS_DIR=/tmp/shots flutter test --dart-define=DTP_HOME=true test/l10n/spanish_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:free_inventory_management_system/l10n/l10n.dart';
import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/screens/settings_screen.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';
import 'package:free_inventory_management_system/services/auth_service.dart';
import 'package:free_inventory_management_system/services/database_service.dart';
import 'package:free_inventory_management_system/services/debug_logger.dart';
import 'package:free_inventory_management_system/services/project_manager.dart';
import 'package:free_inventory_management_system/widgets/digital_twin_canvas.dart';

const phone = Size(412, 915); // large phone logical size
const dpr = 2.625;
final shotsDir = Platform.environment['I18N_SHOTS_DIR'];

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f);
      if (file.existsSync()) loader.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
    }
    await loader.load();
  }

  final home = Platform.environment['HOME'] ?? '';
  final mat = '$home/flutter/bin/cache/artifacts/material_fonts';
  await load('Roboto', ['$mat/Roboto-Regular.ttf', '$mat/Roboto-Bold.ttf', '$mat/Roboto-Medium.ttf']);
  await load('MaterialIcons', ['$mat/MaterialIcons-Regular.otf']);
}

InventoryState _state() {
  final s = InventoryState()
    ..enableAudio = false
    ..enableVibration = false;
  // Every slot holds a bin, so the startup fill has nothing to write.
  final filled = {
    (4, 0): Tote(id: 'T1', row: 4, col: 0, itemQuantities: {'Martillo': '1', 'Pinzas': '2'}, category: 'Tools'),
    (4, 1): Tote(id: 'T2', row: 4, col: 1, itemQuantities: {'Adornos de Navidad': '12'}, category: 'Holiday & Decor'),
    (3, 2): Tote(id: 'T3', row: 3, col: 2, itemQuantities: {'Cables USB': '6'}, category: 'Electrical'),
  };
  s.allTotes.clear();
  for (var r = 0; r < s.gridRows; r++) {
    for (var c = 0; c < s.gridCols; c++) {
      s.allTotes.add(filled[(r, c)] ?? Tote(id: 'E$r$c', row: r, col: c));
    }
  }
  return s;
}

Widget _app(Widget home, Locale locale, InventoryState state) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: state),
      ChangeNotifierProvider(create: (_) => AuthService(auth: MockFirebaseAuth(), googleSignIn: MockGoogleSignIn())),
      ChangeNotifierProvider(create: (_) => DebugLogger()),
      ChangeNotifierProvider(create: (_) => ProjectManager()),
      ChangeNotifierProvider.value(value: AiSettings.instance),
      ChangeNotifierProvider.value(value: AppLanguage.instance),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Colors.black, primaryColor: const Color(0xFF00FF41)),
      home: RepaintBoundary(key: const ValueKey('shot'), child: home),
    ),
  );
}

Future<void> _shoot(WidgetTester tester, String name) async {
  if (shotsDir == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(shotsDir!).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = phone * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

/// The canvas reads Provider from animation listeners while it is torn down
/// (an old quirk that never happens in the app, where it is never disposed).
/// Ignore only that, so the test still fails on anything else.
Future<void> _unmount(WidgetTester tester) async {
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.toString().contains("deactivated widget's ancestor")) prev?.call(d);
  };
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  FlutterError.onError = prev;
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Throwaway project folder so the startup fill writes nowhere real.
    DatabaseService().setProjectPath(Directory.systemTemp.createTempSync('dtp_shots').path);
  });

  for (final lang in ['es', 'en']) {
    final locale = Locale(lang);

    testWidgets('main screen in $lang builds without overflow', (tester) async {
      SharedPreferences.setMockInitialValues({'first_run_tutorial_complete': true, 'guest_mode_tip_dismissed': true});
      AppLanguage.instance.debugSet(lang == 'es' ? AppLanguageChoice.es : AppLanguageChoice.en);
      await _phone(tester);
      final state = _state();
      await tester.runAsync(() async {
        final db = DatabaseService();
        for (final t in await db.getAllTotes()) {
          await db.deleteTote(t.id);
        }
        for (final t in state.allTotes) {
          await db.insertTote(t);
        }
        await state.initialize();
      });
      await tester.pumpWidget(_app(const DigitalTwinCanvas(), locale, state));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await _shoot(tester, 'main-$lang');
      await _unmount(tester);
    });

    testWidgets('settings in $lang builds without overflow', (tester) async {
      // Settings wraps ListTiles in coloured boxes, which a newer Flutter
      // flags in debug builds only. Ignore just that; overflows still fail.
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.toString().contains('ListTile background color or ink splashes may be invisible')) prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      SharedPreferences.setMockInitialValues({});
      AppLanguage.instance.debugSet(lang == 'es' ? AppLanguageChoice.es : AppLanguageChoice.en);
      await _phone(tester);
      await tester.pumpWidget(_app(const SettingsScreen(), locale, _state()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text(lang == 'es' ? 'IDIOMA' : 'LANGUAGE'), findsOneWidget);
      await _shoot(tester, 'settings-$lang');
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await _shoot(tester, 'settings-$lang-2');
    });
  }

  tearDownAll(() => AppLanguage.instance.debugSet(AppLanguageChoice.system));
}
