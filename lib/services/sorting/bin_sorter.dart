/// Deterministic bin sorter ("magic sort").
///
/// The AI's job is semantic: say what is in each bin and which category it
/// belongs to. Everything spatial happens here, in plain code that is tested:
/// pick a target layout that groups each category into one contiguous zone,
/// keep as many bins where they already are as possible, and turn the
/// difference into the shortest list of physical swaps and moves.
///
/// Guarantees (see test/sorting/bin_sorter_test.dart):
/// - never deletes or parks a bin; every step is a swap or a move into an empty slot;
/// - every step is valid when applied in order, so stopping after any step is safe;
/// - a sorted rack produces zero steps;
/// - each step puts at least one bin in its final slot, so steps <= bins.
library;

import 'category_taxonomy.dart';
import '../../l10n/l10n.dart';

/// A bin on the rack. [row] 0 is the TOP shelf, [col] 0 is the left.
class RackBin {
  final String id;
  final int row;
  final int col;
  final String category;

  /// True when nothing is recorded in the bin. Empty bins are kept together
  /// at the end of the layout so free space stays in one place.
  final bool isEmpty;
  const RackBin({required this.id, required this.row, required this.col, required this.category, this.isEmpty = false});
}

enum SortStepKind { swap, move }

class SortStep {
  final SortStepKind kind;
  final String binId;
  final int fromRow, fromCol, toRow, toCol;

  /// For swaps: the bin that goes the other way.
  final String? otherBinId;
  final String reason;
  const SortStep({
    required this.kind,
    required this.binId,
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    this.otherBinId,
    required this.reason,
  });

  @override
  String toString() => '${kind.name} $binId ($fromRow,$fromCol)->($toRow,$toCol)${otherBinId != null ? ' <-> $otherBinId' : ''}';
}

class SortZone {
  final String category;
  final List<(int, int)> slots;
  const SortZone(this.category, this.slots);
}

class SortPlan {
  final List<SortStep> steps;

  /// bin id -> (row, col) after all steps.
  final Map<String, (int, int)> target;
  final List<SortZone> zones;
  final double cohesionBefore;
  final double cohesionAfter;
  const SortPlan({required this.steps, required this.target, required this.zones, required this.cohesionBefore, required this.cohesionAfter});

  bool get isSorted => steps.isEmpty;
}

class SortOptions {
  /// Heavier categories (tools, hardware) go on lower shelves.
  final bool heavyLow;

  /// Fill shelves bottom-up (true) or top-down.
  final bool bottomUp;
  const SortOptions({this.heavyLow = true, this.bottomUp = true});
}

/// Slot order used for zones: serpentine across shelves so a zone that spills
/// onto the next shelf continues right above/below where it ended.
List<(int, int)> slotSequence(int rows, int cols, {bool bottomUp = true}) {
  final seq = <(int, int)>[];
  for (var i = 0; i < rows; i++) {
    final r = bottomUp ? rows - 1 - i : i;
    final leftToRight = i.isEven;
    for (var j = 0; j < cols; j++) {
      seq.add((r, leftToRight ? j : cols - 1 - j));
    }
  }
  return seq;
}

const String kEmptyZone = '__empty__';

/// Share of grid-adjacent bin pairs (left/right and up/down) holding the same
/// category. 1.0 = every neighbour matches. Empty bins are ignored.
double cohesion(Iterable<RackBin> bins) {
  final at = <(int, int), String>{};
  for (final b in bins) {
    if (!b.isEmpty) at[(b.row, b.col)] = b.category;
  }
  var pairs = 0, same = 0;
  for (final e in at.entries) {
    final (r, c) = e.key;
    for (final n in [(r, c + 1), (r + 1, c)]) {
      final other = at[n];
      if (other == null) continue;
      pairs++;
      if (other == e.value) same++;
    }
  }
  return pairs == 0 ? 1.0 : same / pairs;
}

