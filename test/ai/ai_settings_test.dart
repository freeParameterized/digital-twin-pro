import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';

void main() {
  const claudeKey = 'sk-ant-api03-abcdefghijklmnopqrstuvwxyz0123456789';
  const geminiKey = 'AIzaSyA1234567890abcdefghijklmnopqrs';

  group('AiKeyPayload.parse', () {
    test('bare keys', () {
      expect(AiKeyPayload.parse(claudeKey)!.provider, AiProvider.claude);
      expect(AiKeyPayload.parse('  $claudeKey\n')!.key, claudeKey);
      expect(AiKeyPayload.parse(geminiKey)!.provider, AiProvider.gemini);
    });

    test('dtp-ai URI with model', () {
      final p = AiKeyPayload.parse('dtp-ai:1:claude:$claudeKey:claude-opus-5-5')!;
      expect(p.provider, AiProvider.claude);
      expect(p.key, claudeKey);
      expect(p.model, 'claude-opus-5-5');
    });

    test('unknown model is dropped, key kept', () {
      final p = AiKeyPayload.parse('dtp-ai:1:claude:$claudeKey:gpt-x')!;
      expect(p.model, isNull);
    });

    test('JSON form', () {
      final p = AiKeyPayload.parse('{"dtp":"ai","provider":"anthropic","key":"$claudeKey","model":"claude-haiku-5-5"}')!;
      expect(p.provider, AiProvider.claude);
      expect(p.model, 'claude-haiku-5-5');
    });

    test('rejects junk, tote QR codes and truncated keys', () {
      for (final s in ['', 'hello', 'TOTE_ID:0x1234', 'sk-ant-short', 'sk-ant-has space in it 1234567890', 'dtp-ai:1:claude', '{"key":"nope"}']) {
        expect(AiKeyPayload.parse(s), isNull, reason: s);
      }
    });
  });

  group('AiSettings', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults to Claude Sonnet 5.5 and not ready without a key', () async {
      final s = AiSettings(secrets: MemorySecretStore());
      await s.load();
      expect(s.provider, AiProvider.claude);
      expect(s.claudeModel, 'claude-sonnet-5-5');
      expect(s.isReady, isFalse);
    });

    test('key goes to the secret store, not prefs, and survives reload', () async {
      final store = MemorySecretStore();
      final s = AiSettings(secrets: store);
      await s.load();
      await s.applyPayload(AiKeyPayload.parse('dtp-ai:1:claude:$claudeKey:claude-opus-5-5')!);
      expect(s.isReady, isTrue);
      expect(store.values.values, contains(claudeKey));
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys()) {
        expect(prefs.get(k).toString(), isNot(contains('sk-ant')));
      }

      final again = AiSettings(secrets: store);
      await again.load();
      expect(again.claudeModel, 'claude-opus-5-5');
      expect(again.hasClaudeKey, isTrue);
      expect(again.statusLine, isNot(contains(claudeKey)), reason: 'status shows a masked key only');
    });

    test('forget and off', () async {
      final s = AiSettings(secrets: MemorySecretStore());
      await s.applyPayload(const AiKeyPayload(AiProvider.claude, claudeKey));
      await s.setProvider(AiProvider.off);
      expect(s.isReady, isFalse);
      await s.setProvider(AiProvider.claude);
      expect(s.isReady, isTrue);
      await s.forgetKey(AiProvider.claude);
      expect(s.isReady, isFalse);
    });

    test('maskKey never reveals the middle', () {
      expect(AiSettings.maskKey(claudeKey), 'sk-ant-…6789');
      expect(AiSettings.maskKey('short'), '••••');
    });
  });
}
