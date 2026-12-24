import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../l10n/l10n.dart';
import 'claude_client.dart' show ClaudeException, ClaudeImage, ClaudeReply;

/// Minimal client for Grok with the person's own xAI API key.
///
/// It follows the published REST reference: `Authorization: Bearer <key>`,
/// POST /v1/responses, structured outputs through `text.format`, images as
/// `input_image` parts. `store` is false, so the photos and the answer are
/// not kept on the provider's side for later retrieval.
///
/// Failures are raised as [ClaudeException], the app's one AI error type.
/// Its message is safe to show on screen and never contains the key.
class GrokClient {
  GrokClient({
    required this.apiKey,
    required this.model,
    http.Client? httpClient,
    this.baseUrl = 'https://api.grok.com',
    this.timeout = const Duration(seconds: 150),
    this.maxRetries = 2,
    Future<void> Function(Duration)? sleep,
  })  : _http = httpClient ?? http.Client(),
        _sleep = sleep ?? Future.delayed;

  final String apiKey;
  final String model;
  final String baseUrl;
  final Duration timeout;
  final int maxRetries;
  final http.Client _http;
  final Future<void> Function(Duration) _sleep;

  Map<String, String> get headers => {
        'content-type': 'application/json',
        'authorization': 'Bearer $apiKey',
      };

  /// Builds the request body. Public so tests can check the exact shape.
  Map<String, dynamic> buildBody({
    required String system,
    required String prompt,
    List<ClaudeImage> images = const [],
    Map<String, dynamic>? schema,
    String schemaName = 'result',
    int maxTokens = 16000,
  }) {
    return {
      'model': model,
      'instructions': system,
      'input': [
        {
          'role': 'user',
          'content': [
            for (final img in images)
              {
                'type': 'input_image',
                'image_url': 'data:${img.mediaType};base64,${base64Encode(img.bytes)}',
                'detail': 'high',
              },
            {'type': 'input_text', 'text': prompt},
          ],
        },
      ],
      'max_output_tokens': maxTokens,
      'store': false,
      if (schema != null)
        'text': {
          'format': {'type': 'json_schema', 'name': schemaName, 'schema': schema},
        },
    };
  }

