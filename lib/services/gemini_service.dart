import 'package:free_inventory_management_system/compat/io.dart';
import '../config/env_loader.dart';
import '../config/guest_demo.dart';
import 'ai/ai_settings.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/foundation.dart';
import '../services/debug_logger.dart';

/// Gemini model used by every call in the app.
/// gemini-2.0-flash was shut down on 2026-06-01 (Google's deprecations page
/// lists gemini-3.6-flash as its replacement). Keep this the single source.
const String kGeminiModel = 'gemini-3.6-flash';

/// PLATINUM REFACTOR: Gemini Flash with Quantization Logic
class GeminiService {
  static String get _apiKey => AiSettings.instance.effectiveGeminiKey;
  late final GenerativeModel _model;

  GeminiService() {
    if (_apiKey.isNotEmpty) {
      _model = GenerativeModel(
        model: kGeminiModel,
        apiKey: _apiKey,
        safetySettings: [
          SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
          SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
        ],
      );
    }
  }

  static Future<void> printAvailableModels() async {
    DebugLogger().log("AI READY: $kGeminiModel");
  }

  /// Analyze tote image with Quantization support and Emoji categorization
  /// Returns JSON: {"items": {"ItemName": quantity, ...}, "emojis": "🛠️⚡🔋", "category": "Gear"}
  /// Quantity 0 = Generalized/Uncountable item
  /// Quantity with "~" prefix = Tilde Estimate (low confidence)
  Future<String> analyzeToteImage(String imagePath) async {
    try {
      if (_apiKey.isEmpty) {
        DebugLogger().log("AI blocked: no Gemini key; guests cannot run photo search.");
        throw StateError(GuestDemo.aiBlocked);
      }
      final file = File(imagePath);
      if (!await file.exists()) return '{"items": {}, "emojis": "📦", "category": "Unknown"}';

      final imageBytes = await file.readAsBytes();
      
      // LIVING INVENTORY PROMPT: Quantization + Category Emojis + Clothing Categories
      final prompt = TextPart(
        "Analyze this storage bin. Return a valid JSON object with three fields:\n"
        "1. 'items': A map of item names to estimated quantities.\n"
        "   - If countable with HIGH confidence (>90%), return exact integer: 5\n"
        "   - If countable but UNCERTAIN (<90% confidence), return tilde estimate: \"~5\"\n"
        "   - If uncountable/generalized, return 0\n"
        "2. 'emojis': A string of 3-5 emojis representing contents.\n"
        "   - Tools: 🛠️🪛🔧  Electronics: ⚡🔌🔋  Hardware: 🔩🪛  Craft: ✂️🧵\n"
        "   - Clothing: 👕👖👟  General: 📦  Unknown: ❓\n"
        "3. 'category': Primary category (one of: Tops, Bottoms, Shoes, Gear, Tools, Electronics, Hardware, Craft, General)\n"
        "   - Tops: shirts, jackets, sweaters\n"
        "   - Bottoms: pants, shorts, skirts\n"
        "   - Shoes: footwear of any kind\n"
        "   - Gear: bags, accessories, equipment\n"
        "No markdown formatting. Return valid JSON only.\n"
        "Example: {\"items\": {\"T-Shirts\": \"~5\", \"Jacket\": 1}, \"emojis\": \"👕🧥\", \"category\": \"Tops\"}"
      );
      
      final imagePart = DataPart('image/jpeg', imageBytes);

      DebugLogger().log("AI: Sending to Gemini 2.0 Flash...");
      final response = await _model.generateContent([Content.multi([prompt, imagePart])]);
      DebugLogger().log("AI: Response received.");
      
      return _cleanJson(response.text);
    } catch (e) {
      DebugLogger().log('Gemini Error: $e');
      if (e is StateError) rethrow;
      return '{"items": {}, "emojis": "📦", "category": "Unknown"}';
    }
  }
  
