import 'dart:convert';
import '../models/tote.dart';
import '../models/inventory_state.dart';
import '../models/instruction_step.dart';
import 'gemini_service.dart';
import 'debug_logger.dart';
import 'package:vector_math/vector_math_64.dart' as v;

class OrganizationService {
  final GeminiService _gemini = GeminiService();

  /// NEW PLATINUM METHOD: Returns structured InstructionSteps for cinematic execution
  /// [state] optional - if provided, uses slot label convention for target parsing
  Future<List<InstructionStep>> generateInstructionSteps(List<Tote> totes, {InventoryState? state}) async {
    // 1. Build detailed inventory manifest
    StringBuffer manifest = StringBuffer("Current Inventory:\n");
    for (var tote in totes) {
      final label = state?.getDisplayName(tote) ?? tote.displayAlias;
      manifest.writeln("- Tote $label (ID: ${tote.id.substring(0,8)}) at [${tote.row >= 0 ? label : "Floor"}]:");
      if (tote.itemQuantities.isNotEmpty) {
        tote.itemQuantities.forEach((item, qty) {
          String qtyDesc = qty.startsWith('~') || (int.tryParse(qty) ?? 0) > 0 ? "Qty: $qty" : "(Generalized)";
          manifest.writeln("  * $item ($qtyDesc)");
        });
      } else if (tote.contents.isNotEmpty) {
        manifest.writeln("  * ${tote.contents}");
      }
    }

    // 2. Call Gemini
    String rawPlan = await _gemini.generateOrganizationPlan(manifest.toString());

    // 3. Parse JSON results into InstructionSteps
    List<InstructionStep> steps = [];
    try {
      String cleanJson = rawPlan.replaceAll('```json', '').replaceAll('```', '').trim();
      List<dynamic> jsonObjects = [];
      if (cleanJson.startsWith('[')) {
        jsonObjects = jsonDecode(cleanJson);
      } else {
        final regex = RegExp(r'\{[^{}]*\}'); 
        final matches = regex.allMatches(cleanJson);
        for (final match in matches) {
          jsonObjects.add(jsonDecode(match.group(0)!));
        }
      }

      for (var i = 0; i < jsonObjects.length; i++) {
        var obj = jsonObjects[i];
        String actionStr = obj['action']?.toString().toLowerCase() ?? 'move';
        ActionType action = ActionType.values.firstWhere((e) => e.name == actionStr, orElse: () => ActionType.move);
        
        String sourceLabel = obj['source'] ?? '';
        String targetLabel = obj['target'] ?? '';
        String reason = obj['reason'] ?? 'Consolidate items';

        // Find the actual tote ID from the label (e.g. "A1")
        // Uses getDisplayName when state provided for convention-aware matching
        Tote? sourceTote = _findToteByLabel(totes, sourceLabel, state: state);
        if (sourceTote == null) continue;

        // Calculate visual metadata for the animation
        double inch = 25.4;
        v.Vector3 launchPoint = v.Vector3(
          sourceTote.col * (20 * inch + 1.5 * inch) + (1.5 * inch),
          sourceTote.row * 18.0 * inch + 100 + (3.5 * inch),
          0
        );

        // Target position calculation
        v.Vector3 landingPoint;
        if (action == ActionType.remove) {
          landingPoint = v.Vector3(launchPoint.x, 0, -1000); // Toss to floor
        } else {
          // Parse target label like "B2" or "A1" using convention if state provided
          int? targetRow, targetCol;
          if (state != null) {
            final parsed = state.parseSlotLabel(targetLabel);
            if (parsed != null) {
              targetRow = parsed.$1;
              targetCol = parsed.$2;
            }
          }
          if (targetRow == null || targetCol == null) {
            // Fallback: old format (letter=row, number=col)
            if (targetLabel.length >= 2) {
              targetRow = targetLabel.codeUnitAt(0) - 65;
              targetCol = int.tryParse(targetLabel.substring(1)) != null ? int.parse(targetLabel.substring(1)) - 1 : 0;
            }
          }
          landingPoint = v.Vector3(
            (targetCol ?? 0) * (20 * inch + 1.5 * inch) + (1.5 * inch),
            (targetRow ?? 0) * 18.0 * inch + 100 + (3.5 * inch),
            0
          );
        }

        steps.add(InstructionStep(
          id: 'ai_step_$i',
          actionType: action,
          sourceId: sourceTote.id,
          sourceLabel: sourceLabel,
          targetLabel: targetLabel,
          description: reason,
          visualMetadata: VisualMetadata(
            launchPoint: launchPoint,
            landingPoint: landingPoint,
            landingAngle: 45.0,
            lidOffsetX: 0,
            lidOffsetZ: 0,
            lidFaceUp: true,
            randomSeed: i,
          ),
        ));
      }
    } catch (e) {
      DebugLogger().log("AI PARSE ERROR: $e");
    }

    return steps;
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
