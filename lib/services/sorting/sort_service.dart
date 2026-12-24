import 'package:vector_math/vector_math_64.dart' as v;

import '../../models/instruction_step.dart';
import '../../models/inventory_state.dart';
import '../../models/tote.dart';
import '../ai/ai_service.dart';
import '../debug_logger.dart';
import '../smart_sort_planner.dart' show SmartSortPlanner, PlannerTote, toteItemNames, heavierOf;
import 'bin_sorter.dart';
import 'category_taxonomy.dart';
import '../../l10n/l10n.dart';

/// Result shown in the organizer: the steps plus a one-line summary.
class SortSuggestion {
  final List<InstructionStep> steps;
  final SortPlan plan;
  final String summary;
  final bool usedAi;
  const SortSuggestion(this.steps, this.plan, this.summary, this.usedAi);
}

/// Connects the app state to the pure sorter.
class SortService {
  SortService({AiService? ai}) : _ai = ai ?? AiService.instance;
  final AiService _ai;

  static bool binIsEmpty(Tote t) =>
      t.itemQuantities.isEmpty && t.contents.trim().isEmpty && (t.photoPath == null || t.photoPath!.isEmpty);

  /// Categories for every rack bin. Saved categories win; missing ones come
  /// from Claude (when connected) or the offline taxonomy, and are saved back
  /// so the next sort is stable and works offline. [refresh] re-asks for all.
  Future<(Map<String, String>, bool)> resolveCategories(InventoryState state, {bool refresh = false}) async {
    final rack = state.allTotes.where((t) => t.row >= 0 && t.col >= 0).toList();
    final known = <String, String>{};
    final missing = <Tote>[];
    for (final t in rack) {
      final c = categoryByName(t.category);
      if (!refresh && c != null) {
        known[t.id] = c.name;
      } else if (!binIsEmpty(t)) {
        missing.add(t);
      } else {
        known[t.id] = kGeneralCategory;
      }
    }
    var usedAi = false;
    if (missing.isNotEmpty) {
      final summaries = [
        for (final t in missing) BinSummary(id: t.id, label: state.getDisplayName(t), items: t.itemQuantities, contents: t.contents),
      ];
      usedAi = _ai.isReady;
      final got = await _ai.categorizeBins(summaries, allowAi: usedAi);
      for (final t in missing) {
        final cat = got[t.id] ?? kGeneralCategory;
        known[t.id] = cat;
        if (t.category != cat) {
          try {
            await state.saveToteChanges(t.copyWith(category: cat));
          } catch (e) {
            DebugLogger().log('SORT: could not save category for ${t.id}: $e');
          }
        }
      }
    }
    return (known, usedAi);
  }

  /// Category weight 0..3 -> planner weight class.
  static WeightClass weightOf(String? category) {
    final w = categoryWeight(category);
    if (w >= 3) return WeightClass.heavy;
    if (w == 2) return WeightClass.medium;
    return WeightClass.light;
  }

