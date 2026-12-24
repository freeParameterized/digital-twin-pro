import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import '../../l10n/l10n.dart';

/// Raised for any Claude call that did not produce usable output.
/// [userMessage] is safe to show on screen (never contains the key).
class ClaudeException implements Exception {
  final String userMessage;
  final int? statusCode;
  final bool retryable;
  const ClaudeException(this.userMessage, {this.statusCode, this.retryable = false});
  // Messages come from l10nNow, so they show in the app's language.
  @override
  String toString() => 'ClaudeException($statusCode): $userMessage';
}

/// One image to send, already resized and encoded.
class ClaudeImage {
  final List<int> bytes;
  final String mediaType;
  const ClaudeImage(this.bytes, this.mediaType);
}

/// Result text plus which model actually answered (a server-side fallback can
/// hand the turn to another model).
class ClaudeReply {
  final String text;
  final String model;
  final String stopReason;
  final int inputTokens;
  final int outputTokens;
  const ClaudeReply(this.text, this.model, this.stopReason, this.inputTokens, this.outputTokens);
}

/// Minimal Messages API client over HTTPS. There is no official Dart SDK, so
/// this follows the documented REST shape: x-api-key + anthropic-version
/// headers, POST /v1/messages, structured outputs through output_config.format.
class ClaudeClient {
  ClaudeClient({
    required this.apiKey,
    required this.model,
    http.Client? httpClient,
    this.baseUrl = 'https://api.anthropic.com',
    this.timeout = const Duration(seconds: 150),
    this.maxRetries = 2,
    Future<void> Function(Duration)? sleep,
  })  : _http = httpClient ?? http.Client(),
        _sleep = sleep ?? Future.delayed;

  static const apiVersion = '2026-10-21';
  static const fallbackBeta = 'server-side-fallback-2026-07-01';

  final String apiKey;
  final String model;
  final String baseUrl;
  final Duration timeout;
  final int maxRetries;
  final http.Client _http;
  final Future<void> Function(Duration) _sleep;

  /// Haiku has no server-side refusal fallback; Opus and Sonnet take "default".
  /// Turned off for the rest of this client's life if the API rejects it.
  bool _fallbackRejected = false;
  bool get supportsServerFallback => !_fallbackRejected && !model.startsWith('claude-haiku');

  Map<String, String> get headers => {
        'content-type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': apiVersion,
        if (supportsServerFallback) 'anthropic-beta': fallbackBeta,
      };

  /// Builds the request body. Public so tests can check the exact shape.
  Map<String, dynamic> buildBody({
    required String system,
    required String prompt,
    List<ClaudeImage> images = const [],
    Map<String, dynamic>? schema,
    String effort = 'medium',
    int maxTokens = 16000,
  }) {
    return {
      'model': model,
      'max_tokens': maxTokens,
      'system': system,
      'messages': [
        {
          'role': 'user',
          'content': [
            for (final img in images)
              {
                'type': 'image',
                'source': {'type': 'base64', 'media_type': img.mediaType, 'data': base64Encode(img.bytes)},
              },
            {'type': 'text', 'text': prompt},
          ],
        },
      ],
      'output_config': {
        'effort': effort,
        if (schema != null) 'format': {'type': 'json_schema', 'schema': schema},
      },
      if (supportsServerFallback) 'fallbacks': 'default',
    };
  }

