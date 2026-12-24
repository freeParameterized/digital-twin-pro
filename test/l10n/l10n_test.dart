import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/l10n/l10n.dart';
import 'package:free_inventory_management_system/services/sorting/category_taxonomy.dart';

Map<String, dynamic> _arb(String lang) => jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

Set<String> _placeholders(String s) => RegExp(r'\{(\w+)[,}]').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  final en = _arb('en');
  final es = _arb('es');
  final keys = en.keys.where((k) => !k.startsWith('@')).toList();

  test('Spanish has every English key and nothing extra', () {
    final esKeys = es.keys.where((k) => !k.startsWith('@')).toSet();
    expect(keys.where((k) => !esKeys.contains(k)), isEmpty, reason: 'missing in app_es.arb');
    expect(esKeys.where((k) => !en.containsKey(k)), isEmpty, reason: 'only in app_es.arb');
  });

  test('placeholders match and no string is empty', () {
    for (final k in keys) {
      final a = en[k] as String;
      final b = es[k] as String;
      expect(a.trim(), isNotEmpty, reason: k);
      expect(b.trim(), isNotEmpty, reason: k);
      expect(_placeholders(b), _placeholders(a), reason: k);
    }
  });

  test('every category has a Spanish label', () {
    final l = lookupAppLocalizations(const Locale('es'));
    final lEn = lookupAppLocalizations(const Locale('en'));
    for (final name in kCategoryNames) {
      expect(localizedCategory(lEn, name), name);
      final es = localizedCategory(l, name);
      expect(es, isNotEmpty);
      if (name != 'General') expect(es, isNot(name), reason: name);
    }
    expect(localizedCategory(l, 'toys'), l.categoryToysGames, reason: 'legacy names map too');
    expect(localizedCategory(l, 'Something new'), 'Something new');
  });

  test('phone language resolves to a supported locale', () {
    expect(AppLanguage.resolve(const [Locale('es', 'MX')]), const Locale('es'));
    expect(AppLanguage.resolve(const [Locale('fr'), Locale('es', 'US')]), const Locale('es'));
    expect(AppLanguage.resolve(const [Locale('de')]), const Locale('en'));
    expect(AppLanguage.resolve(null), const Locale('en'));
  });

  test('picked language drives l10nNow', () {
    AppLanguage.instance.debugSet(AppLanguageChoice.es);
    expect(l10nNow.commonCancel, 'Cancelar');
    AppLanguage.instance.debugSet(AppLanguageChoice.en);
    expect(l10nNow.commonCancel, 'Cancel');
    AppLanguage.instance.debugSet(AppLanguageChoice.system);
  });
}
