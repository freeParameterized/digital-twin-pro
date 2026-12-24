import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The language the user picked in Settings > Language.
///
/// `system` follows the phone. Any phone language the app has no
/// translation for falls back to English.
enum AppLanguageChoice { system, en, es }

/// Languages with a translation (lib/l10n/app_<code>.arb).
const List<Locale> kAppLocales = [Locale('en'), Locale('es')];

/// Holds the language choice and the locale the app is showing.
///
/// Code without a BuildContext (services, the AI prompts, snackbars raised
/// from background jobs) reads [effectiveLocale] through `l10nNow`.
class AppLanguage extends ChangeNotifier {
  AppLanguage._();
  static final AppLanguage instance = AppLanguage._();

  static const String _prefKey = 'app_language';

  AppLanguageChoice _choice = AppLanguageChoice.system;
  AppLanguageChoice get choice => _choice;

  /// Locale for MaterialApp.locale: null means "follow the phone".
  Locale? get materialLocale => switch (_choice) {
        AppLanguageChoice.system => null,
        AppLanguageChoice.en => const Locale('en'),
        AppLanguageChoice.es => const Locale('es'),
      };

  /// The locale the app is actually showing.
  Locale get effectiveLocale => materialLocale ?? resolve(PlatformDispatcher.instance.locales);

  /// Language code of [effectiveLocale] ('en' or 'es').
  String get languageCode => effectiveLocale.languageCode;

  bool get isSpanish => languageCode == 'es';

  /// Picks the first phone language the app has, else English.
  static Locale resolve(List<Locale>? phoneLocales) {
    for (final l in phoneLocales ?? const <Locale>[]) {
      for (final s in kAppLocales) {
        if (s.languageCode == l.languageCode) return s;
      }
    }
    return const Locale('en');
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _choice = _parse(prefs.getString(_prefKey));
    } catch (e) {
      debugPrint('AppLanguage load failed: $e');
    }
  }

  Future<void> setChoice(AppLanguageChoice c) async {
    if (c == _choice) return;
    _choice = c;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, c.name);
    } catch (e) {
      debugPrint('AppLanguage save failed: $e');
    }
  }

  /// For tests: set without touching prefs.
  @visibleForTesting
  void debugSet(AppLanguageChoice c) {
    _choice = c;
    notifyListeners();
  }

  static AppLanguageChoice _parse(String? v) {
    for (final c in AppLanguageChoice.values) {
      if (c.name == v) return c;
    }
    return AppLanguageChoice.system;
  }
}