  /// Sends one request and returns the concatenated answer text.
  Future<ClaudeReply> send({
    required String system,
    required String prompt,
    List<ClaudeImage> images = const [],
    Map<String, dynamic>? schema,
    String schemaName = 'result',
    int maxTokens = 16000,
  }) async {
    if (apiKey.isEmpty) {
      throw ClaudeException(l10nNow.grokNoKey);
    }
    final body = jsonEncode(buildBody(
      system: system,
      prompt: prompt,
      images: images,
      schema: schema,
      schemaName: schemaName,
      maxTokens: maxTokens,
    ));
    final uri = Uri.parse('$baseUrl/v1/responses');

    ClaudeException? last;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      http.Response res;
      try {
        res = await _http.post(uri, headers: headers, body: body).timeout(timeout);
      } on TimeoutException {
        last = ClaudeException(l10nNow.grokTimeout, retryable: true);
        if (attempt < maxRetries) {
          await _sleep(_backoff(attempt, null));
          continue;
        }
        throw last;
      } catch (_) {
        // SocketException, handshake errors, no network.
        last = ClaudeException(l10nNow.grokOffline, retryable: true);
        if (attempt < maxRetries) {
          await _sleep(_backoff(attempt, null));
          continue;
        }
        throw last;
      }

      final text = _decode(res);
      if (res.statusCode == 200) return parseReply(text);

      last = errorFor(res.statusCode, text);
      if (last.retryable && attempt < maxRetries) {
        await _sleep(_backoff(attempt, res.headers['retry-after']));
        continue;
      }
      throw last;
    }
    throw last ?? ClaudeException(l10nNow.grokUnreadable);
  }

  /// Key check: GET /v1/models lists the models this key can use.
  Future<String> verify() async {
    if (apiKey.isEmpty) throw ClaudeException(l10nNow.claudeNoKeyToTest);
    http.Response res;
    try {
      res = await _http
          .get(Uri.parse('$baseUrl/v1/models'), headers: {'authorization': 'Bearer $apiKey'})
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ClaudeException(l10nNow.grokOffline, retryable: true);
    }
    if (res.statusCode == 200) return 'Grok ($model)';
    throw errorFor(res.statusCode, _decode(res));
  }

  static String _decode(http.Response res) => utf8.decode(res.bodyBytes, allowMalformed: true);

  static ClaudeReply parseReply(String body) {
    Map<String, dynamic> obj;
    try {
      obj = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw ClaudeException(l10nNow.grokUnreadable);
    }
    if (obj['error'] != null) {
      final msg = _errorMessage(obj);
      throw ClaudeException(msg.isEmpty ? l10nNow.grokUnreadable : msg);
    }
    final status = (obj['status'] ?? '').toString();
    final served = (obj['model'] ?? '').toString();
    final buf = StringBuffer();
    var refused = false;
    final output = obj['output'];
    if (output is List) {
      for (final item in output) {
        if (item is! Map || item['type'] != 'message') continue;
        final content = item['content'];
        if (content is! List) continue;
        for (final part in content) {
          if (part is! Map) continue;
          if (part['type'] == 'output_text' && part['text'] is String) {
            buf.write(part['text']);
          } else if (part['type'] == 'refusal') {
            refused = true;
          }
        }
      }
    }
    if (buf.isEmpty && refused) throw ClaudeException(l10nNow.grokDeclined);
    if (buf.isEmpty && status == 'incomplete') throw ClaudeException(l10nNow.grokOutOfRoom);
    final usage = obj['usage'];
    int tok(String a, String b) {
      if (usage is Map) {
        final v = usage[a] ?? usage[b];
        if (v is int) return v;
      }
      return 0;
    }

    return ClaudeReply(buf.toString(), served, status, tok('input_tokens', 'prompt_tokens'), tok('output_tokens', 'completion_tokens'));
  }

  static ClaudeException errorFor(int status, String body) {
    var detail = '';
    try {
      final obj = jsonDecode(body);
      if (obj is Map) detail = _errorMessage(obj);
    } catch (_) {}
    switch (status) {
      case 401:
        return ClaudeException(l10nNow.grokKeyRejected, statusCode: status);
      case 413:
        return ClaudeException(l10nNow.claudeTooLarge, statusCode: status);
      case 429:
        return ClaudeException(l10nNow.grokRateLimit, statusCode: status, retryable: true);
      case 500:
      case 502:
      case 503:
      case 504:
      case 529:
        return ClaudeException(l10nNow.grokBusy, statusCode: status, retryable: true);
    }
    return ClaudeException(detail.isEmpty ? l10nNow.grokError(status) : l10nNow.grokErrorDetail(status, detail), statusCode: status, retryable: status >= 500);
  }

  /// The service's own error text, whatever shape it arrives in. Shortened so
  /// it fits a snackbar.
  static String _errorMessage(Map obj) {
    final e = obj['error'];
    var msg = '';
    if (e is String) {
      msg = e;
    } else if (e is Map) {
      msg = (e['message'] ?? e['code'] ?? '').toString();
    }
    if (msg.isEmpty && obj['message'] is String) msg = obj['message'] as String;
    msg = msg.replaceAll(RegExp(r'\s+'), ' ').trim();
    return msg.length > 200 ? '${msg.substring(0, 200)}…' : msg;
  }

  Duration _backoff(int attempt, String? retryAfter) {
    final ra = int.tryParse(retryAfter ?? '');
    if (ra != null && ra > 0) return Duration(seconds: min(ra, 30));
    return Duration(milliseconds: 800 * pow(2, attempt).toInt() + Random().nextInt(400));
  }

  void close() => _http.close();
}
