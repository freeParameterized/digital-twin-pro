import 'dart:math';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/inventory_state.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  final AudioPlayer _player = AudioPlayer();
  static final Random _rng = Random();

  /// Volume for impact sounds (louder for realism)
  static const double _impactVolume = 0.85;
  /// Tote dock (floor parking) sound - 3x louder for satisfying feedback
  static const double _floorDockVolume = 1.0; // 3x base, clamped

  /// Play material-based impact sound if audio is enabled.
  /// - material: 'metal'|'wood'|'plastic' from materialSystem (rack context)
  /// - isFloor: true when box lands on floor -> use floorTexture (concrete/vinyl/carpet)
  /// - When neither specified: generic light impact (selection, etc.)
  Future<void> playImpact(
    InventoryState state, {
    String? material,
    bool isFloor = false,
  }) async {
    if (!state.enableAudio) return;

    String? assetPath;
    if (isFloor) {
      assetPath = _pickRandomFloor(state.floorTexture);
    } else if (material != null) {
      switch (material) {
        case 'metal':
          assetPath = _pickRandom('sounds/impactMetal_medium_', 5);
          if (assetPath == null) assetPath = _pickRandom('sounds/impactMetal_light_', 5);
          break;
        case 'wood':
          assetPath = _pickRandom('sounds/impactWood_heavy_', 5);
          if (assetPath == null) assetPath = _pickRandom('sounds/impactPlank_medium_', 5);
          break;
        case 'plastic':
          assetPath = _pickRandom('sounds/impactGeneric_light_', 5);
          break;
        default:
          assetPath = _pickRandom('sounds/impactGeneric_light_', 5);
      }
    } else {
      assetPath = _pickRandom('sounds/impactGeneric_light_', 5);
    }

    try {
      if (assetPath != null) {
        final vol = isFloor ? _floorDockVolume : _impactVolume;
        await _player.play(AssetSource(assetPath), volume: vol);
      } else {
        SystemSound.play(SystemSoundType.click);
      }
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  /// Floor parking: pick from a large combined pool for variety (different sound most every time).
  String? _pickRandomFloor(String floorTexture) {
    const int variants = 5;
    final List<String> prefixes = switch (floorTexture) {
      'concrete' => [
        'sounds/footstep_concrete_',
        'sounds/impactPunch_medium_',
        'sounds/impactPunch_heavy_',
        'sounds/impactWood_medium_',
        'sounds/impactGeneric_light_',
        'sounds/impactPlate_medium_',
      ],
      'vinyl' => [
        'sounds/impactPunch_medium_',
        'sounds/impactPunch_heavy_',
        'sounds/impactPlate_medium_',
        'sounds/impactPlate_heavy_',
        'sounds/impactMetal_light_',
        'sounds/impactGeneric_light_',
      ],
      'void' || 'black' => [
        'sounds/footstep_carpet_',
        'sounds/impactSoft_medium_',
        'sounds/impactSoft_heavy_',
        'sounds/impactGeneric_light_',
        'sounds/impactWood_light_',
      ],
      _ => [
        'sounds/footstep_concrete_',
        'sounds/impactPunch_medium_',
        'sounds/impactWood_medium_',
        'sounds/impactGeneric_light_',
      ],
    };
    final prefix = prefixes[_rng.nextInt(prefixes.length)];
    return _pickRandom(prefix, variants);
  }

  String? _pickRandom(String prefix, int count) {
    final i = _rng.nextInt(count);
    final suffix = i.toString().padLeft(3, '0');
    return '${prefix}$suffix.ogg';
  }

  /// Loud glass/crisp impact for topple landing (AI Organizer remove steps).
  /// Uses impactPlate at full volume for satisfying feedback.
  Future<void> playGlassImpact(InventoryState state) async {
    if (!state.enableAudio) return;
    final assetPath = _pickRandom('sounds/impactPlate_medium_', 5) ??
        _pickRandom('sounds/impactPlate_heavy_', 5) ??
        _pickRandom('sounds/impactMetal_medium_', 5);
    try {
      if (assetPath != null) {
        await _player.play(AssetSource(assetPath), volume: 1.0);
      } else {
        SystemSound.play(SystemSoundType.click);
      }
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  /// @deprecated Use playImpact instead. Kept for compatibility.
  Future<void> playSnack(InventoryState state) async {
    await playImpact(state);
  }

  /// Trigger a haptic vibration if enabled
  void triggerVibration(InventoryState state, {HapticFeedbackType type = HapticFeedbackType.medium}) {
    if (!state.enableVibration) return;

    switch (type) {
      case HapticFeedbackType.light:
        HapticFeedback.lightImpact();
        break;
      case HapticFeedbackType.medium:
        HapticFeedback.mediumImpact();
        break;
      case HapticFeedbackType.heavy:
        HapticFeedback.heavyImpact();
        break;
      case HapticFeedbackType.selection:
        HapticFeedback.selectionClick();
        break;
    }
  }
}

enum HapticFeedbackType { light, medium, heavy, selection }