  /// Parse user input and apply tilde estimation for uncertain quantities
  /// Words like "About", "Maybe", "~", "around", "approximately" trigger tilde
  static String applyTildeEstimation(String userInput, int quantity) {
    final uncertainWords = ['about', 'maybe', '~', 'around', 'approximately', 'roughly', 'estimate', 'guess'];
    final lowerInput = userInput.toLowerCase();
    
    for (final word in uncertainWords) {
      if (lowerInput.contains(word)) {
        return '~$quantity';
      }
    }
    
    // If user already typed ~, preserve it
    if (userInput.contains('~')) {
      return '~$quantity';
    }
    
    return quantity.toString();
  }
  
  /// Check if a quantity string represents a tilde estimate
  static bool isTildeEstimate(dynamic quantity) {
    if (quantity is String) {
      return quantity.startsWith('~');
    }
    return false;
  }
  
  /// Parse quantity from string (handles tilde estimates)
  static int parseQuantity(dynamic quantity) {
    if (quantity is int) return quantity;
    if (quantity is String) {
      final cleaned = quantity.replaceAll('~', '').trim();
      return int.tryParse(cleaned) ?? 0;
    }
    return 0;
  }

  String _cleanJson(String? text) {
    if (text == null) return '{"items": {}, "emojis": "📦"}';
    // Strip markdown code blocks if present
    String clean = text.replaceAll(RegExp(r'```json|```'), '').trim();
    if (!clean.startsWith('{')) return '{"items": {}, "emojis": "📦"}';
    return clean;
  }

  /// Parse spoken inventory text into items with quantities.
  /// Returns JSON: {"items": {"ItemName": 5, "OtherItem": "~5"}, ...}
  /// "about"/"roughly"/"approximately" → ~ prefix
  Future<String> parseVocalQuantities(String text) async {
    try {
      if (_apiKey.isEmpty) {
        DebugLogger().log("AI blocked: no Gemini key; guests cannot run vocal parse.");
        throw StateError(GuestDemo.aiBlocked);
      }
      if (text.trim().isEmpty) return '{"items": {}}';
      final prompt = "Parse this spoken inventory: \"$text\"\n"
          "Return a valid JSON object with one field: 'items' - a map of item names to quantities.\n"
          "Rules:\n"
          "- Default to exact number: 5\n"
          "- If user said 'about', 'roughly', 'approximately', or similar, use tilde: \"~5\"\n"
          "- Extract all item names and their quantities from the speech.\n"
          "Example input: \"I have about 5 screws, exactly 2 hammers, and roughly 10 nails\"\n"
          "Example output: {\"items\": {\"screws\": \"~5\", \"hammers\": \"2\", \"nails\": \"~10\"}}\n"
          "No markdown. Return valid JSON only.";
      final response = await _model.generateContent([Content.text(prompt)]);
      return _cleanJson(response.text);
    } catch (e) {
      DebugLogger().log('Gemini parseVocalQuantities: $e');
      if (e is StateError) rethrow;
      return '{"items": {}}';
    }
  }

