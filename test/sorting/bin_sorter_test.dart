import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/services/sorting/bin_sorter.dart';
import 'package:free_inventory_management_system/services/sorting/category_taxonomy.dart';

/// Applies steps to a copy of the rack, failing the test on any invalid step.
Map<String, (int, int)> applySteps(List<RackBin> bins, List<SortStep> steps, int rows, int cols) {
  final pos = {for (final b in bins) b.id: (b.row, b.col)};
  final occ = {for (final b in bins) (b.row, b.col): b.id};
  for (final s in steps) {
    expect(pos[s.binId], (s.fromRow, s.fromCol), reason: 'step $s starts where the bin is');
    expect(s.toRow >= 0 && s.toRow < rows && s.toCol >= 0 && s.toCol < cols, isTrue, reason: 'step $s stays on the rack');
    if (s.kind == SortStepKind.move) {
      expect(occ[(s.toRow, s.toCol)], isNull, reason: 'move $s goes into an empty slot');
      occ.remove((s.fromRow, s.fromCol));
      pos[s.binId] = (s.toRow, s.toCol);
      occ[(s.toRow, s.toCol)] = s.binId;
    } else {
      final other = s.otherBinId!;
      expect(occ[(s.toRow, s.toCol)], other, reason: 'swap $s partner is in the target slot');
      pos[s.binId] = (s.toRow, s.toCol);
      pos[other] = (s.fromRow, s.fromCol);
      occ[(s.toRow, s.toCol)] = s.binId;
      occ[(s.fromRow, s.fromCol)] = other;
    }
  }
  return pos;
}

List<RackBin> randomRack(Random rng, int rows, int cols, {double fill = 0.85, int categories = 4}) {
  final cats = kCategoryNames.take(categories).toList();
  final bins = <RackBin>[];
  var n = 0;
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      if (rng.nextDouble() > fill) continue;
      final empty = rng.nextDouble() < 0.1;
      bins.add(RackBin(id: 'b${n++}', row: r, col: c, category: cats[rng.nextInt(cats.length)], isEmpty: empty));
    }
  }
  return bins;
}

