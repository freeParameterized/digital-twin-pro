import 'dart:ui' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/l10n/l10n.dart';
import 'package:free_inventory_management_system/services/ai/ai_service.dart';
import 'package:free_inventory_management_system/services/ai/ai_settings.dart';
import 'package:free_inventory_management_system/services/sorting/category_taxonomy.dart';

void main() {
  tearDown(() => AppLanguage.instance.debugSet(AppLanguageChoice.system));

  group('offline categories from Spanish item names', () {
    test('common bins land in the right category', () {
      expect(inferCategory(['Martillo', 'Destornillador Phillips', 'Cinta métrica']), 'Tools');
      expect(inferCategory(['Tornillos', 'Tuercas', 'Arandelas']), 'Hardware');
      expect(inferCategory(['Cables USB', 'Cargador de celular', 'Pilas AA']), 'Electrical');
      expect(inferCategory(['Adornos de Navidad', 'Esferas navideñas', 'Guirnalda']), 'Holiday & Decor');
      expect(inferCategory(['Camisetas', 'Pantalones', 'Calcetines']), 'Clothing');
      expect(inferCategory(['Sábanas', 'Toallas', 'Almohadas']), 'Linens');
      expect(inferCategory(['Lápices', 'Cuaderno', 'Engrapadora']), 'Office & Paper');
      expect(inferCategory(['Muñecas', 'Rompecabezas', 'Peluche']), 'Toys & Games');
      expect(inferCategory(['Cepillo de dientes', 'Pasta de dientes', 'Champú']), 'Health & Personal');
      expect(inferCategory(['Lata de pintura', 'Rodillo', 'Lija']), 'Paint & Finishing');
    });

    test('accents are optional', () {
      expect(inferCategory(['lapiz']), 'Office & Paper');
      expect(inferCategory(['LÁPIZ']), 'Office & Paper');
      expect(inferCategory(['jabon']), inferCategory(['jabón']));
    });

    test('the more specific Spanish phrase wins', () {
      expect(inferCategory(['Toallas de papel']), 'Cleaning');
      expect(inferCategory(['Aceite de motor']), 'Automotive');
      expect(inferCategory(['Ropa de cama']), 'Linens');
    });

    test('English results are unchanged', () {
      expect(inferCategory(['Hammer', 'Phillips Screwdriver', 'Tape Measure']), 'Tools');
      expect(inferCategory(['Short HDMI cable']), 'Electrical');
      expect(inferCategory(['Taco seasoning']), 'General');
    });
  });

  group('Claude prompts follow the app language', () {
    test('English prompt has no Spanish instruction', () {
      final p = AiService.binPrompt(photoCount: 1);
      expect(p, isNot(contains('Spanish')));
    });

    test('Spanish prompt asks for Spanish names and keeps recorded ones', () {
      final p = AiService.binPrompt(photoCount: 2, knownContents: const {'Hammer': '1'}, language: 'es');
      expect(p, contains(kSpanishNamesInstruction));
      expect(p, contains('Hammer (1)'));
      expect(p.trim().endsWith('Catalogue the contents.'), isTrue);
    });
  });

  test('user-facing AI messages switch language', () {
    AppLanguage.instance.debugSet(AppLanguageChoice.es);
    expect(AiUnavailable().message, contains('Configuración > IA'));
    expect(kClaudeModels.first.note, startsWith('Predeterminado'));
    AppLanguage.instance.debugSet(AppLanguageChoice.en);
    expect(AiUnavailable().message, 'AI is off or has no key. Open Settings > AI to add your Claude, Gemini or Grok key.');
    expect(kClaudeModels.first.note, kClaudeModels.first.noteEn);
  });

  test('category labels for the stored English keys', () {
    final es = lookupAppLocalizations(const Locale('es'));
    expect(localizedCategory(es, 'Food & Pantry'), 'Comida y despensa');
    expect(localizedCategory(es, canonicalCategory('pantry')), 'Comida y despensa');
  });
}
