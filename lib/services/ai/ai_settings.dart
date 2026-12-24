import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/build_flags.dart';
import '../../config/env_loader.dart';
import '../../l10n/l10n.dart';

/// Which AI service reads bin photos and plans sorting. Each one runs on the
/// person's own API key for that provider.
enum AiProvider { claude, gemini, grok, off }

/// A Claude model the user can pick in Settings.
class ClaudeModelOption {
  final String id;
  final String label;
  final String noteEn;
  const ClaudeModelOption(this.id, this.label, this.noteEn);

  /// One-line note in the app's language.
  String get note {
    final l = l10nNow;
    switch (id) {
      case 'claude-sonnet-5-5':
        return l.aiModelNoteSonnet;
      case 'claude-opus-5-5':
        return l.aiModelNoteOpus;
      case 'claude-haiku-5-5':
        return l.aiModelNoteHaiku;
    }
    return noteEn;
  }
}

const List<ClaudeModelOption> kClaudeModels = [
  ClaudeModelOption('claude-sonnet-5-5', 'Sonnet 5.5', 'Default. Strong vision, about half the cost of Opus.'),
  ClaudeModelOption('claude-opus-5-5', 'Opus 5.5', 'Best recognition on cluttered bins. Slower, costs more.'),
  ClaudeModelOption('claude-haiku-5-5', 'Haiku 5.5', 'Cheapest and fastest. Weaker on cluttered bins.'),
];

const String kDefaultClaudeModel = 'claude-sonnet-5-5';

/// Grok model that reads photos and lists (xAI Responses API).
const String kDefaultGrokModel = 'grok-4.7';

/// Small key/value interface so tests can swap the device keystore for memory.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Android Keystore / iOS Keychain backed storage.
class DeviceSecretStore implements SecretStore {
  final FlutterSecureStorage _storage;
  DeviceSecretStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Result of reading a key QR code or pasted text.
class AiKeyPayload {
  final AiProvider provider;
  final String key;
  final String? model;
  const AiKeyPayload(this.provider, this.key, {this.model});

  /// Accepts every form a person might paste or scan:
  /// - a bare Claude key (`sk-ant-...`), Gemini key (`AIza...`) or Grok key (`xai-...`)
  /// - `dtp-ai:1:<claude|gemini|grok>:<key>[:<model>]`
  /// - JSON `{"dtp":"ai","provider":"claude","key":"...","model":"..."}`
  /// Returns null when the text is not a recognisable key.
  static AiKeyPayload? parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;

    if (text.startsWith('{')) {
      try {
        final obj = jsonDecode(text);
        if (obj is Map) {
          final key = (obj['key'] ?? '').toString().trim();
          final provider = _providerFrom((obj['provider'] ?? '').toString(), key);
          final model = obj['model']?.toString();
          if (provider != null && _plausibleKey(provider, key)) {
            return AiKeyPayload(provider, key, model: _validModel(provider, model));
          }
        }
      } catch (_) {}
      return null;
    }

    if (text.toLowerCase().startsWith('dtp-ai:')) {
      final parts = text.split(':');
      // dtp-ai : version : provider : key [: model]
      if (parts.length < 4) return null;
      final provider = _providerFrom(parts[2], parts[3]);
      final key = parts[3].trim();
      final model = parts.length > 4 ? parts.sublist(4).join(':').trim() : null;
      if (provider == null || !_plausibleKey(provider, key)) return null;
      return AiKeyPayload(provider, key, model: _validModel(provider, model));
    }

    if (_plausibleKey(AiProvider.claude, text)) return AiKeyPayload(AiProvider.claude, text);
    if (_plausibleKey(AiProvider.gemini, text)) return AiKeyPayload(AiProvider.gemini, text);
    if (_plausibleKey(AiProvider.grok, text)) return AiKeyPayload(AiProvider.grok, text);
    return null;
  }

