import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/foundation.dart';
import '../services/debug_logger.dart';

/// PLATINUM REFACTOR: Gemini 2.0 Flash with Quantization Logic
class GeminiService {
  static const String _apiKey = 'AIzaSyCZm5ciwvOgMOxK-fks03e0TInPrBOtImU'; 
  late final GenerativeModel _model;

  GeminiService() {
    _model = GenerativeModel(
      model: 'gemini-2.0-flash', // LATEST MODEL
      apiKey: _apiKey,
      safetySettings: [
        SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
        SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
      ],
    );
  }

  static Future<void> printAvailableModels() async {
    DebugLogger().log("AI READY: gemini-2.0-flash (PLATINUM)");
  }

  /// Analyze tote image with Quantization support and Emoji categorization
  /// Returns JSON: {"items": {"ItemName": quantity, ...}, "emojis": "🛠️⚡🔋", "category": "Gear"}
  /// Quantity 0 = Generalized/Uncountable item
  /// Quantity with "~" prefix = Tilde Estimate (low confidence)
  Future<String> analyzeToteImage(String imagePath) async {
    try {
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

  /// Generate organization plan with quantity awareness and clothing categories
  Future<String> generateOrganizationPlan(String inventoryText) async {
    try {
      final content = [
        Content.text(
          "You are a warehouse organizer specializing in clothing and gear storage.\n"
          "Analyze this inventory and suggest moves to group similar items together.\n\n"
          "CATEGORY GROUPINGS:\n"
          "- Tops: shirts, jackets, sweaters, hoodies, vests\n"
          "- Bottoms: pants, shorts, skirts, jeans\n"
          "- Shoes: all footwear\n"
          "- Gear: bags, accessories, equipment, belts, hats\n\n"
          "QUANTITY RULES:\n"
          "- Qty: 0 = Generalized (uncountable/mixed)\n"
          "- Qty: 5 = Exact count (high confidence)\n"
          "- Qty: ~5 = Tilde Estimate (uncertain count)\n\n"
          "Format each suggestion as JSON:\n"
          "{\n"
          "  \"action\": \"swap\" | \"move\" | \"remove\",\n"
          "  \"source\": \"A1\",\n"
          "  \"target\": \"B2\",\n"
          "  \"reason\": \"Group tops together\"\n"
          "}\n\n"
          "Inventory:\n$inventoryText"
        )
      ];
      
      DebugLogger().log("AI: Generating organization plan...");
      final response = await _model.generateContent(content);
      DebugLogger().log("AI: Plan generated.");
      
      return response.text ?? "No plan generated.";
    } catch (e) {
      DebugLogger().log('AI PLAN ERROR: $e');
      return "Plan generation failed: $e";
    }
  }
}
