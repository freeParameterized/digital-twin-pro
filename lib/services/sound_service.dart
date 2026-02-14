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
      switch (state.floorTexture) {
        case 'concrete':
          assetPath = _pickRandom('sounds/footstep_concrete_', 5);
          break;
        case 'vinyl':
          assetPath = _pickRandom('sounds/impactPunch_medium_', 5);
          if (assetPath == null) assetPath = _pickRandom('sounds/impactPunch_heavy_', 5);
          break;
        case 'void':
        case 'black':
          // Black/carpet -> soft
          assetPath = _pickRandom('sounds/footstep_carpet_', 5);
          if (assetPath == null) assetPath = _pickRandom('sounds/impactSoft_medium_', 5);
          break;
        default:
          assetPath = _pickRandom('sounds/footstep_concrete_', 5);
      }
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
        await _player.play(AssetSource(assetPath), volume: 0.5);
      } else {
        SystemSound.play(SystemSoundType.click);
      }
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  String? _pickRandom(String prefix, int count) {
    final i = _rng.nextInt(count);
    final suffix = i.toString().padLeft(3, '0');
    return '${prefix}$suffix.ogg';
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
