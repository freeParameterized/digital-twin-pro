import 'package:flutter_test/flutter_test.dart';

import 'package:free_inventory_management_system/models/instruction_step.dart';
import 'package:free_inventory_management_system/services/smart_sort_planner.dart';

// 4 rows x 3 cols. Internal row 0 = TOP shelf, row 3 = BOTTOM shelf.
String label(int r, int c) => '${String.fromCharCode(65 + c)}${4 - r}';

PlannerTote tote(String id, int r, int c, List<String> items, {WeightClass? w, String? cat}) => PlannerTote(
      id: id,
      label: label(r, c),
      row: r,
      col: c,
      items: items,
      weight: w ?? inferWeight(items),
      category: cat ?? inferCategory(items),
    );

void main() {
  final planner = SmartSortPlanner(rows: 4, cols: 3, labelFor: label);

  group('inference', () {
    test('categories and weights from item names', () {
      expect(inferCategory(['Hammer', 'Screwdriver set']), 'tools');
      expect(inferCategory(['USB-C cable', 'Phone charger']), 'electronics');
      expect(inferCategory([]), 'empty');
      expect(inferWeight(['Paint gallon', 'Primer']), WeightClass.heavy);
      expect(inferWeight(['Winter hats', 'Scarves', 'Gloves']), WeightClass.light);
      expect(inferWeight([]), WeightClass.light);
    });
  });

  group('bestDock', () {
    test('heavy goes to the bottom shelf, light to the top', () {
      final heavy = tote('h', 0, 0, ['Paint gallons'], w: WeightClass.heavy);
      final light = tote('l', 3, 2, ['Ornaments'], w: WeightClass.light);
      final all = [heavy, light];
      expect(planner.bestDock(heavy, all)!.$1, 3);
      expect(planner.bestDock(light, all)!.$1, 0);
    });

    test('like items pull a tote next to its category', () {
      final a = tote('a', 3, 0, ['Hammer'], w: WeightClass.medium);
      final b = tote('b', 1, 2, ['Wrench'], w: WeightClass.medium);
      final dock = planner.bestDock(b, [a, b])!;
      // Medium prefers the middle rows; tools neighbour is at (3,0), so
      // (2,0) is adjacent and central-ish.
      expect(dock, (2, 0));
    });
  });

  group('validate', () {
    test('remove of a tote with contents never deletes it', () {
      final full = tote('f', 0, 0, ['Drill'], w: WeightClass.heavy);
      final steps = planner.validate([
        InstructionStep(id: 's', actionType: ActionType.remove, sourceId: 'f', sourceLabel: 'A4', targetLabel: '', description: ''),
      ], [full]);
      expect(steps, isEmpty);
    });

    test('remove of a tote with contents folds into a like tote as a merge', () {
      final full = tote('f', 0, 0, ['Drill'], w: WeightClass.heavy);
      final like = tote('g', 3, 1, ['Hammer', 'Saw'], w: WeightClass.heavy);
      final steps = planner.validate([
        InstructionStep(id: 's', actionType: ActionType.remove, sourceId: 'f', sourceLabel: 'A4', targetLabel: '', description: ''),
      ], [full, like]);
      expect(steps, hasLength(1));
      expect(steps.single.actionType, ActionType.merge);
      expect(steps.single.targetId, 'g');
      expect(steps.single.hasDock, isTrue);
    });

    test('remove of an empty tote is allowed', () {
      final empty = tote('e', 1, 1, []);
      final steps = planner.validate([
        InstructionStep(id: 's', actionType: ActionType.remove, sourceId: 'e', sourceLabel: 'B3', targetLabel: '', description: ''),
      ], [empty]);
      expect(steps.single.actionType, ActionType.remove);
    });

    test('merge with an invalid AI dock falls back to the best slot', () {
      final a = tote('a', 0, 0, ['Paint can'], w: WeightClass.heavy);
      final b = tote('b', 1, 2, ['Paint roller', 'Brush'], w: WeightClass.medium);
      final steps = planner.validate([
        InstructionStep(
            id: 's', actionType: ActionType.merge, sourceId: 'a', targetId: 'b', sourceLabel: '', targetLabel: '', description: '',
            dockRow: 99, dockCol: 99),
      ], [a, b]);
      final s = steps.single;
      expect(s.actionType, ActionType.merge);
      expect(s.weightClass, WeightClass.heavy); // merged = heavier of the two
      expect(s.dockRow, 3); // heavy => bottom
    });

    test('move onto an occupied slot becomes a swap; same-slot move is dropped', () {
      final a = tote('a', 0, 0, ['Hat']);
      final b = tote('b', 3, 0, ['Drill']);
      final steps = planner.validate([
        InstructionStep(id: '1', actionType: ActionType.move, sourceId: 'a', sourceLabel: '', targetLabel: '', description: '', targetRow: 3, targetCol: 0),
        InstructionStep(id: '2', actionType: ActionType.move, sourceId: 'a', sourceLabel: '', targetLabel: '', description: '', targetRow: 3, targetCol: 0),
      ], [a, b]);
      expect(steps, hasLength(1)); // second is now a no-op (a already there)
      expect(steps.single.actionType, ActionType.swap);
      expect(steps.single.targetId, 'b');
    });

    test('a merged-away donor cannot be used by later steps', () {
      final a = tote('a', 0, 0, ['Hammer']);
      final b = tote('b', 0, 1, ['Wrench']);
      final steps = planner.validate([
        InstructionStep(id: '1', actionType: ActionType.merge, sourceId: 'a', targetId: 'b', sourceLabel: '', targetLabel: '', description: ''),
        InstructionStep(id: '2', actionType: ActionType.move, sourceId: 'a', sourceLabel: '', targetLabel: '', description: '', targetRow: 2, targetCol: 2),
      ], [a, b]);
      expect(steps.map((s) => s.id), ['1']);
    });
  });

  group('offlinePlan', () {
    test('merges like totes, moves heavy down, never removes', () {
      final totes = [
        tote('t1', 0, 0, ['Hammer', 'Pliers']),
        tote('t2', 1, 2, ['Wrench']),
        tote('p', 0, 2, ['Paint gallon', 'Primer'], w: WeightClass.heavy, cat: 'paint'),
        tote('c', 3, 1, ['Winter hats', 'Scarves'], w: WeightClass.light, cat: 'clothing'),
        tote('e', 2, 0, []),
      ];
      final steps = planner.offlinePlan(totes);
      expect(steps.where((s) => s.actionType == ActionType.remove), isEmpty);
      final merge = steps.firstWhere((s) => s.actionType == ActionType.merge);
      expect({merge.sourceId, merge.targetId}, {'t1', 't2'});
      final paint = steps.firstWhere((s) => s.sourceId == 'p');
      expect(paint.targetRow, 3); // bottom shelf
    });

    test('is deterministic', () {
      final totes = [
        tote('t1', 0, 0, ['Hammer']),
        tote('t2', 1, 2, ['Wrench']),
        tote('p', 0, 1, ['Paint gallon'], w: WeightClass.heavy),
      ];
      final a = planner.offlinePlan(totes).map((s) => s.toJson().toString()..toString()).toList();
      final b = planner.offlinePlan(totes).map((s) => s.toJson().toString()).toList();
      // createdAt differs per call; compare the meaningful fields only.
      String key(String j) => j.replaceAll(RegExp(r'createdAt: [^,]+,'), '');
      expect(a.map(key), b.map(key));
    });
  });
}