  /// Generate organization plan with quantity awareness and flexible categorization
  /// SMART SORT plan as JSON (schema-constrained). Returns '' when there is
  /// no key or the call fails, so the caller falls back to the offline
  /// planner instead of a mock plan.
  Future<String> generateSmartSortPlan(String manifest) async {
    if (_apiKey.isEmpty) {
      DebugLogger().log("AI: no key, smart sort uses the offline planner");
      return '';
    }
    final schema = Schema.object(
      properties: {
        'totes': Schema.array(
          items: Schema.object(
            properties: {
              'label': Schema.string(),
              'category': Schema.string(description: 'one short lowercase word, e.g. tools, kitchen, electronics'),
              'weight': Schema.enumString(enumValues: ['light', 'medium', 'heavy']),
            },
            requiredProperties: ['label', 'category', 'weight'],
          ),
        ),
        'steps': Schema.array(
          items: Schema.object(
            properties: {
              'action': Schema.enumString(enumValues: ['swap', 'move', 'merge', 'remove']),
              'source': Schema.string(),
              'target': Schema.string(nullable: true),
              'dock': Schema.string(nullable: true),
              'reason': Schema.string(),
            },
            requiredProperties: ['action', 'source', 'reason'],
          ),
        ),
      },
      requiredProperties: ['totes', 'steps'],
    );
    try {
      final model = GenerativeModel(
        model: kGeminiModel,
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: schema,
          temperature: 0.2,
        ),
      );
      final prompt =
          "You organize a home storage rack of identical 20x18 inch totes.\n"
          "Return a short plan (2 to 6 steps) that makes the rack smarter.\n\n"
          "RULES, in priority order:\n"
          "1. Heavy totes belong on the BOTTOM shelf, light totes high up. Judge weight from the item names "
          "(paint, books, tools, canned food, liquids = heavy; clothes, decorations, linens = light).\n"
          "2. Like with like: related items share a tote or sit next to each other.\n"
          "3. MERGE two totes when their items belong together and plausibly fit in ONE tote. "
          "source = the tote that gets emptied (it is destroyed), target = the tote that keeps everything, "
          "dock = the best free slot for the merged tote (heavy low).\n"
          "4. MOVE a tote to a free slot, or SWAP two totes, to fix weight order or grouping.\n"
          "5. REMOVE only totes that are completely empty. Never remove a tote that has items.\n"
          "Use the exact slot labels given below for source, target and dock.\n"
          "Also classify every tote: category (one word) and weight (light/medium/heavy).\n\n"
          "$manifest";
      DebugLogger().log("AI: Generating smart sort plan ($kGeminiModel)...");
      final res = await model.generateContent([Content.text(prompt)]);
      return res.text ?? '';
    } catch (e) {
      DebugLogger().log("AI smart sort failed: $e");
      return '';
    }
  }

  Future<String> generateOrganizationPlan(String inventoryText) async {
    try {
      if (_apiKey.isEmpty) {
        DebugLogger().log("AI blocked: no Gemini key; guests cannot run the organizer wand.");
        throw StateError(GuestDemo.aiBlocked);
      }
      final content = [
        Content.text(
          "You are a master warehouse organizer specializing in intelligent item grouping.\n"
          "Analyze this inventory and suggest 2-4 moves to group related items together.\n\n"
          "INTELLIGENT GROUPING PRIORITIES (CRITICAL):\n"
          "1. Food/Spices: If Salt is in A1 and Pepper is in B2, SWAP them to be adjacent or move them to the same tote.\n"
          "2. Tools: Hammer, Screwdriver, and Nails belong in the same zone.\n"
          "3. Clothing: Keep Tops near Bottoms, or group by type.\n"
          "4. Electronics: Cables and Chargers should be together.\n"
          "5. Visual Persistence: If items look similar or are identified as the same part (e.g., 'nut', 'bolt'), group them.\n\n"
          "CRITICAL RULE: Use the 'Tote Label' (e.g., A1, B2) as the source and target in your suggestions.\n\n"
          "QUANTITY RULES:\n"
          "- Qty: 0 = Generalized (uncountable/mixed)\n"
          "- Qty: 5 = Exact count\n"
          "- Qty: ~5 = Estimate\n\n"
          "REMOVE ACTION: For empty or nearly-empty totes (no items or just 'Empty slot'), use action \"remove\" to consolidate space. Target is not needed for remove.\n\n"
          "Format each suggestion as a JSON array of objects:\n"
          "[\n"
          "  {\n"
          "    \"action\": \"swap\",\n"
          "    \"source\": \"A1\",\n"
          "    \"target\": \"B2\",\n"
          "    \"reason\": \"Group spices (Salt & Pepper) together\"\n"
          "  },\n"
          "  {\n"
          "    \"action\": \"remove\",\n"
          "    \"source\": \"C3\",\n"
          "    \"reason\": \"Remove empty tote to consolidate space\"\n"
          "  }\n"
          "]\n\n"
          "Inventory:\n$inventoryText"
        )
      ];
      
      DebugLogger().log("AI: Generating organization plan...");
      final response = await _model.generateContent(content);
      DebugLogger().log("AI: Plan generated.");
      
      return response.text ?? "No plan generated.";
    } catch (e) {
      DebugLogger().log('AI PLAN ERROR: $e');
      if (e is StateError) rethrow;
      return "Plan generation failed: $e";
    }
  }
}
