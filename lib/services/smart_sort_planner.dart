// Smart sort planner: pure Dart (no widgets, no I/O) so it is unit-testable
// and portable to the later C++ core.
//
// Rules it enforces, whatever the AI suggested:
//   * heavy totes low, light totes high (internal row 0 = TOP shelf);
//   * like items with like (same category => neighbours, or merge when they fit);
//   * never silently delete a tote that still has contents;
//   * every step resolves to real slots and real totes, in order.
import 'dart:math';

import '../models/instruction_step.dart';
import '../models/tote.dart';

/// Minimal, immutable view of a tote for planning.
class PlannerTote {
  final String id;
  final String label;
  final int row; // -1 = floor
  final int col;
  final List<String> items;
  final WeightClass weight;
  final String category;

  const PlannerTote({
    required this.id,
    required this.label,
    required this.row,
    required this.col,
    required this.items,
    required this.weight,
    required this.category,
  });

  bool get onRack => row >= 0 && col >= 0;
  bool get isEmpty => items.isEmpty;

  PlannerTote at(int r, int c) => PlannerTote(
      id: id, label: label, row: r, col: c, items: items, weight: weight, category: category);

  /// Build from the app model. [weight]/[category] come from the AI when it
  /// supplied them; otherwise they are inferred from the item names.
  factory PlannerTote.fromTote(Tote t, String label, {WeightClass? weight, String? category}) {
    final items = toteItemNames(t);
    return PlannerTote(
      id: t.id,
      label: label,
      row: t.row,
      col: t.col,
      items: items,
      weight: weight ?? inferWeight(items),
      category: (category == null || category.trim().isEmpty) ? inferCategory(items) : category.trim().toLowerCase(),
    );
  }
}