void main() {
  group('slotSequence', () {
    test('serpentine from the bottom shelf', () {
      expect(slotSequence(2, 3), [(1, 0), (1, 1), (1, 2), (0, 2), (0, 1), (0, 0)]);
    });
    test('top-down when asked', () {
      expect(slotSequence(2, 2, bottomUp: false), [(0, 0), (0, 1), (1, 1), (1, 0)]);
    });
  });

  group('planSort', () {
    test('already grouped rack needs no steps', () {
      // Bottom shelf tools, top shelf clothing: heavy low, contiguous.
      final bins = [
        const RackBin(id: 't1', row: 1, col: 0, category: 'Tools'),
        const RackBin(id: 't2', row: 1, col: 1, category: 'Tools'),
        const RackBin(id: 'c1', row: 0, col: 1, category: 'Clothing'),
        const RackBin(id: 'c2', row: 0, col: 0, category: 'Clothing'),
      ];
      final plan = planSort(bins, 2, 2);
      expect(plan.steps, isEmpty);
      expect(plan.isSorted, isTrue);
    });

    test('one mutual swap fixes a checkerboard pair', () {
      final bins = [
        const RackBin(id: 't1', row: 1, col: 0, category: 'Tools'),
        const RackBin(id: 'c1', row: 1, col: 1, category: 'Clothing'),
        const RackBin(id: 't2', row: 0, col: 1, category: 'Tools'),
        const RackBin(id: 'c2', row: 0, col: 0, category: 'Clothing'),
      ];
      final plan = planSort(bins, 2, 2);
      expect(plan.steps.length, 1);
      expect(plan.steps.single.kind, SortStepKind.swap);
      final end = applySteps(bins, plan.steps, 2, 2);
      expect(end, plan.target);
      expect(plan.cohesionAfter, greaterThanOrEqualTo(plan.cohesionBefore));
    });

    test('heavy categories go to the bottom shelf', () {
      final bins = [
        const RackBin(id: 'h1', row: 0, col: 0, category: 'Hardware'),
        const RackBin(id: 'h2', row: 0, col: 1, category: 'Hardware'),
        const RackBin(id: 'l1', row: 1, col: 0, category: 'Linens'),
        const RackBin(id: 'l2', row: 1, col: 1, category: 'Linens'),
      ];
      final plan = planSort(bins, 2, 2);
      expect(plan.target['h1']!.$1, 1);
      expect(plan.target['h2']!.$1, 1);
      expect(plan.target['l1']!.$1, 0);
      final relaxed = planSort(bins, 2, 2, options: const SortOptions(heavyLow: false));
      expect(relaxed.steps, isEmpty, reason: 'without the weight rule the grouping is already fine');
    });

    test('empty bins are gathered at the end of the layout', () {
      final bins = [
        const RackBin(id: 'e1', row: 1, col: 0, category: 'General', isEmpty: true),
        const RackBin(id: 't1', row: 1, col: 1, category: 'Tools'),
        const RackBin(id: 't2', row: 0, col: 0, category: 'Tools'),
      ];
      final plan = planSort(bins, 2, 2);
      final emptyZone = plan.zones.last;
      expect(emptyZone.category, 'Empty');
      expect(emptyZone.slots, contains(plan.target['e1']));
    });

    test('uses moves into free slots instead of swaps when possible', () {
      final bins = [
        const RackBin(id: 't1', row: 1, col: 0, category: 'Tools'),
        const RackBin(id: 't2', row: 0, col: 0, category: 'Tools'),
      ];
      final plan = planSort(bins, 2, 2);
      expect(plan.steps.length, 1);
      expect(plan.steps.single.kind, SortStepKind.move);
      expect(plan.target['t2'], (1, 1));
    });

    test('ignores bins outside the grid and duplicate slot claims', () {
      final bins = [
        const RackBin(id: 'a', row: 0, col: 0, category: 'Tools'),
        const RackBin(id: 'dup', row: 0, col: 0, category: 'Tools'),
        const RackBin(id: 'floor', row: -1, col: -1, category: 'Tools'),
        const RackBin(id: 'off', row: 9, col: 9, category: 'Tools'),
      ];
      final plan = planSort(bins, 2, 2);
      expect(plan.target.keys, ['a']);
    });

    test('legacy category names sort with their modern zone', () {
      final bins = [
        const RackBin(id: 's', row: 0, col: 0, category: 'Shoes'),
        const RackBin(id: 'x', row: 0, col: 1, category: 'Tools'),
        const RackBin(id: 't', row: 0, col: 2, category: 'Tops'),
      ];
      final plan = planSort(bins, 1, 3);
      final s = plan.target['s']!, t = plan.target['t']!;
      expect((s.$2 - t.$2).abs(), 1, reason: 'Shoes and Tops are both Clothing and end up adjacent');
    });

    test('randomized racks: valid steps, reach target, contiguous zones, bounded', () {
      final rng = Random(42);
      for (var trial = 0; trial < 300; trial++) {
        final rows = 1 + rng.nextInt(6), cols = 1 + rng.nextInt(8);
        final bins = randomRack(rng, rows, cols, fill: 0.5 + rng.nextDouble() * 0.5, categories: 1 + rng.nextInt(6));
        final plan = planSort(bins, rows, cols);

        expect(plan.steps.length, lessThanOrEqualTo(bins.length), reason: 'trial $trial');
        final end = applySteps(bins, plan.steps, rows, cols);
        expect(end, plan.target, reason: 'trial $trial reaches the planned layout');
        expect(end.keys.toSet(), bins.map((b) => b.id).toSet(), reason: 'no bin removed');

        // Each zone occupies a contiguous run of the serpentine sequence.
        final seq = slotSequence(rows, cols);
        var cursor = 0;
        for (final z in plan.zones) {
          expect(z.slots, seq.sublist(cursor, cursor + z.slots.length));
          cursor += z.slots.length;
        }

        // Re-planning the result is a no-op.
        final sorted = [
          for (final b in bins) RackBin(id: b.id, row: end[b.id]!.$1, col: end[b.id]!.$2, category: b.category, isEmpty: b.isEmpty),
        ];
        expect(planSort(sorted, rows, cols).steps, isEmpty, reason: 'trial $trial idempotent');
      }
    });
  });

  group('cohesion', () {
    test('1.0 when all neighbours match, 0 for a checkerboard', () {
      expect(
          cohesion(const [
            RackBin(id: 'a', row: 0, col: 0, category: 'Tools'),
            RackBin(id: 'b', row: 0, col: 1, category: 'Tools'),
          ]),
          1.0);
      expect(
          cohesion(const [
            RackBin(id: 'a', row: 0, col: 0, category: 'Tools'),
            RackBin(id: 'b', row: 0, col: 1, category: 'Linens'),
            RackBin(id: 'c', row: 1, col: 0, category: 'Linens'),
            RackBin(id: 'd', row: 1, col: 1, category: 'Tools'),
          ]),
          0.0);
    });
  });
}
