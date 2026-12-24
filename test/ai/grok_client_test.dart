import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:free_inventory_management_system/services/ai/ai_service.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';
import 'package:free_inventory_management_system/services/ai/bin_analysis.dart';
import 'package:free_inventory_management_system/services/ai/claude_client.dart';
import 'package:free_inventory_management_system/services/ai/grok_client.dart';

const grokKey = 'xai-abcdefghijklmnopqrstuvwxyz0123456789';
const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

String okBody(String text, {String status = 'completed'}) => jsonEncode({
      'id': 'resp_1',
      'object': 'response',
      'model': 'grok-4.7',
      'status': status,
      'output': [
        {'type': 'reasoning', 'summary': [], 'status': 'completed'},
        {
          'type': 'message',
          'role': 'assistant',
          'status': 'completed',
          'content': [
            {'type': 'output_text', 'text': text, 'annotations': []},
          ],
        },
      ],
      'usage': {'input_tokens': 900, 'output_tokens': 40, 'total_tokens': 940},
    });

Future<void> noSleep(Duration _) async {}

GrokClient clientWith(MockClient mock) => GrokClient(apiKey: grokKey, model: 'grok-4.7', httpClient: mock, sleep: noSleep);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('request shape', () {
    test('bearer key, responses endpoint, image then text, schema, nothing stored', () async {
      late http.Request seen;
      final client = clientWith(MockClient((req) async {
        seen = req;
        return http.Response(okBody('{"items":[]}'), 200, headers: jsonHeaders);
      }));
      final reply = await client.send(
        system: 'sys',
        prompt: 'hello',
        images: const [ClaudeImage([1, 2, 3], 'image/jpeg')],
        schema: BinAnalysis.jsonSchema,
        schemaName: 'bin_contents',
      );
      expect(seen.url.toString(), 'https://api.grok.com/v1/responses');
      expect(seen.headers['authorization'], 'Bearer $grokKey');
      final body = jsonDecode(seen.body) as Map<String, dynamic>;
      expect(body['model'], 'grok-4.7');
      expect(body['instructions'], 'sys');
      expect(body['store'], isFalse, reason: 'photos and answers are not kept for later retrieval');
      expect(body['max_output_tokens'], 16000);
      expect(body['text']['format']['type'], 'json_schema');
      expect(body['text']['format']['name'], 'bin_contents');
      expect(body['text']['format']['schema'], BinAnalysis.jsonSchema);
      final content = body['input'][0]['content'] as List;
      expect(body['input'][0]['role'], 'user');
      expect(content[0]['type'], 'input_image');
      expect(content[0]['image_url'], 'data:image/jpeg;base64,${base64Encode([1, 2, 3])}');
      expect(content[1], {'type': 'input_text', 'text': 'hello'});
      expect(reply.text, '{"items":[]}');
      expect(reply.model, 'grok-4.7');
      expect(reply.inputTokens, 900);
      expect(reply.outputTokens, 40);
    });

    test('no schema means no text.format; the key never goes in the body', () async {
      final client = GrokClient(apiKey: grokKey, model: 'grok-4.7');
      final body = client.buildBody(system: 's', prompt: 'p');
      expect(body.containsKey('text'), isFalse);
      expect(jsonEncode(body), isNot(contains(grokKey)));
      client.close();
    });

    test('key check lists models and costs no request to /responses', () async {
      final paths = <String>[];
      final client = clientWith(MockClient((req) async {
        paths.add('${req.method} ${req.url.path}');
        return http.Response('{"data":[{"id":"grok-4.7","object":"model"}],"object":"list"}', 200, headers: jsonHeaders);
      }));
      expect(await client.verify(), 'Grok (grok-4.7)');
      expect(paths, ['GET /v1/models']);
    });
  });

  group('replies', () {
    test('text is joined from message parts; reasoning items are ignored; emoji survive', () {
      final r = GrokClient.parseReply(okBody('{"emojis":"🛠️"}'));
      expect(r.text, '{"emojis":"🛠️"}');
      expect(r.stopReason, 'completed');
    });

    test('a refusal with no text is reported as declined', () {
      final body = jsonEncode({
        'status': 'completed',
        'output': [
          {
            'type': 'message',
            'content': [
              {'type': 'refusal', 'refusal': 'no'},
            ],
          },
        ],
      });
      expect(() => GrokClient.parseReply(body), throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'message', contains('declined'))));
    });

    test('an incomplete reply with no text says it ran out of room', () {
      final body = jsonEncode({'status': 'incomplete', 'output': []});
      expect(() => GrokClient.parseReply(body), throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'message', contains('ran out of room'))));
    });

    test('an error object in a 200 reply is raised, not read as an empty bin', () {
      final body = jsonEncode({'error': {'message': 'model failed'}, 'output': []});
      expect(() => GrokClient.parseReply(body), throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'message', 'model failed')));
    });

    test('garbage is unreadable, not a crash', () {
      expect(() => GrokClient.parseReply('<html>'), throwsA(isA<ClaudeException>()));
    });
  });

  group('errors', () {
    test('401 says the key was rejected and never shows the key', () async {
      final client = clientWith(MockClient((_) async => http.Response('{"error":"Incorrect API key provided: $grokKey"}', 401, headers: jsonHeaders)));
      try {
        await client.send(system: 's', prompt: 'p');
        fail('expected an error');
      } on ClaudeException catch (e) {
        expect(e.statusCode, 401);
        expect(e.userMessage, contains('rejected'));
        expect(e.userMessage, isNot(contains(grokKey)));
      }
    });

    test('429 and 503 are retried, then the answer is used', () async {
      var calls = 0;
      final client = clientWith(MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('{"error":"slow down"}', 429, headers: jsonHeaders);
        if (calls == 2) return http.Response('busy', 503);
        return http.Response(okBody('ok'), 200, headers: jsonHeaders);
      }));
      final r = await client.send(system: 's', prompt: 'p');
      expect(r.text, 'ok');
      expect(calls, 3);
    });

    test('other failures carry the service message and are not retried', () async {
      var calls = 0;
      final client = clientWith(MockClient((_) async {
        calls++;
        return http.Response('{"error":{"message":"No credits on this team"}}', 403, headers: jsonHeaders);
      }));
      await expectLater(
        client.send(system: 's', prompt: 'p'),
        throwsA(isA<ClaudeException>().having((e) => e.userMessage, 'message', allOf(contains('403'), contains('No credits on this team')))),
      );
      expect(calls, 1);
    });

    test('no key is caught before any request', () async {
      var calls = 0;
      final client = GrokClient(apiKey: '', model: 'grok-4.7', httpClient: MockClient((_) async {
        calls++;
        return http.Response('', 200);
      }));
      await expectLater(client.send(system: 's', prompt: 'p'), throwsA(isA<ClaudeException>()));
      expect(calls, 0);
    });
  });

  group('settings and service', () {
    test('a pasted xai- key is recognised as Grok, in every accepted form', () {
      expect(AiKeyPayload.parse(grokKey)!.provider, AiProvider.grok);
      final p = AiKeyPayload.parse('dtp-ai:1:grok:$grokKey:grok-4.7')!;
      expect(p.provider, AiProvider.grok);
      expect(p.key, grokKey);
      expect(p.model, 'grok-4.7');
      expect(AiKeyPayload.parse('dtp-ai:1:grok:$grokKey:not-a-model')!.model, isNull);
      expect(AiKeyPayload.parse('{"provider":"xai","key":"$grokKey"}')!.provider, AiProvider.grok);
      expect(AiKeyPayload.parse('xai-short'), isNull);
    });

    test('the old PC pairing code is no longer accepted', () {
      expect(AiKeyPayload.parse('dtp-ai:1:pc:${'a' * 40}:http://example.com:1234'), isNull);
    });

    test('Grok key lives in the secret store, switches the provider, survives reload, can be forgotten', () async {
      final store = MemorySecretStore();
      final s = AiSettings(secrets: store);
      await s.load();
      await s.applyPayload(AiKeyPayload.parse(grokKey)!);
      expect(s.provider, AiProvider.grok);
      expect(s.isReady, isTrue);
      expect(s.usesOwnKey, isTrue);
      expect(store.values.values, contains(grokKey));
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys()) {
        expect(prefs.get(k).toString(), isNot(contains('xai-')));
      }
      expect(s.statusLine, isNot(contains(grokKey)), reason: 'status shows a masked key only');

      final again = AiSettings(secrets: store);
      await again.load();
      expect(again.provider, AiProvider.grok);
      expect(again.hasGrokKey, isTrue);
      await again.forgetKey(AiProvider.grok);
      expect(again.isReady, isFalse);
      expect(store.values.values, isNot(contains(grokKey)));
    });

    test('with Grok selected the service sends spoken lists to Grok and returns quantities', () async {
      final s = AiSettings(secrets: MemorySecretStore());
      await s.applyPayload(AiKeyPayload.parse(grokKey)!);
      late Map<String, dynamic> sent;
      final svc = AiService(
        settings: s,
        grokFactory: (k, m) => GrokClient(
          apiKey: k,
          model: m,
          sleep: noSleep,
          httpClient: MockClient((req) async {
            sent = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              okBody('{"items":[{"name":"Hammer","count":2,"approximate":false,"confidence":1},{"name":"Nails","count":10,"approximate":true,"confidence":0.9}]}'),
              200,
              headers: jsonHeaders,
            );
          }),
        ),
      );
      expect(svc.isReady, isTrue);
      expect(svc.providerLabel, 'Grok');
      final q = await svc.parseSpoken('two hammers and about ten nails');
      expect(q, {'Hammer': '2', 'Nails': '~10'});
      expect(sent['model'], 'grok-4.7');
      expect(sent['text']['format']['name'], 'spoken_items');
    });
  });
}