/// Item names of a tote: quantities map first, then bullets, then free text.
List<String> toteItemNames(Tote t) {
  final out = <String>[];
  out.addAll(t.itemQuantities.keys.where((k) => k.trim().isNotEmpty));
  if (out.isEmpty) out.addAll(t.bullets.where((b) => b.trim().isNotEmpty));
  if (out.isEmpty) {
    final c = t.contents.trim();
    final lc = c.toLowerCase();
    if (c.isNotEmpty && lc != 'empty' && lc != 'empty slot') {
      out.addAll(c.split(RegExp(r'[\n,;]')).map((s) => s.trim()).where((s) => s.isNotEmpty));
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Keyword inference (offline fallback; the AI's labels win when present)
// ---------------------------------------------------------------------------

const Map<String, List<String>> _categoryWords = {
  'tools': ['hammer', 'screwdriver', 'drill', 'wrench', 'pliers', 'saw', 'socket', 'tape measure', 'level', 'chisel', 'clamp', 'tool'],
  'hardware': ['nail', 'screw', 'bolt', 'nut', 'washer', 'anchor', 'bracket', 'hinge', 'fastener'],
  'electronics': ['cable', 'charger', 'usb', 'hdmi', 'adapter', 'cord', 'phone', 'laptop', 'controller', 'router', 'remote', 'headphone', 'electronic'],
  'kitchen': ['spice', 'salt', 'pepper', 'flour', 'sugar', 'pan', 'pot', 'plate', 'bowl', 'cup', 'mug', 'utensil', 'canned', 'cans', 'food', 'snack'],
  'clothing': ['shirt', 'pants', 'jacket', 'sock', 'shoe', 'hat', 'glove', 'coat', 'sweater', 'dress', 'clothes', 'clothing', 'scarf'],
  'holiday': ['christmas', 'ornament', 'halloween', 'easter', 'wreath', 'garland', 'decoration', 'holiday', 'string lights'],
  'paper': ['paper', 'document', 'file', 'binder', 'book', 'notebook', 'folder', 'mail', 'receipt'],
  'cleaning': ['bleach', 'soap', 'detergent', 'sponge', 'cleaner', 'mop', 'towel', 'wipes'],
  'paint': ['paint', 'primer', 'brush', 'roller', 'caulk', 'stain', 'varnish', 'tape'],
  'outdoor': ['tent', 'camping', 'tarp', 'rope', 'cooler', 'lantern', 'fishing', 'hose', 'garden', 'soil', 'seed', 'fertilizer'],
  'sports': ['ball', 'helmet', 'bat', 'racket', 'skate', 'dumbbell', 'weights', 'yoga'],
  'toys': ['toy', 'lego', 'doll', 'puzzle', 'game', 'plush', 'stuffed'],
  'automotive': ['oil', 'coolant', 'antifreeze', 'wiper', 'tire', 'jumper', 'car'],
};

const List<String> _heavyWords = [
  'paint', 'gallon', 'book', 'drill', 'hammer', 'cast iron', 'dumbbell', 'weights', 'battery', 'tile',
  'cement', 'concrete', 'sand', 'soil', 'fertilizer', 'oil', 'water', 'canned', 'cans', 'bolt', 'nail',
  'wrench', 'saw', 'motor', 'plates', 'glass', 'bottle', 'jar', 'detergent', 'bleach', 'flour', 'sugar',
  'tool', 'socket', 'chain', 'ammo', 'metal', 'steel', 'iron', 'brick', 'stone', 'coolant', 'antifreeze',
];

const List<String> _lightWords = [
  'shirt', 'pants', 'sock', 'hat', 'glove', 'scarf', 'clothes', 'clothing', 'sweater', 'fabric', 'pillow',
  'blanket', 'towel', 'ornament', 'decoration', 'garland', 'wreath', 'plush', 'stuffed', 'foam', 'paper towel',
  'tissue', 'yarn', 'ribbon', 'bag', 'cable', 'cord', 'balloon', 'costume', 'linen', 'sheet',
];

bool _hasWord(String text, String w) => text.contains(w);

String inferCategory(List<String> items) {
  if (items.isEmpty) return 'empty';
  final text = items.join(' ').toLowerCase();
  String best = 'misc';
  int bestHits = 0;
  // Iterate in declaration order so ties resolve deterministically.
  for (final e in _categoryWords.entries) {
    final hits = e.value.where((w) => _hasWord(text, w)).length;
    if (hits > bestHits) {
      best = e.key;
      bestHits = hits;
    }
  }
  return best;
}

WeightClass inferWeight(List<String> items) {
  if (items.isEmpty) return WeightClass.light;
  final text = items.join(' ').toLowerCase();
  final heavy = _heavyWords.where((w) => _hasWord(text, w)).length;
  final light = _lightWords.where((w) => _hasWord(text, w)).length;
  if (heavy > 0 && heavy >= light) return WeightClass.heavy;
  if (light > heavy) return WeightClass.light;
  return WeightClass.medium;
}

WeightClass heavierOf(WeightClass a, WeightClass b) => a.index >= b.index ? a : b;

// ---------------------------------------------------------------------------
// Planner
// ---------------------------------------------------------------------------

typedef SlotLabeler = String Function(int row, int col);

class SmartSortPlanner {
  final int rows;
  final int cols;
  final SlotLabeler labelFor;

  /// Distinct items a merged tote may hold (one 20" x 18" tote).
  final int mergeCapacity;

  SmartSortPlanner({
    required this.rows,
    required this.cols,
    required this.labelFor,
    this.mergeCapacity = 14,
  });

  bool validSlot(int? r, int? c) => r != null && c != null && r >= 0 && c >= 0 && r < rows && c < cols;

  /// Desired vertical position 0 (top) .. 1 (bottom) for a weight class.
  static double _targetRowFrac(WeightClass w) {
    switch (w) {
      case WeightClass.heavy:
        return 1.0;
      case WeightClass.medium:
        return 0.5;
      case WeightClass.light:
        return 0.0;
    }
  }

  /// Cost of placing [t] at (r, c) given the other totes (lower is better).
  /// [ignoreIds] are totes that are about to disappear (e.g. a merge donor).
  double slotCost(PlannerTote t, int r, int c, Iterable<PlannerTote> others, {Set<String> ignoreIds = const {}}) {
    final rowFrac = rows <= 1 ? 0.0 : r / (rows - 1);
    double cost = (rowFrac - _targetRowFrac(t.weight)).abs() * 3.0;

    // Like with like: same-category neighbours (4-neighbourhood) pull hard,
    // same column (a "category stack") pulls a little.
    for (final o in others) {
      if (o.id == t.id || ignoreIds.contains(o.id) || !o.onRack) continue;
      if (o.category != t.category || t.category == 'misc' || t.category == 'empty') continue;
      final d = (o.row - r).abs() + (o.col - c).abs();
      if (d == 1) {
        cost -= 1.0;
      } else if (o.col == c) {
        cost -= 0.35;
      }
    }

    // Short travel, and a small bias to stay put.
    if (t.onRack) {
      cost += ((t.row - r).abs() + (t.col - c).abs()) * 0.15;
      if (t.row == r && t.col == c) cost -= 0.2;
    }
    return cost;
  }

  /// 0..1 "how good is this slot" for UI tinting while dragging.
  double slotGoodness(PlannerTote t, int r, int c, Iterable<PlannerTote> others, {Set<String> ignoreIds = const {}}) {
    double best = double.infinity, worst = -double.infinity;
    for (int rr = 0; rr < rows; rr++) {
      for (int cc = 0; cc < cols; cc++) {
        final v = slotCost(t, rr, cc, others, ignoreIds: ignoreIds);
        best = min(best, v);
        worst = max(worst, v);
      }
    }
    if (worst - best < 1e-9) return 1.0;
    return 1.0 - (slotCost(t, r, c, others, ignoreIds: ignoreIds) - best) / (worst - best);
  }

  /// Best slot for [t] among free slots, its own slot, and [vacated] slots.
  (int, int)? bestDock(PlannerTote t, List<PlannerTote> all, {Set<String> ignoreIds = const {}, Set<(int, int)> vacated = const {}}) {
    final occupied = <(int, int)>{};
    for (final o in all) {
      if (o.onRack && o.id != t.id && !ignoreIds.contains(o.id)) occupied.add((o.row, o.col));
    }
    (int, int)? best;
    double bestCost = double.infinity;
    for (int r = rows - 1; r >= 0; r--) {
      for (int c = 0; c < cols; c++) {
        final free = !occupied.contains((r, c)) || vacated.contains((r, c));
        if (!free) continue;
        final cost = slotCost(t, r, c, all, ignoreIds: ignoreIds);
        if (cost < bestCost - 1e-9) {
          bestCost = cost;
          best = (r, c);
        }
      }
    }
    return best;
  }

  PlannerTote mergedView(PlannerTote survivor, PlannerTote donor) {
    final items = <String>[...survivor.items];
    for (final i in donor.items) {
      if (!items.any((x) => x.toLowerCase() == i.toLowerCase())) items.add(i);
    }
    return PlannerTote(
      id: survivor.id,
      label: survivor.label,
      row: survivor.row,
      col: survivor.col,
      items: items,
      weight: heavierOf(survivor.weight, donor.weight),
      category: survivor.category == 'empty' || survivor.category == 'misc' ? donor.category : survivor.category,
    );
  }

  bool fitsInOne(PlannerTote a, PlannerTote b) => mergedView(a, b).items.length <= mergeCapacity;

  /// Validate/repair AI steps against the real rack, simulating them in order.
  /// Steps must carry sourceId and target slot or targetId already resolved.
  List<InstructionStep> validate(List<InstructionStep> steps, List<PlannerTote> totes) {
    final byId = {for (final t in totes) t.id: t};
    final out = <InstructionStep>[];

    PlannerTote? occupantAt(int r, int c) {
      for (final t in byId.values) {
        if (t.row == r && t.col == c) return t;
      }
      return null;
    }

    for (final raw in steps) {
      final src = byId[raw.sourceId];
      if (src == null) continue;
      var step = raw.copyWith(
        sourceRow: src.row,
        sourceCol: src.col,
        sourceLabel: src.label,
        weightClass: src.weight,
        category: src.category,
      );

      PlannerTote? tgt = raw.targetId != null ? byId[raw.targetId] : null;
      int? tr = tgt?.row ?? raw.targetRow;
      int? tc = tgt?.col ?? raw.targetCol;
      if (tgt == null && validSlot(tr, tc)) tgt = occupantAt(tr!, tc!);

      switch (raw.actionType) {
        case ActionType.remove:
          if (src.isEmpty) {
            out.add(step);
            byId.remove(src.id);
            break;
          }
          // Never delete contents: fold into a like tote if one fits.
          final like = byId.values
              .where((o) => o.id != src.id && o.onRack && o.category == src.category && fitsInOne(o, src))
              .toList()
            ..sort((a, b) => b.items.length.compareTo(a.items.length));
          if (src.onRack && like.isNotEmpty) {
            final merged = _mergeStep(step, src, like.first, byId, raw.dockRow, raw.dockCol);
            if (merged != null) out.add(merged);
          }
          break;

        case ActionType.merge:
          if (tgt == null || tgt.id == src.id || !src.onRack || !tgt.onRack) break;
          final merged = _mergeStep(step, src, tgt, byId, raw.dockRow, raw.dockCol);
          if (merged != null) out.add(merged);
          break;

        case ActionType.swap:
        case ActionType.move:
          if (!validSlot(tr, tc) || !src.onRack) break;
          if (tr == src.row && tc == src.col) break;
          final occ = occupantAt(tr!, tc!);
          final type = occ == null ? ActionType.move : ActionType.swap;
          out.add(step.copyWith(
            actionType: type,
            targetId: occ?.id,
            targetRow: tr,
            targetCol: tc,
            targetLabel: labelFor(tr, tc),
          ));
          if (occ != null) byId[occ.id] = occ.at(src.row, src.col);
          byId[src.id] = src.at(tr, tc);
          break;
      }
    }
    return out;
  }

  InstructionStep? _mergeStep(InstructionStep step, PlannerTote donor, PlannerTote survivor,
      Map<String, PlannerTote> byId, int? dockRow, int? dockCol) {
    final merged = mergedView(survivor, donor);
    final vacated = {(donor.row, donor.col)};
    final others = byId.values.toList();
    (int, int)? dock;
    if (validSlot(dockRow, dockCol)) {
      final occ = others.where((o) => o.row == dockRow && o.col == dockCol && o.id != donor.id && o.id != survivor.id);
      if (occ.isEmpty) dock = (dockRow!, dockCol!);
    }
    dock ??= bestDock(merged, others, ignoreIds: {donor.id}, vacated: vacated);
    dock ??= (survivor.row, survivor.col);

    byId.remove(donor.id);
    byId[survivor.id] = merged.at(dock.$1, dock.$2);

    return step.copyWith(
      actionType: ActionType.merge,
      targetId: survivor.id,
      targetRow: survivor.row,
      targetCol: survivor.col,
      targetLabel: survivor.label,
      dockRow: dock.$1,
      dockCol: dock.$2,
      weightClass: merged.weight,
      category: merged.category,
    );
  }

  /// Deterministic plan without the AI: merge like totes that fit together,
  /// then bring heavy totes down. Never removes anything.
  List<InstructionStep> offlinePlan(List<PlannerTote> totes, {int maxMerges = 2, int maxMoves = 3}) {
    final byId = {for (final t in totes) t.id: t};
    final steps = <InstructionStep>[];
    int n = 0;
    String sid() => 'offline_step_${n++}';

    // 1. Like with like: merge the smaller same-category tote into the larger.
    final rack = byId.values.where((t) => t.onRack && !t.isEmpty && t.category != 'misc').toList()
      ..sort((a, b) => a.label.compareTo(b.label));
    final used = <String>{};
    int merges = 0;
    for (int i = 0; i < rack.length && merges < maxMerges; i++) {
      for (int j = i + 1; j < rack.length && merges < maxMerges; j++) {
        final a = rack[i], b = rack[j];
        if (used.contains(a.id) || used.contains(b.id)) continue;
        if (a.category != b.category || !fitsInOne(a, b)) continue;
        final survivor = a.items.length >= b.items.length ? a : b;
        final donor = identical(survivor, a) ? b : a;
        final base = InstructionStep(
          id: sid(),
          actionType: ActionType.merge,
          sourceId: donor.id,
          sourceLabel: donor.label,
          targetLabel: survivor.label,
          description: 'Combine ${donor.category} from ${donor.label} into ${survivor.label}',
          sourceRow: donor.row,
          sourceCol: donor.col,
        );
        final st = _mergeStep(base, byId[donor.id]!, byId[survivor.id]!, byId, null, null);
        if (st != null) {
          steps.add(st);
          used..add(a.id)..add(b.id);
          merges++;
        }
      }
    }

    // 2. Heavy below: move heavy totes to the lowest good slot, swapping with
    //    a lighter tote when the bottom shelf is full.
    int moves = 0;
    final heavy = byId.values.where((t) => t.onRack && t.weight == WeightClass.heavy && t.row < rows - 1).toList()
      ..sort((a, b) => a.row.compareTo(b.row)); // highest shelf first
    for (final h0 in heavy) {
      if (moves >= maxMoves) break;
      final h = byId[h0.id]!;
      if (h.row >= rows - 1) continue;
      final others = byId.values.toList();
      final free = bestDock(h, others);
      int? tr, tc;
      if (free != null && free.$1 > h.row) {
        tr = free.$1;
        tc = free.$2;
      } else {
        // Swap with the lightest tote on a lower shelf, nearest column first.
        final lighter = byId.values
            .where((o) => o.onRack && o.row > h.row && o.weight.index < h.weight.index)
            .toList()
          ..sort((a, b) {
            final w = a.weight.index.compareTo(b.weight.index);
            if (w != 0) return w;
            final r = b.row.compareTo(a.row);
            if (r != 0) return r;
            return (a.col - h.col).abs().compareTo((b.col - h.col).abs());
          });
        if (lighter.isNotEmpty) {
          tr = lighter.first.row;
          tc = lighter.first.col;
        }
      }
      if (tr == null || tc == null) continue;
      final raw = InstructionStep(
        id: sid(),
        actionType: ActionType.move,
        sourceId: h.id,
        sourceLabel: h.label,
        targetLabel: labelFor(tr, tc),
        description: 'Heavy ${h.category == 'misc' ? 'items' : h.category} go on a lower shelf',
        targetRow: tr,
        targetCol: tc,
      );
      final v = validate([raw], byId.values.toList());
      if (v.isEmpty) continue;
      steps.add(v.first);
      // Apply to the simulation.
      final occ = byId.values.where((o) => o.row == tr && o.col == tc && o.id != h.id).toList();
      if (occ.isNotEmpty) byId[occ.first.id] = occ.first.at(h.row, h.col);
      byId[h.id] = h.at(tr, tc);
      moves++;
    }
    return steps;
  }
}
