import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:free_inventory_management_system/compat/io.dart';

/// Loads secrets from a local .env file on VM platforms.
/// Never bundles .env into web assets.
/// Local Chrome AI: flutter run -d chrome --dart-define-from-file=.env
Future<void> loadLocalEnv() async {
  if (kIsWeb) {
    dotenv.testLoad(fileInput: '');
    return;
  }
  try {
    final file = File('.env');
    if (await file.exists()) {
      dotenv.testLoad(fileInput: await file.readAsString());
      return;
    }
  } catch (_) {}
  try {
    await dotenv.load(fileName: '.env', isOptional: true);
  } catch (_) {
    dotenv.testLoad(fileInput: '');
  }
}

String readSecret(String key) {
  switch (key) {
    case 'GEMINI_API_KEY':
      const defined = String.fromEnvironment('GEMINI_API_KEY');
      if (defined.isNotEmpty) return defined;
      break;
    case 'GOOGLE_WEB_CLIENT_ID':
      const defined = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
      if (defined.isNotEmpty) return defined;
      break;
    case 'ADMOB_INTERSTITIAL_ID':
      const defined = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
      if (defined.isNotEmpty) return defined;
      break;
    case 'ADMOB_REWARDED_ID':
      const defined = String.fromEnvironment('ADMOB_REWARDED_ID');
      if (defined.isNotEmpty) return defined;
      break;
  }
  try {
    return dotenv.env[key] ?? '';
  } catch (_) {
    return '';
  }
}
