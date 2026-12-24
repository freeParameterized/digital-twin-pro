/// One import for translated text.
///
/// In widgets: `context.l10n.commonCancel`.
/// Outside widgets (services, models, background jobs): `l10nNow.commonCancel`.
///
/// Strings live in lib/l10n/app_en.arb (the template) and app_es.arb.
library;

import 'package:flutter/widgets.dart';

import '../services/sorting/category_taxonomy.dart';
import 'app_language.dart';
import 'app_localizations.dart';

export 'app_language.dart';
export 'app_localizations.dart';

extension L10nContext on BuildContext {
  /// Translated strings for this widget. Falls back to the app language when
  /// the widget sits above MaterialApp's Localizations (or in a bare test).
  AppLocalizations get l10n => Localizations.of<AppLocalizations>(this, AppLocalizations) ?? l10nNow;
}

/// Translated strings in the language the app is showing right now.
AppLocalizations get l10nNow => lookupAppLocalizations(AppLanguage.instance.effectiveLocale);

/// Display name for a stored category. Bins keep the English name as their
/// key (the AI and the offline sorter use it); only the label is translated.
String localizedCategory(AppLocalizations l, String? name) {
  final canon = categoryByName(name)?.name ?? name ?? '';
  switch (canon.trim().toLowerCase()) {
    case 'tools':
      return l.categoryTools;
    case 'hardware':
      return l.categoryHardware;
    case 'electrical':
      return l.categoryElectrical;
    case 'craft':
      return l.categoryCraft;
    case 'office & paper':
      return l.categoryOfficePaper;
    case 'kitchen':
      return l.categoryKitchen;
    case 'food & pantry':
      return l.categoryFoodPantry;
    case 'clothing':
      return l.categoryClothing;
    case 'linens':
      return l.categoryLinens;
    case 'holiday & decor':
      return l.categoryHolidayDecor;
    case 'toys & games':
      return l.categoryToysGames;
    case 'sports & outdoor':
      return l.categorySportsOutdoor;
    case 'garden':
      return l.categoryGarden;
    case 'cleaning':
      return l.categoryCleaning;
    case 'automotive':
      return l.categoryAutomotive;
    case 'health & personal':
      return l.categoryHealthPersonal;
    case 'paint & finishing':
      return l.categoryPaintFinishing;
    case 'general':
      return l.categoryGeneral;
  }
  return name ?? '';
}
