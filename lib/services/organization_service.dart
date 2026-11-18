import 'dart:convert';
import '../models/tote.dart';
import '../models/inventory_state.dart';
import '../models/instruction_step.dart';
import 'gemini_service.dart';
import 'smart_sort_planner.dart';
import '../engine/scene_builder.dart';
import 'debug_logger.dart';
import 'package:vector_math/vector_math_64.dart' as v;

class OrganizationService {
  final GeminiService _gemini = GeminiService();

  /// SMART SORT: structured InstructionSteps for cinematic execution.
  ///
  /// Gemini proposes (weight/category per tote + swap/move/merge/remove);
  /// SmartSortPlanner validates against the real rack (heavy low, like with
  /// like, never delete contents) and fills docks. Without a key, or when the
  /// AI returns nothing usable, the deterministic offline plan is used.
  Future<List<InstructionStep>> generateInstructionSteps(List<Tote> totes, {InventoryState? state}) async {
    final rows = state?.gridRows ?? 5;
    final cols = state?.gridCols ?? 5;
    String labelFor(int r, int c) => state?.formatSlotLabel(r, c) ?? '${String.fromCharCode(65 + r)}${c + 1}';
    String toteLabel(Tote t) => state?.getDisplayName(t) ?? t.displayAlias;
    final planner = SmartSortPlanner(rows: rows, cols: cols, labelFor: labelFor);

    // 1. Manifest with rack geometry so "bottom shelf" is unambiguous.
    final manifest = StringBuffer();
    final bottom = [for (int c = 0; c < cols; c++) labelFor(rows - 1, c)];
    final top = [for (int c = 0; c < cols; c++) labelFor(0, c)];
    final occupied = {for (final t in totes) if (t.row >= 0 && t.col >= 0) (t.row, t.col)};
    final free = [
      for (int r = 0; r < rows; r++)
        for (int c = 0; c < cols; c++)
          if (!occupied.contains((r, c))) labelFor(r, c)
    ];
    manifest.writeln("Rack: $rows shelves x $cols columns.");
    manifest.writeln("BOTTOM shelf slots: ${bottom.join(', ')}");
    manifest.writeln("TOP shelf slots: ${top.join(', ')}");
    manifest.writeln("Free slots: ${free.isEmpty ? 'none' : free.join(', ')}");
    manifest.writeln("\nTotes:");
    for (final t in totes) {
      final label = toteLabel(t);
      final shelf = t.row >= 0 ? "shelf ${rows - t.row} of $rows from the bottom" : "on the floor";
      final items = toteItemNames(t);
      manifest.writeln("- $label ($shelf): ${items.isEmpty ? 'EMPTY' : items.join('; ')}");
    }

    // 2. Ask the AI ('' = no key / failed).
    final raw = await _gemini.generateSmartSortPlan(manifest.toString());

    final aiWeight = <String, WeightClass>{};
    final aiCategory = <String, String>{};
    final rawSteps = <InstructionStep>[];
    if (raw.trim().isNotEmpty) {
      try {
        final clean = raw.replaceAll('```json', '').replaceAll('```', '').trim();
        final decoded = jsonDecode(clean);
        final Map<String, dynamic> obj = decoded is Map<String, dynamic>
            ? decoded
            : {'totes': const [], 'steps': decoded is List ? decoded : const []};
        for (final e in (obj['totes'] as List? ?? const [])) {
          if (e is! Map) continue;
          final t = _findToteByLabel(totes, '${e['label'] ?? ''}', state: state);
          if (t == null) continue;
          final w = weightClassFromString(e['weight']?.toString());
          if (w != null) aiWeight[t.id] = w;
          final cat = e['category']?.toString().trim().toLowerCase();
          if (cat != null && cat.isNotEmpty) aiCategory[t.id] = cat;
        }
        final list = obj['steps'] as List? ?? const [];
        for (var i = 0; i < list.length; i++) {
          final e = list[i];
          if (e is! Map) continue;
          final action = ActionType.values.firstWhere(
            (a) => a.name == e['action']?.toString().toLowerCase(),
            orElse: () => ActionType.move,
          );
          final src = _findToteByLabel(totes, '${e['source'] ?? ''}', state: state);
          if (src == null) continue;
          final targetLabel = '${e['target'] ?? ''}';
          final tgtTote = targetLabel.isEmpty ? null : _findToteByLabel(totes, targetLabel, state: state);
          final tgtSlot = _parseSlot(targetLabel, state);
          final dockSlot = _parseSlot('${e['dock'] ?? ''}', state);
          rawSteps.add(InstructionStep(
            id: 'ai_step_$i',
            actionType: action,
            sourceId: src.id,
            targetId: action == ActionType.merge ? tgtTote?.id : null,
            sourceLabel: toteLabel(src),
            targetLabel: targetLabel,
            description: '${e['reason'] ?? 'Smarter layout'}',
            targetRow: tgtSlot?.$1,
            targetCol: tgtSlot?.$2,
            dockRow: dockSlot?.$1,
            dockCol: dockSlot?.$2,
          ));
        }
      } catch (e) {
        DebugLogger().log("AI PARSE ERROR: $e");
      }
    }

    // 3. Validate against the real rack (or plan offline).
    final plannerTotes = [
      for (final t in totes) PlannerTote.fromTote(t, toteLabel(t), weight: aiWeight[t.id], category: aiCategory[t.id])
    ];
    var steps = planner.validate(rawSteps, plannerTotes);
    if (steps.isEmpty) {
      DebugLogger().log("AI_ORG: using offline smart sort (${rawSteps.isEmpty ? 'no AI plan' : 'AI plan invalid'})");
      steps = planner.offlinePlan(plannerTotes);
    }

    // 4. Visual metadata (seeded so replays look identical).
    return [for (var i = 0; i < steps.length; i++) _withVisuals(steps[i], i)];
  }

