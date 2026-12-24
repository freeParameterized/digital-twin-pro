import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../compat/io.dart';
import '../../config/build_flags.dart';
import '../debug_logger.dart';
import 'ai_settings.dart';
import '../../l10n/l10n.dart';

/// USB pairing for the personal build: a helper on the owner's PC writes the
/// key into this app's external files folder over adb. On start (and on
/// resume) we move it into the keystore and delete the file. The store build
/// never reads this file; there a key is pasted or scanned in Settings > AI.
const String kPairFileName = 'dtp-pair.txt';

/// Returns a short message when a key was imported, null otherwise.
Future<String?> importPairingDrop({AiSettings? settings, String? dirOverride}) async {
  if (kIsWeb) return null;
  if (!kHomeBuild && dirOverride == null) return null;
  final s = settings ?? AiSettings.instance;
  try {
    String? dirPath = dirOverride;
    if (dirPath == null) {
      if (!Platform.isAndroid) return null;
      dirPath = (await getExternalStorageDirectory())?.path;
    }
    if (dirPath == null) return null;
    final f = File(p.join(dirPath, kPairFileName));
    if (!await f.exists()) return null;
    final text = await f.readAsString();
    // Remove the plaintext copy first, whatever happens next.
    try {
      await f.writeAsString(' ' * text.length, flush: true);
      await f.delete();
    } catch (_) {}
    final payload = AiKeyPayload.parse(text);
    if (payload == null) {
      DebugLogger().log('PAIR: file found but it did not hold a key');
      return l10nNow.pairInvalid;
    }
    await s.applyPayload(payload);
    DebugLogger().log('PAIR: ${payload.provider.name} key imported over USB');
    switch (payload.provider) {
      case AiProvider.claude:
        return l10nNow.pairClaude;
      case AiProvider.grok:
        return l10nNow.pairGrok;
      default:
        return l10nNow.pairGemini;
    }
  } catch (e) {
    DebugLogger().log('PAIR: import failed (${e.runtimeType})');
    return null;
  }
}
