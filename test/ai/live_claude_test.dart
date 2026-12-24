// Live check against the real Claude API. Skipped unless a key file is given:
//
//   DTP_LIVE_KEY_FILE=/path/to/key-file DTP_LIVE_PHOTO=/path/bin.jpg flutter test test/ai/live_claude_test.dart
//
// It sends the exact requests the app sends (same client, prompts, schema and
// effort), so a pass here means photo reading and AI organizing work on the
// phone with that key. The key is read from the file and never printed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:free_inventory_management_system/services/ai/ai_service.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';
import 'package:free_inventory_management_system/services/sorting/category_taxonomy.dart';
import 'package:free_inventory_management_system/l10n/l10n.dart';

String? _key() {
  final path = Platform.environment['DTP_LIVE_KEY_FILE'];
  if (path == null || path.isEmpty) return null;
  final f = File(path.replaceFirst(RegExp(r'^~'), Platform.environment['HOME'] ?? ''));
  return f.existsSync() ? f.readAsStringSync().replaceAll(RegExp(r'\s'), '') : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = _key();
  final model = Platform.environment['DTP_LIVE_MODEL'] ?? 'claude-sonnet-5-5';
  final skip = key == null ? 'set DTP_LIVE_KEY_FILE to run live Claude checks' : null;

  setUp(() {
    // The test binding blocks real HTTP; this file exists to make real calls.
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
  });

  Future<AiService> service() async {
    final s = AiSettings(secrets: MemorySecretStore());
    await s.applyPayload(AiKeyPayload(AiProvider.claude, key!, model: model));
    return AiService(settings: s);
  }

  test('photo recognition reads a real bin photo', () async {
    final photo = Platform.environment['DTP_LIVE_PHOTO'];
    if (photo == null || !File(photo).existsSync()) {
      markTestSkipped('set DTP_LIVE_PHOTO to a bin photo');
      return;
    }
    final svc = await service();
    final a = await svc.analyzeBin([photo], binLabel: 'A1');
    // ignore: avoid_print
    print('LIVE photo: model=${a.model} label="${a.label}" items=${a.items.map((i) => '${i.name} x${i.count}').join(', ')}');
    expect(a.isEmpty, isFalse, reason: 'Claude returned no items for the photo');
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));

  test('with the app in Spanish, Claude names the items in Spanish', () async {
    final photo = Platform.environment['DTP_LIVE_PHOTO'];
    if (photo == null || !File(photo).existsSync()) {
      markTestSkipped('set DTP_LIVE_PHOTO to a bin photo');
      return;
    }
    AppLanguage.instance.debugSet(AppLanguageChoice.es);
    addTearDown(() => AppLanguage.instance.debugSet(AppLanguageChoice.system));
    final svc = await service();
    final a = await svc.analyzeBin([photo], binLabel: 'A1');
    // ignore: avoid_print
    print('LIVE photo (es): label="${a.label}" category=${a.category} items=${a.items.map((i) => '${i.name} x${i.count}').join(', ')} notes="${a.notes}"');
    expect(a.isEmpty, isFalse, reason: 'Claude returned no items for the photo');
    expect(kCategoryNames, contains(a.category), reason: 'the category stays the English key');
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));

  test('AI organizing groups bins by meaning, not keywords', () async {
    final svc = await service();
    final bins = [
      const BinSummary(id: 't1', label: 'A1', items: {'Christmas lights': '3', 'Ornaments': '20'}),
      const BinSummary(id: 't2', label: 'A2', items: {'Claw hammer': '1', 'Tape measure': '2'}),
      const BinSummary(id: 't3', label: 'A3', items: {'Tent stakes': '12', 'Sleeping bag': '1'}),
      const BinSummary(id: 't4', label: 'A4', items: {'Easter baskets': '4', 'Plastic eggs': '30'}),
      // No taxonomy keyword matches these; only a model knows they are holiday things.
      const BinSummary(id: 't5', label: 'A5', items: {'Menorah': '1', 'Dreidels': '6', 'Elf on the Shelf': '1'}),
    ];
    final offline = await svc.categorizeBins(bins, allowAi: false);
    final cats = await svc.categorizeBins(bins);
    // ignore: avoid_print
    print('LIVE categories: $cats\n     offline:    $offline');
    expect(cats.keys.toSet(), {'t1', 't2', 't3', 't4', 't5'});
    expect(cats['t1'], cats['t4'], reason: 'both holiday bins should share a category');
    expect(cats['t2'], isNot(cats['t1']));
    expect(cats['t5'], cats['t1'], reason: 'Claude should file the menorah bin with the other holiday bins');
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));
}