SortPlan planSort(List<RackBin> bins, int rows, int cols, {SortOptions options = const SortOptions()}) {
  final inGrid = bins.where((b) => b.row >= 0 && b.row < rows && b.col >= 0 && b.col < cols).toList();
  // Defensive: if two bins claim the same slot, keep the first; the app's
  // sanitizer owns fixing that, the planner must not make it worse.
  final occupied = <(int, int)>{};
  final usable = <RackBin>[];
  for (final b in inGrid) {
    if (occupied.add((b.row, b.col))) usable.add(b);
  }

  final seq = slotSequence(rows, cols, bottomUp: options.bottomUp);
  final seqIndex = {for (var i = 0; i < seq.length; i++) seq[i]: i};

  // Group by category; empty bins form their own zone at the end.
  final groups = <String, List<RackBin>>{};
  for (final b in usable) {
    final key = b.isEmpty ? kEmptyZone : canonicalCategory(b.category);
    groups.putIfAbsent(key, () => []).add(b);
  }

  double meanIndex(List<RackBin> g) => g.map((b) => seqIndex[(b.row, b.col)]!).reduce((a, b) => a + b) / g.length;

  final order = groups.keys.toList()
    ..sort((a, b) {
      if (a == kEmptyZone) return 1;
      if (b == kEmptyZone) return -1;
      if (options.heavyLow) {
        final w = categoryWeight(b).compareTo(categoryWeight(a)); // heavy first = lowest shelves
        if (w != 0) return w;
      }
      // Keep zones roughly where their bins already sit, so fewer moves.
      final m = meanIndex(groups[a]!).compareTo(meanIndex(groups[b]!));
      if (m != 0) return m;
      return a.compareTo(b);
    });

  // Lay zones along the sequence.
  final zones = <SortZone>[];
  final target = <String, (int, int)>{};
  var cursor = 0;
  for (final key in order) {
    final group = groups[key]!;
    final zoneSlots = seq.sublist(cursor, cursor + group.length);
    cursor += group.length;
    zones.add(SortZone(key == kEmptyZone ? 'Empty' : key, zoneSlots));

    // Bins already inside their zone stay put.
    final zoneSet = zoneSlots.toSet();
    final stay = group.where((b) => zoneSet.contains((b.row, b.col))).toList();
    final movers = group.where((b) => !zoneSet.contains((b.row, b.col))).toList()
      ..sort((a, b) => seqIndex[(a.row, a.col)]!.compareTo(seqIndex[(b.row, b.col)]!));
    for (final b in stay) {
      target[b.id] = (b.row, b.col);
    }
    final free = zoneSlots.where((s) => !stay.any((b) => (b.row, b.col) == s)).toList();
    for (var i = 0; i < movers.length; i++) {
      target[movers[i].id] = free[i];
    }
  }

  final steps = _stepsFor(usable, target, groups);
  final after = [
    for (final b in usable) RackBin(id: b.id, row: target[b.id]!.$1, col: target[b.id]!.$2, category: b.category, isEmpty: b.isEmpty),
  ];
  return SortPlan(steps: steps, target: target, zones: zones, cohesionBefore: cohesion(usable), cohesionAfter: cohesion(after));
}

/// Turns current -> target into physical steps. Preference order each round:
/// 1. a swap that puts BOTH bins in their final slots,
/// 2. a move into an empty final slot,
/// 3. a swap that puts one bin in its final slot (breaks a longer cycle).
List<SortStep> _stepsFor(List<RackBin> bins, Map<String, (int, int)> target, Map<String, List<RackBin>> groups) {
  final pos = {for (final b in bins) b.id: (b.row, b.col)};
  final occ = {for (final b in bins) (b.row, b.col): b.id};
  final cat = {for (final b in bins) b.id: b.isEmpty ? 'Empty' : canonicalCategory(b.category)};
  final order = bins.map((b) => b.id).toList(); // deterministic tie-break
  final steps = <SortStep>[];

  final l = l10nNow;
  String reasonFor(String id) {
    final c = cat[id]!;
    if (c == 'Empty') return l.sortGatherEmpty;
    return l.sortGroup(localizedCategory(l, c));
  }

  bool misplaced(String id) => pos[id] != target[id];

  for (var guard = 0; guard < bins.length * 2 + 4; guard++) {
    final todo = order.where(misplaced).toList();
    if (todo.isEmpty) break;

    SortStep? step;
    // 1. mutual swap
    for (final id in todo) {
      final other = occ[target[id]!];
      if (other != null && other != id && target[other] == pos[id]) {
        step = _swap(id, other, pos, '${reasonFor(id)}; ${cat[other] == cat[id] ? l.sortBothInPlace : reasonFor(other).toLowerCase()}');
        break;
      }
    }
    // 2. move into empty slot
    if (step == null) {
      for (final id in todo) {
        if (occ[target[id]!] == null) {
          final (fr, fc) = pos[id]!;
          final (tr, tc) = target[id]!;
          step = SortStep(kind: SortStepKind.move, binId: id, fromRow: fr, fromCol: fc, toRow: tr, toCol: tc, reason: reasonFor(id));
          break;
        }
      }
    }
    // 3. one-sided swap
    if (step == null) {
      final id = todo.first;
      final other = occ[target[id]!]!;
      step = _swap(id, other, pos, reasonFor(id));
    }

    // Apply.
    if (step.kind == SortStepKind.move) {
      occ.remove(pos[step.binId]);
      pos[step.binId] = (step.toRow, step.toCol);
      occ[(step.toRow, step.toCol)] = step.binId;
    } else {
      final a = step.binId, b = step.otherBinId!;
      final pa = pos[a]!, pb = pos[b]!;
      pos[a] = pb;
      pos[b] = pa;
      occ[pb] = a;
      occ[pa] = b;
    }
    steps.add(step);
  }
  return steps;
}

SortStep _swap(String a, String b, Map<String, (int, int)> pos, String reason) {
  final (fr, fc) = pos[a]!;
  final (tr, tc) = pos[b]!;
  return SortStep(kind: SortStepKind.swap, binId: a, otherBinId: b, fromRow: fr, fromCol: fc, toRow: tr, toCol: tc, reason: reason);
}