  static AiProvider? _providerFrom(String name, String key) {
    switch (name.trim().toLowerCase()) {
      case 'claude':
      case 'anthropic':
        return AiProvider.claude;
      case 'gemini':
      case 'google':
        return AiProvider.gemini;
      case 'grok':
      case 'xai':
        return AiProvider.grok;
    }
    if (key.startsWith('sk-ant-')) return AiProvider.claude;
    if (key.startsWith('AIza')) return AiProvider.gemini;
    if (key.startsWith('xai-')) return AiProvider.grok;
    return null;
  }

  static bool _plausibleKey(AiProvider provider, String key) {
    if (key.contains(RegExp(r'\s'))) return false;
    switch (provider) {
      case AiProvider.claude:
        return key.startsWith('sk-ant-') && key.length >= 24;
      case AiProvider.gemini:
        return key.startsWith('AIza') && key.length >= 30;
      case AiProvider.grok:
        return key.startsWith('xai-') && key.length >= 24;
      case AiProvider.off:
        return false;
    }
  }

  static String? _validModel(AiProvider provider, String? model) {
    if (model == null || model.isEmpty) return null;
    if (provider == AiProvider.claude && kClaudeModels.any((m) => m.id == model)) return model;
    if (provider == AiProvider.gemini && model.startsWith('gemini-')) return model;
    if (provider == AiProvider.grok && RegExp(r'^grok-[\w.\-]+$').hasMatch(model)) return model;
    return null;
  }
}

/// Holds the AI choice and keys. Keys live in the device keystore, never in prefs,
/// never in logs, and never in project files. The web demo keeps a key only
/// in memory, for the open tab.
class AiSettings extends ChangeNotifier {
  AiSettings({SecretStore? secrets}) : _secrets = secrets ?? (kIsWeb ? MemorySecretStore() : DeviceSecretStore());

  static AiSettings instance = AiSettings();

  static const _kProvider = 'ai.provider';
  static const _kClaudeModel = 'ai.claude.model';
  static const _kClaudeKey = 'ai.claude.key';
  static const _kGeminiKey = 'ai.gemini.key';
  static const _kGrokKey = 'ai.grok.key';
  static const _kGrokModel = 'ai.grok.model';

  final SecretStore _secrets;
  AiProvider _provider = AiProvider.claude;
  String _claudeModel = kDefaultClaudeModel;
  String _claudeKey = '';
  String _geminiKey = '';
  String _grokKey = '';
  String _grokModel = kDefaultGrokModel;
  bool _loaded = false;

  bool get hasGrokKey => _grokKey.isNotEmpty;
  String get grokModel => _grokModel;

  /// Key for API calls. Not for display.
  String get grokKey => _grokKey;

  /// With no saved choice: Claude, except that a store build which ships its
  /// own Gemini key keeps using it.
  static AiProvider _defaultProvider() =>
      (!kHomeBuild && readSecret('GEMINI_API_KEY').isNotEmpty) ? AiProvider.gemini : AiProvider.claude;

  /// True when the selected provider runs on a key this person added on this
  /// device, not on one compiled into the build.
  bool get usesOwnKey {
    switch (_provider) {
      case AiProvider.claude:
        return hasClaudeKey;
      case AiProvider.gemini:
        return _geminiKey.isNotEmpty;
      case AiProvider.grok:
        return hasGrokKey;
      case AiProvider.off:
        return false;
    }
  }

  bool get isLoaded => _loaded;
  AiProvider get provider => _provider;
  String get claudeModel => _claudeModel;
  bool get hasClaudeKey => _claudeKey.isNotEmpty;
  bool get hasGeminiKey => effectiveGeminiKey.isNotEmpty;

  /// Key for API calls. Not for display.
  String get claudeKey => _claudeKey;

  /// Gemini key from the keystore first, then the build-time/.env key.
  String get effectiveGeminiKey => _geminiKey.isNotEmpty ? _geminiKey : readSecret('GEMINI_API_KEY');