  /// Sends one request and returns the concatenated text blocks.
  Future<ClaudeReply> send({
    required String system,
    required String prompt,
    List<ClaudeImage> images = const [],
    Map<String, dynamic>? schema,
    String effort = 'medium',
    int maxTokens = 16000,
  }) async {
    if (apiKey.isEmpty) {
      throw ClaudeException(l10nNow.claudeNoKey);
    }
    String encode() => jsonEncode(buildBody(
          system: system,
          prompt: prompt,
          images: images,
          schema: schema,
          effort: effort,
          maxTokens: maxTokens,
        ));
    var body = encode();
    final uri = Uri.parse('$baseUrl/v1/messages');

    ClaudeException? last;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      http.Response res;
      try {
        res = await _http.post(uri, headers: headers, body: body).timeout(timeout);
      } on TimeoutException {
        last = ClaudeException(l10nNow.claudeTimeout, retryable: true);
        if (attempt < maxRetries) {
          await _sleep(_backoff(attempt, null));
          continue;
        }
        throw last;
      } catch (_) {
        // SocketException, handshake errors, no network.
        last = ClaudeException(l10nNow.claudeOffline, retryable: true);
        if (attempt < maxRetries) {
          await _sleep(_backoff(attempt, null));
          continue;
        }
        throw last;
      }

      if (res.statusCode == 200) return parseReply(res.body);

      // The refusal fallback is an optional extra. If this account or API
      // version rejects it, drop it and resend once instead of failing.
      if (res.statusCode == 400 && supportsServerFallback && res.body.toLowerCase().contains('fallback')) {
        _fallbackRejected = true;
        body = encode();
        attempt--;
        continue;
      }

      last = errorFor(res.statusCode, res.body);
      if (last.retryable && attempt < maxRetries) {
        await _sleep(_backoff(attempt, res.headers['retry-after']));
        continue;
      }
      throw last;
    }
    throw last ?? ClaudeException(l10nNow.claudeFailed);
  }

  /// Cheap key check: GET /v1/models/{model}. Costs no tokens.
  Future<String> verify() async {
    if (apiKey.isEmpty) throw ClaudeException(l10nNow.claudeNoKeyToTest);
    http.Response res;
    try {
      res = await _http
          .get(Uri.parse('$baseUrl/v1/models/$model'), headers: {
            'x-api-key': apiKey,
            'anthropic-version': apiVersion,
          })
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ClaudeException(l10nNow.claudeNoConnection, retryable: true);
    }
    if (res.statusCode == 200) {
      try {
        final obj = jsonDecode(res.body);
        if (obj is Map && obj['display_name'] is String) return obj['display_name'] as String;
      } catch (_) {}
      return model;
    }
    throw errorFor(res.statusCode, res.body);
  }

  static ClaudeReply parseReply(String body) {
    Map<String, dynamic> obj;
    try {
      obj = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw ClaudeException(l10nNow.claudeUnreadable);
    }
    final stop = (obj['stop_reason'] ?? '').toString();
    final served = (obj['model'] ?? '').toString();
    if (stop == 'refusal') {
      throw ClaudeException(l10nNow.claudeDeclined);
    }
    final buf = StringBuffer();
    final content = obj['content'];
    if (content is List) {
      for (final block in content) {
        if (block is Map && block['type'] == 'text' && block['text'] is String) {
          buf.write(block['text']);
        }
      }
    }
    if (stop == 'max_tokens' && buf.isEmpty) {
      throw ClaudeException(l10nNow.claudeOutOfRoom);
    }
    final usage = obj['usage'];
    int tok(String k) => (usage is Map && usage[k] is int) ? usage[k] as int : 0;
    return ClaudeReply(buf.toString(), served, stop, tok('input_tokens'), tok('output_tokens'));
  }

  static ClaudeException errorFor(int status, String body) {
    String apiMsg = '';
    try {
      final obj = jsonDecode(body);
      if (obj is Map && obj['error'] is Map) apiMsg = (obj['error']['message'] ?? '').toString();
    } catch (_) {}
    switch (status) {
      case 400:
        return ClaudeException(apiMsg.isEmpty ? l10nNow.claudeRejected : l10nNow.claudeRejectedDetail(apiMsg), statusCode: status);
      case 401:
        return ClaudeException(l10nNow.claudeKeyRejected, statusCode: status);
      case 403:
        return ClaudeException(l10nNow.claudeModelForbidden, statusCode: status);
      case 404:
        return ClaudeException(l10nNow.claudeModelMissing, statusCode: status);
      case 413:
        return ClaudeException(l10nNow.claudeTooLarge, statusCode: status);
      case 429:
        return ClaudeException(l10nNow.claudeRateLimit, statusCode: status, retryable: true);
      case 529:
      case 500:
      case 502:
      case 503:
      case 504:
        return ClaudeException(l10nNow.claudeBusy, statusCode: status, retryable: true);
    }
    return ClaudeException(apiMsg.isEmpty ? l10nNow.claudeErrorStatus(status) : l10nNow.claudeErrorStatusDetail(status, apiMsg), statusCode: status, retryable: status >= 500);
  }

  Duration _backoff(int attempt, String? retryAfter) {
    final ra = int.tryParse(retryAfter ?? '');
    if (ra != null && ra > 0) return Duration(seconds: min(ra, 30));
    return Duration(milliseconds: 800 * pow(2, attempt).toInt() + Random().nextInt(400));
  }

  void close() => _http.close();
}