  /// [includeMerges]: also suggest pouring same-category bins whose items fit
  /// in one bin together (the emptied bin is removed). Only the animated
  /// preview offers merges; SORT ALL NOW stays move/swap only.
  Future<SortSuggestion> suggest(InventoryState state,
      {bool refreshCategories = false, SortOptions options = const SortOptions(), bool includeMerges = false, int maxMerges = 2}) async {
    final (cats, usedAi) = await resolveCategories(state, refresh: refreshCategories);
    final rack = state.allTotes.where((t) => t.row >= 0 && t.col >= 0).toList();
    final rows = state.gridRows, cols = state.gridCols;

    // 1. Merges: like with like, when it all fits in one bin.
    final merges = <(Tote, Tote)>[]; // (donor, survivor)
    final planner = SmartSortPlanner(rows: rows, cols: cols, labelFor: state.formatSlotLabel);
    PlannerTote view(Tote t) => PlannerTote(
          id: t.id,
          label: state.getDisplayName(t),
          row: t.row,
          col: t.col,
          items: toteItemNames(t),
          weight: weightOf(cats[t.id]),
          category: canonicalCategory(cats[t.id]),
        );
    if (includeMerges) {
      final cands = [
        for (final t in rack)
          if (!binIsEmpty(t) && canonicalCategory(cats[t.id]) != kGeneralCategory) t
      ]..sort((a, b) => state.getDisplayName(a).compareTo(state.getDisplayName(b)));
      final used = <String>{};
      for (var i = 0; i < cands.length && merges.length < maxMerges; i++) {
        for (var j = i + 1; j < cands.length && merges.length < maxMerges; j++) {
          final a = cands[i], b = cands[j];
          if (used.contains(a.id) || used.contains(b.id)) continue;
          if (canonicalCategory(cats[a.id]) != canonicalCategory(cats[b.id])) continue;
          if (!planner.fitsInOne(view(a), view(b))) continue;
          final na = toteItemNames(a).length, nb = toteItemNames(b).length;
          // Survivor keeps the most items; on a tie, the lower bin (less lifting).
          final survivor = na != nb ? (na > nb ? a : b) : (a.row >= b.row ? a : b);
          final donor = identical(survivor, a) ? b : a;
          merges.add((donor, survivor));
          used..add(a.id)..add(b.id);
        }
      }
    }

    // 2. Simulate the merges; dock each survivor where the sorter wants it
    //    when that slot is free afterwards, else leave it in place.
    final pos = {for (final t in rack) t.id: (t.row, t.col)};
    final emptyById = {for (final t in rack) t.id: binIsEmpty(t)};
    for (final (donor, _) in merges) {
      pos.remove(donor.id);
    }
    List<RackBin> binsAt() => [
          for (final e in pos.entries)
            RackBin(id: e.key, row: e.value.$1, col: e.value.$2, category: cats[e.key] ?? kGeneralCategory, isEmpty: emptyById[e.key] ?? false),
        ];
    final docks = <String, (int, int)>{};
    if (merges.isNotEmpty) {
      final first = planSort(binsAt(), rows, cols, options: options);
      for (final (_, survivor) in merges) {
        final want = first.target[survivor.id];
        final taken = want != null && pos.entries.any((e) => e.key != survivor.id && e.value == want);
        final dock = (want == null || taken) ? (survivor.row, survivor.col) : want;
        docks[survivor.id] = dock;
        pos[survivor.id] = dock;
      }
    }

    // 3. Sort the post-merge rack.
    final plan = planSort(binsAt(), rows, cols, options: options);
    final steps = <InstructionStep>[];
    for (var i = 0; i < merges.length; i++) {
      final (donor, survivor) = merges[i];
      steps.add(_mergeInstruction(donor, survivor, docks[survivor.id]!, i, state, cats));
    }
    for (var i = 0; i < plan.steps.length; i++) {
      steps.add(_toInstruction(plan.steps[i], i, state));
    }
    final l = l10nNow;
    String zoneName(String c) => c == 'Empty' ? l.sortEmptyZone : localizedCategory(l, c);
    final zones = plan.zones.where((z) => z.slots.isNotEmpty).map((z) => '${zoneName(z.category)} ${z.slots.length}').join(' · ');
    final before = (plan.cohesionBefore * 100).round(), after = (plan.cohesionAfter * 100).round();
    final summary = plan.isSorted && merges.isEmpty
        ? l.sortAlreadyGrouped(zones)
        : l.sortSummary(merges.isEmpty ? '' : l.sortMergeCount(merges.length), plan.steps.length, before, after, zones);
    DebugLogger().log('SORT: ${merges.length} merges + ${plan.steps.length} steps, cohesion $before% -> $after%, ai=$usedAi');
    return SortSuggestion(steps, plan, summary, usedAi);
  }

  InstructionStep _mergeInstruction(Tote donor, Tote survivor, (int, int) dock, int i, InventoryState state, Map<String, String> cats) {
    const inch = 25.4;
    v.Vector3 slotPoint(int r, int c) => v.Vector3(c * (20 * inch + 1.5 * inch) + (1.5 * inch), r * 18.0 * inch + 100 + (3.5 * inch), 0);
    final cat = canonicalCategory(cats[survivor.id]);
    final from = state.getDisplayName(donor), into = state.getDisplayName(survivor);
    return InstructionStep(
      id: 'merge_${i}_${donor.id}',
      actionType: ActionType.merge,
      sourceId: donor.id,
      targetId: survivor.id,
      sourceLabel: from,
      targetLabel: into,
      sourceRow: donor.row,
      sourceCol: donor.col,
      targetRow: survivor.row,
      targetCol: survivor.col,
      dockRow: dock.$1,
      dockCol: dock.$2,
      weightClass: heavierOf(weightOf(cats[donor.id]), weightOf(cats[survivor.id])),
      category: cat,
      description: l10nNow.sortMergeStep(from, into, localizedCategory(l10nNow, cat)),
      visualMetadata: VisualMetadata(
        launchPoint: slotPoint(donor.row, donor.col),
        landingPoint: slotPoint(survivor.row, survivor.col),
        landingAngle: 45.0,
        lidOffsetX: 0,
        lidOffsetZ: 0,
        lidFaceUp: true,
        randomSeed: (donor.id.hashCode ^ survivor.id.hashCode) & 0x7fffffff,
      ),
    );
  }

  InstructionStep _toInstruction(SortStep s, int i, InventoryState state) {
    const inch = 25.4;
    v.Vector3 slotPoint(int r, int c) => v.Vector3(c * (20 * inch + 1.5 * inch) + (1.5 * inch), r * 18.0 * inch + 100 + (3.5 * inch), 0);
    final from = state.formatSlotLabel(s.fromRow, s.fromCol);
    final to = state.formatSlotLabel(s.toRow, s.toCol);
    return InstructionStep(
      id: 'sort_${i}_${s.binId}',
      actionType: s.kind == SortStepKind.swap ? ActionType.swap : ActionType.move,
      sourceId: s.binId,
      targetId: s.otherBinId,
      sourceLabel: from,
      targetLabel: to,
      targetRow: s.toRow,
      targetCol: s.toCol,
      description: s.reason,
      visualMetadata: VisualMetadata(
        launchPoint: slotPoint(s.fromRow, s.fromCol),
        landingPoint: slotPoint(s.toRow, s.toCol),
        landingAngle: 45.0,
        lidOffsetX: 0,
        lidOffsetZ: 0,
        lidFaceUp: true,
        randomSeed: i,
      ),
    );
  }
}
