import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:free_inventory_management_system/services/ai/ai_service.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';
import 'package:free_inventory_management_system/services/ai/bin_analysis.dart';
import 'package:free_inventory_management_system/services/ai/claude_client.dart';

String okBody(String text, {String model = 'claude-sonnet-5-5', String stop = 'end_turn'}) => jsonEncode({
      'id': 'msg_1',
      'type': 'message',
      'role': 'assistant',
      'model': model,
      'content': [
        {'type': 'thinking', 'thinking': '', 'signature': 'x'},
        {'type': 'text', 'text': text},
      ],
      'stop_reason': stop,
      'usage': {'input_tokens': 1200, 'output_tokens': 80},
    });

Future<void> noSleep(Duration _) async {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('request shape', () {
    test('headers, model, structured output, fallback', () async {
      late http.Request seen;
      final client = ClaudeClient(
        apiKey: 'sk-ant-test-123456789012345',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((req) async {
          seen = req;
          return http.Response(okBody('{"items":[]}'), 200);
        }),
        sleep: noSleep,
      );
      await client.send(
        system: 'sys',
        prompt: 'hello',
        images: const [ClaudeImage([1, 2, 3], 'image/jpeg')],
        schema: BinAnalysis.jsonSchema,
      );
      expect(seen.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(seen.headers['x-api-key'], 'sk-ant-test-123456789012345');
      expect(seen.headers['anthropic-version'], ClaudeClient.apiVersion);
      expect(seen.headers['anthropic-beta'], ClaudeClient.fallbackBeta);
      final body = jsonDecode(seen.body) as Map<String, dynamic>;
      expect(body['model'], 'claude-sonnet-5-5');
      expect(body['max_tokens'], 16000);
      expect(body['fallbacks'], 'default');
      expect(body.containsKey('temperature'), isFalse);
      expect(body.containsKey('thinking'), isFalse, reason: 'adaptive thinking is the default; never send disabled/budget');
      expect(body['output_config']['effort'], 'medium');
      expect(body['output_config']['format']['type'], 'json_schema');
      final content = body['messages'][0]['content'] as List;
      expect(content.first['type'], 'image');
      expect(content.first['source']['media_type'], 'image/jpeg');
      expect(content.first['source']['data'], base64Encode([1, 2, 3]));
      expect(content.last, {'type': 'text', 'text': 'hello'});
    });

    test('Haiku gets no fallback parameter or beta header', () {
      final c = ClaudeClient(apiKey: 'k', model: 'claude-haiku-5-5');
      expect(c.headers.containsKey('anthropic-beta'), isFalse);
      expect(c.buildBody(system: 's', prompt: 'p').containsKey('fallbacks'), isFalse);
    });
  });

  group('responses', () {
    test('joins text blocks and skips thinking blocks', () {
      final r = ClaudeClient.parseReply(okBody('{"a":1}', model: 'claude-opus-5-5'));
      expect(r.text, '{"a":1}');
      expect(r.model, 'claude-opus-5-5');
      expect(r.inputTokens, 1200);
    });

    test('refusal becomes a readable error', () {
      expect(() => ClaudeClient.parseReply(okBody('', stop: 'refusal')), throwsA(isA<ClaudeException>()));
    });

    test('401 is not retried and says to rescan the key', () async {
      var calls = 0;
      final c = ClaudeClient(
        apiKey: 'sk-ant-bad',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((_) async {
          calls++;
          return http.Response('{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}', 401);
        }),
        sleep: noSleep,
      );
      await expectLater(
        c.send(system: 's', prompt: 'p'),
        throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'msg', contains('Scan a fresh key'))),
      );
      expect(calls, 1);
    });

    test('529 overload is retried, then succeeds', () async {
      var calls = 0;
      final c = ClaudeClient(
        apiKey: 'sk-ant-x',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((_) async {
          calls++;
          return calls < 3 ? http.Response('{"error":{"message":"Overloaded"}}', 529) : http.Response(okBody('ok'), 200);
        }),
        sleep: noSleep,
      );
      final r = await c.send(system: 's', prompt: 'p');
      expect(r.text, 'ok');
      expect(calls, 3);
    });

    test('network failure after retries reports offline, photo is safe', () async {
      final c = ClaudeClient(
        apiKey: 'sk-ant-x',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((_) async => throw Exception('SocketException')),
        sleep: noSleep,
      );
      await expectLater(
        c.send(system: 's', prompt: 'p'),
        throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'msg', contains('No connection'))),
      );
    });

    test('empty key fails before any network call', () async {
      final c = ClaudeClient(apiKey: '', model: 'claude-sonnet-5-5', httpClient: MockClient((_) async => fail('no call')));
      await expectLater(c.send(system: 's', prompt: 'p'), throwsA(isA<ClaudeException>()));
    });

    test('a rejected fallback parameter is dropped and the request resent once', () async {
      final bodies = <Map<String, dynamic>>[];
      final c = ClaudeClient(
        apiKey: 'sk-ant-x',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((req) async {
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          if (bodies.length == 1) {
            return http.Response('{"type":"error","error":{"type":"invalid_request_error","message":"fallbacks: unexpected parameter"}}', 400);
          }
          expect(req.headers.containsKey('anthropic-beta'), isFalse);
          return http.Response(okBody('ok'), 200);
        }),
        sleep: noSleep,
      );
      expect((await c.send(system: 's', prompt: 'p')).text, 'ok');
      expect(bodies.length, 2);
      expect(bodies.first.containsKey('fallbacks'), isTrue);
      expect(bodies.last.containsKey('fallbacks'), isFalse);
    });

    test('verify uses the free models endpoint', () async {
      late http.Request seen;
      final c = ClaudeClient(
        apiKey: 'sk-ant-x',
        model: 'claude-sonnet-5-5',
        httpClient: MockClient((req) async {
          seen = req;
          return http.Response('{"id":"claude-sonnet-5-5","display_name":"Claude Sonnet 5.5"}', 200);
        }),
      );
      expect(await c.verify(), 'Claude Sonnet 5.5');
      expect(seen.method, 'GET');
      expect(seen.url.path, '/v1/models/claude-sonnet-5-5');
    });
  });

  group('AiService', () {
    test('prompt carries known contents and inventory vocabulary', () {
      final p = AiService.binPrompt(
        photoCount: 2,
        binLabel: 'B3',
        knownContents: {'Hammer': '1', 'Screws': '0'},
        inventoryVocabulary: ['Hammer', 'AA Batteries'],
      );
      expect(p, contains('2 photos of the same bin'));
      expect(p, contains('B3'));
      expect(p, contains('Hammer (1); Screws (some)'));
      expect(p, contains('AA Batteries'));
    });

    test('no key means AiUnavailable, never fake data', () async {
      final settings = AiSettings(secrets: MemorySecretStore());
      final svc = AiService(settings: settings);
      expect(svc.isReady, isFalse);
      await expectLater(svc.parseSpoken('two hammers'), throwsA(isA<AiUnavailable>()));
    });

    test('categorizeBins falls back offline and merges Claude answers', () async {
      final settings = AiSettings(secrets: MemorySecretStore());
      await settings.applyPayload(const AiKeyPayload(AiProvider.claude, 'sk-ant-abcdefghijklmnopqrstuvwxyz'));
      final svc = AiService(
        settings: settings,
        claudeFactory: (k, m) => ClaudeClient(
          apiKey: k,
          model: m,
          sleep: noSleep,
          httpClient: MockClient((req) async => http.Response(
                okBody(jsonEncode({
                  'bins': [
                    {'id': 'a', 'category': 'Holiday & Decor'},
                    {'id': 'zzz', 'category': 'Tools'},
                  ]
                })),
                200,
              )),
        ),
      );
      final out = await svc.categorizeBins(const [
        BinSummary(id: 'a', label: 'A1', items: {'String Lights': '3'}),
        BinSummary(id: 'b', label: 'A2', items: {'Hammer': '1'}),
        BinSummary(id: 'c', label: 'A3'),
      ]);
      expect(out, {'a': 'Holiday & Decor', 'b': 'Tools', 'c': 'General'});
    });
  });
}
