import 'dart:convert'; // Added for JSON parsing
import '../models/tote.dart';
import 'gemini_service.dart';
import 'debug_logger.dart';

class OrganizationService {
  final GeminiService _gemini = GeminiService();

  Future<List<String>> generateOrganizationPlan(List<Tote> totes) async {
    // 1. Build detailed inventory manifest with quantities
    StringBuffer manifest = StringBuffer("Current Warehouse Inventory:\n");
    for (var tote in totes) {
      manifest.writeln("\n- Tote ${tote.id.substring(0, 8)} at Row ${tote.row}, Col ${tote.col}:");
      if (tote.itemQuantities.isNotEmpty) {
        tote.itemQuantities.forEach((item, qty) {
          String qtyDesc = qty > 0 ? "Qty: $qty" : "(Generalized)";
          manifest.writeln("  * $item [$qtyDesc]");
        });
      } else if (tote.contents.isNotEmpty) {
        manifest.writeln("  * ${tote.contents} [Unquantified]");
      } else {
        manifest.writeln("  * (Empty)");
      }
    }
    String inventoryText = manifest.toString();

    // 2. Send to Gemini
    // Note: GeminiService prompt asks for JSON, so we receive a JSON string.
    String rawPlan = await _gemini.generateOrganizationPlan(inventoryText);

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

          // Create a nice human-readable string
          // Example: "MOVE: Row 0, Col 1 → Row 2, Col 2 (Group tools together)"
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
