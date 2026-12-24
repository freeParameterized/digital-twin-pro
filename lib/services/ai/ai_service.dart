import 'dart:convert';

import '../debug_logger.dart';
import '../gemini_service.dart';
import '../sorting/category_taxonomy.dart';
import 'ai_settings.dart';
import 'bin_analysis.dart';
import 'claude_client.dart';
import 'grok_client.dart';
import 'image_prep.dart';
import '../../l10n/l10n.dart';

/// Thrown when no AI provider is configured. Callers save the photo and tell
/// the user how to add a key; nothing is faked.
class AiUnavailable implements Exception {
  final String message;
  AiUnavailable([String? message]) : message = message ?? l10nNow.aiUnavailable;
  @override
  String toString() => message;
}

/// A bin as the categorizer sees it.
class BinSummary {
  final String id;
  final String label;
  final Map<String, String> items;
  final String contents;
  const BinSummary({required this.id, required this.label, this.items = const {}, this.contents = ''});
}

const String kBinSystemPrompt = '''
You catalogue the contents of storage bins (totes) from phone photos for a home inventory app. The owner searches this list later to find things, and the app groups bins by category to organise the shelves, so names and categories need to be consistent and searchable.

List every distinct kind of item you can actually see. Use the plain name a person would type into a search box ("Phillips Screwdriver", "AA Batteries", "Christmas Ornaments"). Put identical items in one entry with a count. Count exactly when you can; when items overlap or are partly hidden give your best estimate and set approximate to true; use null for bulk or uncountable things such as loose screws, a tangle of cables, or fabric scraps.

Only list what is visible. Writing on the bin or on a box inside it counts as evidence. If the bin is closed, blurry, or only the outside shows, list what you can and say what you could not see in notes. Give each item a confidence from 0 to 1.

When several photos are attached they show the same bin from different angles or layers. Merge them into one list and never count the same object twice.

When the prompt lists names already used elsewhere in this inventory, reuse those exact names for the same kind of item.

Pick the single category that best fits most of the contents.''';

const String kSpokenSystemPrompt = '''
You turn a spoken description of what is in a storage bin into an item list for a home inventory app. Use plain searchable item names. Use the number the speaker said. If they said "about", "around", "roughly", "maybe" or similar, set approximate to true. If they gave no number for an item, use null. Ignore filler words and anything that is not an item.''';

/// Extra instruction when the app is in Spanish: new names come back in
/// Spanish so they match what the owner types into search. Names already on
/// record stay as written, and categories stay the English enum values (they
/// are keys; the app translates the labels).
const String kSpanishNamesInstruction =
    'The owner uses the app in Spanish. Write the bin label, every new item name and the notes in Latin American Spanish, the plain words a Spanish speaker would type into a search box ("Destornillador Phillips", "Pilas AA", "Adornos de Navidad"). Keep any name listed above exactly as written. Keep brand names as they are.';

const String kSpanishSpokenInstruction = 'The owner uses the app in Spanish. Write item names in Latin American Spanish. Spanish number words count too (dos, tres, una docena); "unos", "unas", "como", "más o menos" and "aproximadamente" mean approximate.';

const String kCategorizeSystemPrompt = '''
You assign each storage bin in a home inventory to exactly one category so the app can place similar bins next to each other on the shelves. Judge by what the bin mostly holds. Bins with nothing listed go in General.''';

/// Chooses Claude, Gemini or Grok per Settings and returns typed results.
class AiService {
  AiService({
    AiSettings? settings,
    ClaudeClient Function(String key, String model)? claudeFactory,
    GeminiService Function()? geminiFactory,
    GrokClient Function(String key, String model)? grokFactory,
  })  : _settings = settings ?? AiSettings.instance,
        _claudeFactory = claudeFactory ?? ((k, m) => ClaudeClient(apiKey: k, model: m)),
        _grokFactory = grokFactory ?? ((k, m) => GrokClient(apiKey: k, model: m)),
        _geminiFactory = geminiFactory ?? (() => GeminiService());

  static AiService instance = AiService();

  final AiSettings _settings;
  final ClaudeClient Function(String key, String model) _claudeFactory;
  final GeminiService Function() _geminiFactory;
  final GrokClient Function(String key, String model) _grokFactory;

