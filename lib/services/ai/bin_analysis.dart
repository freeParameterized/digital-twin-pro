import 'dart:convert';

import '../sorting/category_taxonomy.dart';

/// One kind of item seen in a bin.
class BinItem {
  final String name;

  /// Exact or estimated count. Null means uncountable or bulk ("some", "a pile").
  final int? count;
  final bool approximate;

  /// 0..1 how sure the model is that the item is really there.
  final double confidence;

  const BinItem({required this.name, this.count, this.approximate = false, this.confidence = 1.0});

  /// The legacy quantity string the rest of the app stores: "5", "~5" or "0" (generalized).
  String get quantityString {
    if (count == null || count! <= 0) return '0';
    return approximate ? '~$count' : '$count';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'count': count,
        'approximate': approximate,
        'confidence': confidence,
      };
}

/// What the AI (or a merge of several photos) says is in one bin.
class BinAnalysis {
  final String label;
  final String category;
  final String emojis;
  final List<BinItem> items;
  final String notes;

  /// Which model produced this. Empty for offline or legacy results.
  final String model;

  const BinAnalysis({
    this.label = '',
    this.category = kGeneralCategory,
    this.emojis = '📦',
    this.items = const [],
    this.notes = '',
    this.model = '',
  });

  static const empty = BinAnalysis();

  bool get isEmpty => items.isEmpty;

  /// Items below this confidence are dropped; the model was told to only list
  /// what it can see, so these are mostly guesses about hidden contents.
  static const double minConfidence = 0.35;