  (int, int)? _parseSlot(String label, InventoryState? state) {
    final s = label.toUpperCase().trim();
    if (s.length < 2) return null;
    final parsed = state?.parseSlotLabel(s);
    if (parsed != null) return parsed;
    final r = s.codeUnitAt(0) - 65;
    final c = int.tryParse(s.substring(1));
    if (r < 0 || c == null) return null;
    return (r, c - 1);
  }

  InstructionStep _withVisuals(InstructionStep step, int i) {
    final sr = step.sourceRow ?? 0, sc = step.sourceCol ?? 0;
    final launch = RackDimensions.slotPosition(sr, sc);
    v.Vector3 landing;
    switch (step.actionType) {
      case ActionType.remove:
        landing = v.Vector3(launch.x, 0, -1000); // toss to floor
        break;
      case ActionType.merge:
        // Preview arc runs donor -> survivor; the dock slot lives on the step.
        landing = RackDimensions.slotPosition(step.targetRow ?? sr, step.targetCol ?? sc);
        break;
      case ActionType.swap:
      case ActionType.move:
        landing = RackDimensions.slotPosition(step.targetRow ?? sr, step.targetCol ?? sc);
        break;
    }
    final seed = (step.sourceId.hashCode ^ (i * 7919) ^ (step.targetId?.hashCode ?? 0)) & 0x7fffffff;
    return step.copyWith(
      visualMetadata: VisualMetadata(
        launchPoint: launch,
        landingPoint: landing,
        landingAngle: 45.0,
        lidOffsetX: 0,
        lidOffsetZ: 0,
        lidFaceUp: true,
        randomSeed: seed,
      ),
    );
  }

  Tote? _findToteByLabel(List<Tote> totes, String label, {InventoryState? state}) {
    final searchLabel = label.toUpperCase().trim();
    try {
      // Direct match: use getDisplayName when state provided (convention-aware)
      return totes.firstWhere(
        (t) => (state != null ? state.getDisplayName(t).toUpperCase() : t.displayAlias.toUpperCase()) == searchLabel ||
               t.id.substring(0, 8).toUpperCase() == searchLabel.replaceAll('0X', '')
      );
    } catch (_) {
      // Try parseSlotLabel when state provided, else fallback to legacy A1 format
      if (state != null) {
        final parsed = state.parseSlotLabel(searchLabel);
        if (parsed != null) {
          try {
            return totes.firstWhere((t) => t.row == parsed.$1 && t.col == parsed.$2);
          } catch (_) {}
        }
      }
      if (searchLabel.length >= 2) {
        try {
          int row = searchLabel.codeUnitAt(0) - 65;
          int col = int.parse(searchLabel.substring(1)) - 1;
          return totes.firstWhere((t) => t.row == row && t.col == col);
        } catch (e) {
          return null;
        }
      }
      return null;
    }
  }