  /// The provider that will actually run, or null when no usable key exists.
  AiProvider? get activeProvider {
    switch (_provider) {
      case AiProvider.claude:
        return hasClaudeKey ? AiProvider.claude : null;
      case AiProvider.gemini:
        return hasGeminiKey ? AiProvider.gemini : null;
      case AiProvider.grok:
        return hasGrokKey ? AiProvider.grok : null;
      case AiProvider.off:
        return null;
    }
  }

  bool get isReady => activeProvider != null;

  String get statusLine {
    switch (_provider) {
      case AiProvider.off:
        return l10nNow.aiStatusOff;
      case AiProvider.claude:
        final model = kClaudeModels.firstWhere((m) => m.id == _claudeModel, orElse: () => kClaudeModels.first);
        return hasClaudeKey ? l10nNow.aiStatusClaudeReady(model.label, maskKey(_claudeKey)) : l10nNow.aiStatusClaudeNoKey;
      case AiProvider.gemini:
        return hasGeminiKey ? l10nNow.aiStatusGeminiReady(maskKey(effectiveGeminiKey)) : l10nNow.aiStatusGeminiNoKey;
      case AiProvider.grok:
        return hasGrokKey ? l10nNow.aiStatusGrokReady(maskKey(_grokKey)) : l10nNow.aiStatusGrokNoKey;
    }
  }

  static String maskKey(String key) {
    if (key.length <= 10) return '••••';
    return '${key.substring(0, 7)}…${key.substring(key.length - 4)}';
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = prefs.getString(_kProvider);
      _provider = AiProvider.values.firstWhere((e) => e.name == p, orElse: _defaultProvider);
      final m = prefs.getString(_kClaudeModel);
      _claudeModel = kClaudeModels.any((x) => x.id == m) ? m! : kDefaultClaudeModel;
      final g = prefs.getString(_kGrokModel);
      _grokModel = (g != null && g.startsWith('grok-')) ? g : kDefaultGrokModel;
    } catch (e) {
      debugPrint('AiSettings prefs load failed: $e');
    }
    try {
      _claudeKey = (await _secrets.read(_kClaudeKey)) ?? '';
      _geminiKey = (await _secrets.read(_kGeminiKey)) ?? '';
      _grokKey = (await _secrets.read(_kGrokKey)) ?? '';
    } catch (e) {
      debugPrint('AiSettings keystore read failed: ${e.runtimeType}');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setProvider(AiProvider p) async {
    _provider = p;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProvider, p.name);
    notifyListeners();
  }

  Future<void> setClaudeModel(String id) async {
    if (!kClaudeModels.any((m) => m.id == id)) return;
    _claudeModel = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kClaudeModel, id);
    notifyListeners();
  }

  Future<void> setGrokModel(String id) async {
    if (!id.startsWith('grok-')) return;
    _grokModel = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGrokModel, id);
    notifyListeners();
  }

  /// Stores a key from a QR scan or paste and switches to that provider.
  Future<void> applyPayload(AiKeyPayload payload) async {
    switch (payload.provider) {
      case AiProvider.claude:
        _claudeKey = payload.key;
        await _secrets.write(_kClaudeKey, payload.key);
        if (payload.model != null) await setClaudeModel(payload.model!);
        break;
      case AiProvider.gemini:
        _geminiKey = payload.key;
        await _secrets.write(_kGeminiKey, payload.key);
        break;
      case AiProvider.grok:
        _grokKey = payload.key;
        await _secrets.write(_kGrokKey, payload.key);
        if (payload.model != null) await setGrokModel(payload.model!);
        break;
      case AiProvider.off:
        return;
    }
    await setProvider(payload.provider);
  }

  Future<void> forgetKey(AiProvider p) async {
    if (p == AiProvider.claude) {
      _claudeKey = '';
      await _secrets.delete(_kClaudeKey);
    } else if (p == AiProvider.gemini) {
      _geminiKey = '';
      await _secrets.delete(_kGeminiKey);
    } else if (p == AiProvider.grok) {
      _grokKey = '';
      await _secrets.delete(_kGrokKey);
    }
    notifyListeners();
  }
}
