import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/inventory_state.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  final AudioPlayer _player = AudioPlayer();

  /// Play a short 'snack' sound if audio is enabled
  Future<void> playSnack(InventoryState state) async {
    if (!state.enableAudio) return;
    
    try {
      // Use a system sound or a short synthesized click
      await _player.play(AssetSource('sounds/click.mp3'), volume: 0.5);
    } catch (e) {
      // Fallback: system click
      SystemSound.play(SystemSoundType.click);
    }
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