  bool get isReady => _settings.isReady;

  String get providerLabel {
    switch (_settings.activeProvider) {
      case AiProvider.claude:
        final m = kClaudeModels.firstWhere((x) => x.id == _settings.claudeModel, orElse: () => kClaudeModels.first);
        return 'Claude ${m.label}';
      case AiProvider.gemini:
        return 'Gemini';
      case AiProvider.grok:
        return 'Grok';
      case AiProvider.off:
      case null:
        return l10nNow.aiProviderOff;
    }
  }

  ClaudeClient _claude() => _claudeFactory(_settings.claudeKey, _settings.claudeModel);

  GrokClient _grok() => _grokFactory(_settings.grokKey, _settings.grokModel);

  /// One request through the selected key provider (Claude or Grok).
  Future<ClaudeReply> _ask({
    required String system,
    required String prompt,
    List<ClaudeImage> images = const [],
    Map<String, dynamic>? schema,
    String schemaName = 'result',
    String effort = 'medium',
  }) async {
    switch (_settings.activeProvider) {
      case AiProvider.claude:
        final client = _claude();
        try {
          return await client.send(system: system, prompt: prompt, images: images, schema: schema, effort: effort);
        } finally {
          client.close();
        }
      case AiProvider.grok:
        final client = _grok();
        try {
          return await client.send(system: system, prompt: prompt, images: images, schema: schema, schemaName: schemaName);
        } finally {
          client.close();
        }
      case AiProvider.gemini:
      case AiProvider.off:
      case null:
        throw AiUnavailable();
    }
  }

  /// Language the AI writes new names in: the app's language.
  String get _lang => AppLanguage.instance.languageCode;

  /// Reads one bin from one or more photos of it.
  Future<BinAnalysis> analyzeBin(
    List<String> photoPaths, {
    String binLabel = '',
    Map<String, String> knownContents = const {},
    List<String> inventoryVocabulary = const [],
  }) async {
    final paths = photoPaths.where((p) => p.isNotEmpty).toList();
    if (paths.isEmpty) return BinAnalysis.empty;
    switch (_settings.activeProvider) {
      case AiProvider.claude:
      case AiProvider.grok:
        return _analyzeWithKey(paths, binLabel, knownContents, inventoryVocabulary);
      case AiProvider.gemini:
        final gemini = _geminiFactory();
        final views = <BinAnalysis>[];
        for (final p in paths.take(4)) {
          views.add(BinAnalysis.parse(await gemini.analyzeToteImage(p), model: 'gemini'));
        }
        return BinAnalysis.mergeViews(views);
      case AiProvider.off:
      case null:
        throw AiUnavailable();
    }
  }

  /// Builds the user prompt. Public for tests.
  static String binPrompt({
    required int photoCount,
    String binLabel = '',
    Map<String, String> knownContents = const {},
    List<String> inventoryVocabulary = const [],
    String language = 'en',
  }) {
    final b = StringBuffer();
    b.writeln(photoCount == 1 ? 'One photo of this bin is attached.' : '$photoCount photos of the same bin are attached.');
    if (binLabel.isNotEmpty) b.writeln('Bin location label: $binLabel.');
    if (knownContents.isNotEmpty) {
      final known = knownContents.entries.take(60).map((e) => '${e.key} (${e.value == '0' ? 'some' : e.value})').join('; ');
      b.writeln('Recorded in this bin before this scan: $known. Keep these names when you see the same items.');
    }
    if (inventoryVocabulary.isNotEmpty) {
      b.writeln('Item names used elsewhere in this inventory: ${inventoryVocabulary.take(150).join('; ')}.');
    }
    if (language == 'es') b.writeln(kSpanishNamesInstruction);
    b.write('Catalogue the contents.');
    return b.toString();
  }