  /// JSON schema sent to Claude (structured outputs). Every object has
  /// additionalProperties false and every field required, as the API demands.
  static Map<String, dynamic> get jsonSchema => {
        'type': 'object',
        'properties': {
          'label': {
            'type': 'string',
            'description': 'Short human name for the bin, 1-4 words, e.g. "Drill bits & drivers".',
          },
          'category': {'type': 'string', 'enum': kCategoryNames},
          'emojis': {'type': 'string', 'description': '2 to 5 emojis that summarise the contents.'},
          'items': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'name': {'type': 'string', 'description': 'Singular-or-plural common name, Title Case, no brand unless it identifies the item.'},
                'count': {
                  'anyOf': [
                    {'type': 'integer'},
                    {'type': 'null'},
                  ],
                  'description': 'How many are visible. null when uncountable (loose screws, a pile of cables, fabric scraps).',
                },
                'approximate': {'type': 'boolean', 'description': 'true when the count is an estimate.'},
                'confidence': {'type': 'number', 'description': '0 to 1, how sure you are this item is in the bin.'},
              },
              'required': ['name', 'count', 'approximate', 'confidence'],
              'additionalProperties': false,
            },
          },
          'notes': {'type': 'string', 'description': 'One short sentence: what could not be seen or identified. Empty if nothing.'},
        },
        'required': ['label', 'category', 'emojis', 'items', 'notes'],
        'additionalProperties': false,
      };

  /// Parses model text. Tolerates code fences, prose around the JSON, the old
  /// Gemini shape ({"items": {"Name": "~5"}}), and garbage (returns [empty]).
  static BinAnalysis parse(String? text, {String model = ''}) {
    if (text == null) return empty;
    final obj = _extractJsonObject(text);
    if (obj == null) return empty;
    return fromJson(obj, model: model);
  }

  static BinAnalysis fromJson(Map<String, dynamic> obj, {String model = ''}) {
    final items = <BinItem>[];
    final rawItems = obj['items'];
    if (rawItems is List) {
      for (final e in rawItems) {
        if (e is Map) {
          final item = _itemFromMap(e);
          if (item != null) items.add(item);
        } else if (e is String && e.trim().isNotEmpty) {
          items.add(BinItem(name: _cleanName(e), count: 1, approximate: true, confidence: 0.6));
        }
      }
    } else if (rawItems is Map) {
      // Legacy Gemini shape: name -> 5 | "~5" | 0
      rawItems.forEach((k, v) {
        final name = _cleanName(k.toString());
        if (name.isEmpty || _reservedKeys.contains(name.toLowerCase())) return;
        final q = _parseQuantity(v);
        items.add(BinItem(name: name, count: q.$1, approximate: q.$2));
      });
    }

    final kept = _dedupe(items.where((i) => i.confidence >= minConfidence && i.name.isNotEmpty).toList());
    final rawCategory = obj['category']?.toString();
    final category = categoryByName(rawCategory)?.name ?? inferCategory(kept.map((i) => i.name));
    var emojis = (obj['emojis'] ?? '').toString().trim();
    if (emojis.isEmpty) emojis = categoryByName(category)?.emoji ?? '📦';

    return BinAnalysis(
      label: (obj['label'] ?? '').toString().trim(),
      category: category,
      emojis: emojis,
      items: kept,
      notes: (obj['notes'] ?? '').toString().trim(),
      model: model,
    );
  }

  /// Legacy map used by Tote.itemQuantities.
  Map<String, String> toQuantities() => {for (final i in items) i.name: i.quantityString};

  /// "Hammer, Screwdriver, ..." for the contents field.
  String get description => items.isEmpty ? '' : items.map((i) => i.name).join(', ');

  /// Several photos of the SAME bin from different angles. The same item seen
  /// twice must not be counted twice, so counts merge by maximum, not sum.
  static BinAnalysis mergeViews(List<BinAnalysis> views) {
    final real = views.where((v) => !v.isEmpty || v.label.isNotEmpty).toList();
    if (real.isEmpty) return empty;
    if (real.length == 1) return real.first;
    final merged = _dedupe([for (final v in real) ...v.items]);
    // Category: the most common among views, weighted by item count.
    final votes = <String, int>{};
    for (final v in real) {
      votes[v.category] = (votes[v.category] ?? 0) + (v.items.isEmpty ? 1 : v.items.length);
    }
    final category = votes.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final label = real.map((v) => v.label).firstWhere((l) => l.isNotEmpty, orElse: () => '');
    final emojis = _uniqueEmojis(real.map((v) => v.emojis).join(), max: 5);
    final notes = real.map((v) => v.notes).where((n) => n.isNotEmpty).toSet().join(' ');
    return BinAnalysis(label: label, category: category, emojis: emojis, items: merged, notes: notes, model: real.first.model);
  }

  /// Folds a new scan into what the bin already held. Existing names keep their
  /// spelling. Counts take the larger value (a re-scan sees the same items),
  /// and an exact count beats an estimate.
  static Map<String, String> mergeIntoQuantities(Map<String, String> existing, BinAnalysis scan) {
    final out = Map<String, String>.from(existing);
    final byKey = {for (final k in existing.keys) normalizeItemName(k): k};
    for (final item in scan.items) {
      final key = normalizeItemName(item.name);
      final existingName = byKey[key];
      if (existingName == null) {
        out[item.name] = item.quantityString;
        byKey[key] = item.name;
        continue;
      }
      out[existingName] = _maxQuantity(out[existingName]!, item.quantityString);
    }
    return out;
  }

  /// Lowercase, strip punctuation, simple plural folding. "Screws" == "screw".
  static String normalizeItemName(String name) {
    var s = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final words = s.split(' ');
    if (words.isNotEmpty) {
      var last = words.last;
      if (last.length > 4 && last.endsWith('ies')) {
        last = '${last.substring(0, last.length - 3)}y';
      } else if (last.length > 3 && (last.endsWith('ches') || last.endsWith('shes') || last.endsWith('xes') || last.endsWith('sses'))) {
        last = last.substring(0, last.length - 2);
      } else if (last.length > 3 && last.endsWith('s') && !last.endsWith('ss')) {
        last = last.substring(0, last.length - 1);
      }
      words[words.length - 1] = last;
      s = words.join(' ');
    }
    return s;
  }

  // ---------------------------------------------------------------------------

  static const _reservedKeys = {'items', 'category', 'emojis', 'label', 'notes', 'error'};

  static BinItem? _itemFromMap(Map e) {
    final name = _cleanName((e['name'] ?? '').toString());
    if (name.isEmpty || _reservedKeys.contains(name.toLowerCase())) return null;
    int? count;
    var approx = e['approximate'] == true;
    final c = e['count'];
    if (c is int) {
      count = c;
    } else if (c is double) {
      count = c.round();
    } else if (c is String) {
      final q = _parseQuantity(c);
      count = q.$1;
      approx = approx || q.$2;
    }
    if (count != null && count <= 0) count = null;
    var conf = 1.0;
    final cf = e['confidence'];
    if (cf is num) conf = cf.toDouble().clamp(0.0, 1.0);
    return BinItem(name: name, count: count, approximate: approx, confidence: conf);
  }

  /// (count, approximate). 0 / "0" / unparseable -> (null, false) = generalized.
  static (int?, bool) _parseQuantity(dynamic v) {
    if (v is int) return (v > 0 ? v : null, false);
    if (v is double) return (v > 0 ? v.round() : null, false);
    final s = v?.toString().trim() ?? '';
    final approx = s.startsWith('~') || s.toLowerCase().startsWith('about');
    final n = int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null || n <= 0) return (null, false);
    return (n, approx);
  }

  static String _cleanName(String s) {
    final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1);
  }

  /// Merge duplicates (same normalized name): keep the larger count, the higher
  /// confidence, and exact over approximate when counts tie.
  static List<BinItem> _dedupe(List<BinItem> items) {
    final out = <String, BinItem>{};
    for (final i in items) {
      final key = normalizeItemName(i.name);
      final prev = out[key];
      if (prev == null) {
        out[key] = i;
        continue;
      }
      final pc = prev.count ?? 0, ic = i.count ?? 0;
      int? count;
      bool approx;
      if (prev.count == null && i.count == null) {
        count = null;
        approx = false;
      } else if (pc == ic) {
        count = pc;
        approx = prev.approximate && i.approximate;
      } else if (ic > pc) {
        count = ic;
        approx = i.approximate;
      } else {
        count = pc;
        approx = prev.approximate;
      }
      out[key] = BinItem(
        name: prev.name,
        count: count,
        approximate: approx,
        confidence: prev.confidence > i.confidence ? prev.confidence : i.confidence,
      );
    }
    return out.values.toList();
  }

  static String _maxQuantity(String a, String b) {
    final qa = _parseQuantity(a), qb = _parseQuantity(b);
    if (qa.$1 == null) return b;
    if (qb.$1 == null) return a;
    if (qa.$1! > qb.$1!) return a;
    if (qb.$1! > qa.$1!) return b;
    // Same number: exact wins over estimate.
    return (!qa.$2) ? a : b;
  }

  /// Union of two emoji strings, first-seen order, at most [max].
  static String mergeEmojis(String a, String b, {int max = 5}) => _uniqueEmojis(a + b, max: max);

  static String _uniqueEmojis(String s, {int max = 5}) {
    final seen = <String>[];
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      // Skip variation selectors and joiners; they ride along with the base emoji.
      if (rune == 0xFE0F || rune == 0x200D || ch.trim().isEmpty) continue;
      if (!seen.contains(ch)) seen.add(ch);
      if (seen.length >= max) break;
    }
    return seen.isEmpty ? '📦' : seen.join();
  }

  static Map<String, dynamic>? _extractJsonObject(String text) {
    var t = text.replaceAll(RegExp(r'```(?:json)?'), '').trim();
    final start = t.indexOf('{');
    if (start < 0) return null;
    // Walk to the matching brace, respecting strings.
    var depth = 0;
    var inStr = false;
    var esc = false;
    for (var i = start; i < t.length; i++) {
      final c = t[i];
      if (inStr) {
        if (esc) {
          esc = false;
        } else if (c == '\\') {
          esc = true;
        } else if (c == '"') {
          inStr = false;
        }
        continue;
      }
      if (c == '"') {
        inStr = true;
      } else if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) {
          try {
            final obj = jsonDecode(t.substring(start, i + 1));
            return obj is Map<String, dynamic> ? obj : null;
          } catch (_) {
            return null;
          }
        }
      }
    }
    return null;
  }
}