  Future<List<String>> generateOrganizationPlan(List<Tote> totes, {InventoryState? state}) async {
    DebugLogger().log("AI_ORG: Building manifest for ${totes.length} totes...");
    
    // 1. Build detailed inventory manifest with quantities
    StringBuffer manifest = StringBuffer("Current Warehouse Inventory:\n");
    int itemCount = 0;
    for (var tote in totes) {
      // Ground truth: use getDisplayName when state provided for convention-based labels
      String label = state != null ? state.getDisplayName(tote) : (tote.displayAlias.isNotEmpty ? tote.displayAlias : tote.id.substring(0, 8));
      manifest.writeln("\n- Tote Label: $label (Location: ${tote.row >= 0 ? label : "Floor"}):");
      if (tote.itemQuantities.isNotEmpty) {
        tote.itemQuantities.forEach((item, qty) {
          String qtyDesc = qty.startsWith('~') || (int.tryParse(qty) ?? 0) > 0 ? "Qty: $qty" : "(Generalized)";
          manifest.writeln("  * $item [$qtyDesc]");
          itemCount++;
        });
      } else if (tote.contents.isNotEmpty) {
        manifest.writeln("  * ${tote.contents} [Unquantified]");
        itemCount++;
      }
    }
    String inventoryText = manifest.toString();
    
    DebugLogger().log("AI_ORG: Manifest built with $itemCount items. Sending to Gemini...");
    DebugLogger().log("AI_ORG: Manifest Preview: ${inventoryText.substring(0, inventoryText.length.clamp(0, 200))}...");

    // 2. Send to Gemini
    // Note: GeminiService prompt asks for JSON, so we receive a JSON string.
    String rawPlan = await _gemini.generateOrganizationPlan(inventoryText);
    
    DebugLogger().log("AI_ORG: Raw response received (${rawPlan.length} chars)");

    // 3. Process the response
    List<String> steps = [];

    try {
      // Clean up markdown if Gemini wrapped it in ```json ... ```
      String cleanJson = rawPlan.replaceAll('```json', '').replaceAll('```', '').trim();

      // The AI might return a single JSON array [...] or multiple JSON objects {..}\n{..}
      List<dynamic> jsonObjects = [];

      if (cleanJson.startsWith('[')) {
        // Case A: It's a proper JSON array
        jsonObjects = jsonDecode(cleanJson);
      } else if (cleanJson.startsWith('{')) {
        // Case B: Newline-separated JSON objects (NDJSON) or single object
        final regex = RegExp(r'\{[^{}]*\}'); 
        final matches = regex.allMatches(cleanJson);
        for (final match in matches) {
           try {
             jsonObjects.add(jsonDecode(match.group(0)!));
           } catch (e) {
             // Skip malformed lines
             DebugLogger().log("Skipping malformed JSON object: ${e.toString()}");
           }
        }
      }

      // Format the parsed objects into readable UI strings
      for (var obj in jsonObjects) {
        if (obj is Map<String, dynamic>) {
          String action = (obj['action'] ?? 'Move').toString().toUpperCase();
          String source = obj['source'] ?? 'Unknown';
          String target = obj['target'] ?? 'Unknown';
          String reason = obj['reason'] ?? 'Better organization';

          DebugLogger().log("AI_ORG: Suggested $action from $source to $target: $reason");

          // Create a nice human-readable string
          steps.add("$action: $source → $target\n($reason)");
        }
      }

    } catch (e) {
      DebugLogger().log("Error parsing Organization Plan JSON: $e");
      // Fallback: If parsing fails entirely, try the old newline split method
      // just in case the AI ignored instructions and sent plain text.
      steps = rawPlan
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty && !line.startsWith('{') && !line.startsWith('}') && !line.startsWith('['))
          .toList();
    }

    if (steps.isEmpty) {
      steps.add("Inventory is already optimized or no clear moves identified.");
    }

    return steps;
  }
}
