import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/services/ai/bin_analysis.dart';
import 'package:free_inventory_management_system/services/sorting/category_taxonomy.dart';

void main() {
  group('BinAnalysis.parse', () {
    test('reads the structured Claude shape', () {
      final a = BinAnalysis.parse('''
{"label":"Drill kit","category":"Tools","emojis":"🛠️🔩",
 "items":[{"name":"cordless drill","count":1,"approximate":false,"confidence":0.95},
          {"name":"Drill Bits","count":20,"approximate":true,"confidence":0.8},
          {"name":"Loose screws","count":null,"approximate":false,"confidence":0.9},
          {"name":"Mystery thing","count":1,"approximate":false,"confidence":0.1}],
 "notes":"Bottom layer hidden."}''', model: 'claude-sonnet-5-5');
      expect(a.label, 'Drill kit');
      expect(a.category, 'Tools');
      expect(a.model, 'claude-sonnet-5-5');
      expect(a.toQuantities(), {'Cordless drill': '1', 'Drill Bits': '~20', 'Loose screws': '0'});
      expect(a.notes, contains('hidden'));
    });

    test('tolerates code fences and prose around the JSON', () {
      final a = BinAnalysis.parse('Sure!\n```json\n{"items":[{"name":"Tape","count":2,"approximate":false,"confidence":1}],"category":"Office & Paper","emojis":"📎","label":"","notes":""}\n```\nDone.');
      expect(a.toQuantities(), {'Tape': '2'});
    });

    test('braces inside strings do not break extraction', () {
      final a = BinAnalysis.parse('{"label":"Set {A}","category":"Craft","emojis":"","items":[{"name":"Glue } stick","count":3,"approximate":false,"confidence":1}],"notes":""}');
      expect(a.label, 'Set {A}');
      expect(a.items.single.name, 'Glue } stick');
      expect(a.emojis, '✂️', reason: 'falls back to the category emoji');
    });

    test('reads the legacy Gemini map shape without treating keys as items', () {
      final a = BinAnalysis.parse('{"items": {"T-Shirts": "~5", "Jacket": 1, "Socks": 0}, "emojis": "👕🧥", "category": "Tops"}');
      expect(a.toQuantities(), {'T-Shirts': '~5', 'Jacket': '1', 'Socks': '0'});
      expect(a.category, 'Clothing');
    });

    test('garbage and errors yield an empty analysis, never fake items', () {
      for (final bad in [null, '', 'no json here', '{"error": "Unknown"}', '{"items": "oops"}', '[1,2,3]', '{broken']) {
        final a = BinAnalysis.parse(bad);
        expect(a.items, isEmpty, reason: '$bad');
      }
    });

    test('unknown category falls back to an inferred one', () {
      final a = BinAnalysis.parse('{"category":"Stuff","items":[{"name":"Hammer","count":1,"approximate":false,"confidence":1},{"name":"Wrench","count":2,"approximate":false,"confidence":1}]}');
      expect(a.category, 'Tools');
    });

    test('duplicate names collapse, keeping the larger count', () {
      final a = BinAnalysis.parse('{"items":[{"name":"Screw","count":10,"approximate":true,"confidence":0.7},{"name":"screws","count":14,"approximate":false,"confidence":0.9}]}');
      expect(a.items.length, 1);
      expect(a.items.single.quantityString, '14');
    });
  });

  group('merging views of the same bin', () {
    test('mergeViews takes the max count instead of summing', () {
      final front = BinAnalysis.parse('{"category":"Tools","items":[{"name":"Hammer","count":1,"approximate":false,"confidence":1},{"name":"Pliers","count":2,"approximate":false,"confidence":1}]}');
      final top = BinAnalysis.parse('{"category":"Tools","items":[{"name":"hammer","count":1,"approximate":false,"confidence":1},{"name":"Tape Measure","count":1,"approximate":false,"confidence":1}]}');
      final m = BinAnalysis.mergeViews([front, top]);
      expect(m.toQuantities(), {'Hammer': '1', 'Pliers': '2', 'Tape Measure': '1'});
      expect(m.category, 'Tools');
    });

    test('mergeIntoQuantities keeps existing spelling and does not double count', () {
      final existing = {'AA Batteries': '~12', 'Charger': '1'};
      final scan = BinAnalysis.parse('{"items":[{"name":"aa battery","count":8,"approximate":false,"confidence":1},{"name":"USB Cable","count":3,"approximate":false,"confidence":1},{"name":"Charger","count":1,"approximate":false,"confidence":1}]}');
      final merged = BinAnalysis.mergeIntoQuantities(existing, scan);
      expect(merged, {'AA Batteries': '~12', 'Charger': '1', 'USB Cable': '3'});
    });

    test('exact beats estimate when the numbers tie', () {
      final scan = BinAnalysis.parse('{"items":[{"name":"Nails","count":50,"approximate":false,"confidence":1}]}');
      expect(BinAnalysis.mergeIntoQuantities({'Nails': '~50'}, scan), {'Nails': '50'});
    });
  });

  group('normalizeItemName', () {
    test('folds simple plurals and punctuation', () {
      expect(BinAnalysis.normalizeItemName('Batteries'), BinAnalysis.normalizeItemName('battery'));
      expect(BinAnalysis.normalizeItemName('Boxes'), BinAnalysis.normalizeItemName('box'));
      expect(BinAnalysis.normalizeItemName('T-Shirts'), BinAnalysis.normalizeItemName('t shirt'));
      expect(BinAnalysis.normalizeItemName('Glass'), 'glass');
    });
  });

  group('schema', () {
    test('every object forbids extra properties and requires all fields', () {
      void check(Map<String, dynamic> node) {
        if (node['type'] == 'object') {
          expect(node['additionalProperties'], false);
          expect((node['required'] as List).toSet(), (node['properties'] as Map).keys.toSet());
          for (final v in (node['properties'] as Map).values) {
            check(v as Map<String, dynamic>);
          }
        }
        if (node['type'] == 'array') check(node['items'] as Map<String, dynamic>);
      }

      check(BinAnalysis.jsonSchema);
      final cats = (BinAnalysis.jsonSchema['properties'] as Map)['category']['enum'] as List;
      expect(cats, kCategoryNames);
    });
  });

  group('inferCategory', () {
    test('keyword votes', () {
      expect(inferCategory(['Hammer', 'Phillips Screwdriver', 'Tape Measure']), 'Tools');
      expect(inferCategory(['String Lights', 'Ornaments', 'Wreath']), 'Holiday & Decor');
      expect(inferCategory(['Toothbrush']), 'Health & Personal');
      expect(inferCategory([]), 'General');
      expect(inferCategory([], contents: 'jeans, t-shirt, socks'), 'Clothing');
    });
    test('legacy and case-insensitive names', () {
      expect(canonicalCategory('tops'), 'Clothing');
      expect(canonicalCategory('ELECTRONICS'), 'Electrical');
      expect(canonicalCategory('nonsense'), 'General');
    });
  });
}
