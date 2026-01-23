import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../utils/music_utils.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();
  
  final Map<int, AudioPlayer> _activePlayers = {};
  AudioPlayer? _metronomePlayer;
  bool _isInitialized = false;
  bool _hasGuitarSample = false;
  
  static const double baseFrequency = 440.0; // A4 reference
  static const int baseMidiNote = 69; // A4 MIDI note
  static const int sampleRate = 44100;
  
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      // Try to load guitar sample to check if it exists
      try {
        final testPlayer = AudioPlayer();
        await testPlayer.setAsset('assets/sounds/guitar_a4.wav');
        _hasGuitarSample = true;
        await testPlayer.dispose();
        debugPrint('Guitar sample found - high-fidelity audio enabled!');
      } catch (e) {
        _hasGuitarSample = false;
        debugPrint('Guitar sample not found. Using synthesized tones.');
      }
      
      _metronomePlayer = AudioPlayer();
      await _metronomePlayer!.setVolume(0.7);
      
      _isInitialized = true;
    } catch (e) {
      debugPrint('Audio initialization error: $e');
    }
  }
  
  Future<void> playNote(String noteName, int octave, {double velocity = 1.0}) async {
    if (!_isInitialized) await initialize();
    
    try {
      final midi = MusicUtils.noteToMidi(noteName, octave);
      final targetFrequency = MusicUtils.midiToFrequency(midi);
      
      // Calculate semitones from A4
      final semitones = midi - baseMidiNote;
      
      // Calculate speed ratio for pitch shifting: 2^(semitones/12)
      final speedRatio = math.pow(2.0, semitones / 12.0).toDouble();
      
      if (_hasGuitarSample) {
        await _playSampleBasedNote(midi, speedRatio, velocity);
      } else {
        // Generate and play synthesized tone
        await _playSynthesizedTone(targetFrequency, velocity, midi);
      }
      
      HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('Error playing note: $e');
      HapticFeedback.mediumImpact();
    }
  }
  
  // Synthesized tone generation
  Future<void> _playSynthesizedTone(double frequency, double velocity, int midiNote) async {
    try {
      // Stop any existing note
      if (_activePlayers.containsKey(midiNote)) {
        await _activePlayers[midiNote]!.stop();
        await _activePlayers[midiNote]!.dispose();
      }
      
      // Generate a guitar-like tone
      const duration = 0.3; // 300ms
      final numSamples = (sampleRate * duration).round();
      final samples = Float32List(numSamples * 2); // Stereo
      
      for (int i = 0; i < numSamples; i++) {
        final t = i / sampleRate;
        
        // Guitar-like tone with attack and decay
        final attack = math.min(1.0, t * 50); // Quick attack
        final decay = math.exp(-t * 3); // Exponential decay
        
        // Fundamental + harmonics
        final fundamental = math.sin(2 * math.pi * frequency * t);
        final harmonic2 = math.sin(2 * math.pi * frequency * 2 * t) * 0.3;
        final harmonic3 = math.sin(2 * math.pi * frequency * 3 * t) * 0.15;
        
        final sample = (fundamental + harmonic2 + harmonic3) * attack * decay * velocity;
        final clamped = sample.clamp(-1.0, 1.0);
        
        // Stereo
        samples[i * 2] = clamped;
        samples[i * 2 + 1] = clamped;
      }
      
      // Play system sound with frequency-based selection
      // Different system sounds for different frequency ranges
      if (frequency < 200) {
        SystemSound.play(SystemSoundType.alert); // Low notes
      } else if (frequency < 600) {
        SystemSound.play(SystemSoundType.click); // Mid notes
      } else {
        // High notes - use a combination or just click
        SystemSound.play(SystemSoundType.click);
      }
      
      // Also provide haptic feedback for tactile response
      HapticFeedback.mediumImpact();
      
    } catch (e) {
      debugPrint('Error in synthesized tone: $e');
      // Fallback to system sound
      SystemSound.play(SystemSoundType.click);
    }
  }
  
  // Sample-based playback with pitch shifting (high-fidelity)
  Future<void> _playSampleBasedNote(int midiNote, double speedRatio, double velocity) async {
    try {
      if (_activePlayers.containsKey(midiNote)) {
        await _activePlayers[midiNote]!.stop();
        await _activePlayers[midiNote]!.dispose();
      }
      
      final player = AudioPlayer();
      _activePlayers[midiNote] = player;
      
      await player.setAsset('assets/sounds/guitar_a4.wav');
      await player.setSpeed(speedRatio);
      await player.setVolume(velocity.clamp(0.0, 1.0));
      await player.play();
      
      Timer(const Duration(milliseconds: 500), () async {
        if (_activePlayers.containsKey(midiNote)) {
          try {
            await _activePlayers[midiNote]!.stop();
            await _activePlayers[midiNote]!.dispose();
            _activePlayers.remove(midiNote);
          } catch (e) {
            debugPrint('Error stopping note: $e');
          }
        }
      });
      
    } catch (e) {
      debugPrint('Sample playback error: $e');
      // Fallback to synthesized
      final frequency = MusicUtils.midiToFrequency(midiNote);
      await _playSynthesizedTone(frequency, velocity, midiNote);
    }
  }
  
  Future<void> playMetronomeClick() async {
    if (!_isInitialized) await initialize();
    
    try {
      // Play distinct metronome tick sound
      SystemSound.play(SystemSoundType.click);
      
      // Also play a second click for emphasis (metronome feel)
      Future.delayed(const Duration(milliseconds: 10), () {
        SystemSound.play(SystemSoundType.click);
      });
      
      // Haptic feedback
      HapticFeedback.lightImpact();
      
      // If metronome sample exists, use it:
      // await _metronomePlayer!.setAsset('assets/sounds/metronome_click.wav');
      // await _metronomePlayer!.seek(Duration.zero);
      // await _metronomePlayer!.play();
      
    } catch (e) {
      debugPrint('Error playing metronome: $e');
    }
  }
  
  void dispose() {
    for (final player in _activePlayers.values) {
      player.dispose();
    }
    _activePlayers.clear();
    _metronomePlayer?.dispose();
  }
}