  Future<BinAnalysis> _analyzeWithKey(List<String> paths, String binLabel, Map<String, String> known, List<String> vocab) async {
    // Up to 5 views per request keeps uploads quick on mobile data.
    final images = <ClaudeImage>[];
    for (final p in paths.take(5)) {
      images.add(await prepareImageForUpload(p));
    }
    final reply = await _ask(
      system: kBinSystemPrompt,
      prompt: binPrompt(photoCount: images.length, binLabel: binLabel, knownContents: known, inventoryVocabulary: vocab, language: _lang),
      images: images,
      schema: BinAnalysis.jsonSchema,
      schemaName: 'bin_contents',
      effort: 'medium',
    );
    DebugLogger().log('AI: ${reply.model} read bin $binLabel (${reply.inputTokens} in / ${reply.outputTokens} out)');
    final analysis = BinAnalysis.parse(reply.text, model: reply.model);
    if (analysis.isEmpty && analysis.label.isEmpty && reply.text.trim().isNotEmpty) {
      DebugLogger().log('AI: reply did not parse as a bin list');
    }
    return analysis;
  }

  /// Spoken text -> legacy quantity map ("5", "~5", "0").
  Future<Map<String, String>> parseSpoken(String text) async {
    if (text.trim().isEmpty) return {};
    switch (_settings.activeProvider) {
      case AiProvider.claude:
      case AiProvider.grok:
        final reply = await _ask(
          system: _lang == 'es' ? '$kSpokenSystemPrompt\n\n$kSpanishSpokenInstruction' : kSpokenSystemPrompt,
          prompt: 'Spoken: "${text.replaceAll('"', "'")}"',
          schema: _spokenSchema,
          schemaName: 'spoken_items',
          effort: 'low',
        );
        return BinAnalysis.parse(reply.text).toQuantities();
      case AiProvider.gemini:
        final raw = await _geminiFactory().parseVocalQuantities(text);
        return BinAnalysis.parse(raw).toQuantities();
      case AiProvider.off:
      case null:
        throw AiUnavailable();
    }
  }

  static Map<String, dynamic> get _spokenSchema => {
        'type': 'object',
        'properties': {
          'items': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'name': {'type': 'string'},
                'count': {
                  'anyOf': [
                    {'type': 'integer'},
                    {'type': 'null'},
                  ],
                },
                'approximate': {'type': 'boolean'},
                'confidence': {'type': 'number'},
              },
              'required': ['name', 'count', 'approximate', 'confidence'],
              'additionalProperties': false,
            },
          },
        },
        'required': ['items'],
        'additionalProperties': false,
      };

  /// Bin id -> category. Uses Claude or Grok when available for semantic grouping
  /// (a "Christmas lights" bin is Holiday, not Electrical); otherwise, or on any
  /// failure, the offline keyword taxonomy. Never throws.
  Future<Map<String, String>> categorizeBins(List<BinSummary> bins, {bool allowAi = true}) async {
    final offline = {
      for (final b in bins) b.id: inferCategory(b.items.keys, contents: b.contents),
    };
    final withItems = bins.where((b) => b.items.isNotEmpty || b.contents.trim().isNotEmpty).toList();
    final provider = _settings.activeProvider;
    if (!allowAi || withItems.isEmpty || (provider != AiProvider.claude && provider != AiProvider.grok)) return offline;

    try {
      final lines = StringBuffer();
      for (final b in withItems.take(200)) {
        final items = b.items.isNotEmpty ? b.items.keys.take(25).join(', ') : b.contents.replaceAll('\n', ' ');
        lines.writeln('${b.id} | ${b.label} | $items');
      }
      final reply = await _ask(
        system: kCategorizeSystemPrompt,
        schemaName: 'bin_categories',
        prompt: 'Bins (id | label | contents):\n$lines\nReturn one entry per bin id above.',
        schema: {
          'type': 'object',
          'properties': {
            'bins': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {
                  'id': {'type': 'string'},
                  'category': {'type': 'string', 'enum': kCategoryNames},
                },
                'required': ['id', 'category'],
                'additionalProperties': false,
              },
            },
          },
          'required': ['bins'],
          'additionalProperties': false,
        },
        effort: 'low',
      );
      final obj = jsonDecode(reply.text);
      final out = Map<String, String>.from(offline);
      if (obj is Map && obj['bins'] is List) {
        for (final e in obj['bins'] as List) {
          if (e is Map && out.containsKey(e['id'])) {
            out[e['id'].toString()] = canonicalCategory(e['category']?.toString());
          }
        }
      }
      return out;
    } catch (e) {
      DebugLogger().log('AI categorize failed, using offline categories: $e');
      return offline;
    }
  }
}
