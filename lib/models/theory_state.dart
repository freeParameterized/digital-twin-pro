import 'package:flutter/material.dart';
import 'dart:collection';

enum ScaleMode {
  major,
  dorian,
  phrygian,
  lydian,
  mixolydian,
  aeolian,
  locrian,
}

enum NoteDuration {
  whole,
  half,
  quarter,
  eighth,
  sixteenth,
  triplet,
}

class PressedNote {
  final String note; // e.g., "C4"
  final Offset position;
  final DateTime pressTime;
  final DateTime? releaseTime;
  final double intensity; // 0.0 to 1.0
  
  PressedNote({
    required this.note,
    required this.position,
    required this.pressTime,
    this.releaseTime,
    this.intensity = 1.0,
  });
  
  Duration get holdDuration {
    final end = releaseTime ?? DateTime.now();
    return end.difference(pressTime);
  }
  
  bool get isReleased => releaseTime != null;
}

class TheoryState extends ChangeNotifier {
  // Scale/Mode
  ScaleMode _currentMode = ScaleMode.major;
  String _rootNote = 'C';
  
  // Time signature
  int _beatsPerMeasure = 4;
  int _beatValue = 4;
  
  // Duration (for display, but actual duration comes from tap length)
  NoteDuration _selectedDuration = NoteDuration.quarter;
  NoteDuration? _detectedDuration; // Currently detected duration from hold time
  
  // Current pressed notes (can have multiple for triplets)
  final List<PressedNote> _activeNotes = [];
  final Queue<DateTime> _tapTimestamps = Queue<DateTime>();
  static const int maxTapHistory = 16;
  
  // BPM detection
  double _detectedBPM = 120.0;
  bool _metronomeEnabled = false;
  
  // Triplet detection
  List<PressedNote>? _currentTriplet;
  
  // Layout
  bool _isPortrait = true;
  
  // Theme
  bool _isDarkMode = false;
  
  // Panel minimization
  bool _controlsMinimized = false;
  bool _staffMinimized = false;
  
  // Octave tracking for transitions
  int? _lastOctave;
  int? _currentOctave;
  bool _octaveTransitioning = false;
  
  // Fretboard wood type
  String _fretboardWood = 'maple'; // 'maple', 'rosewood', 'ebony'
  
  // Getters
  ScaleMode get currentMode => _currentMode;
  String get rootNote => _rootNote;
  int get beatsPerMeasure => _beatsPerMeasure;
  int get beatValue => _beatValue;
  NoteDuration get selectedDuration => _selectedDuration;
  NoteDuration? get detectedDuration => _detectedDuration;
  List<PressedNote> get activeNotes => List.unmodifiable(_activeNotes);
  double get detectedBPM => _detectedBPM;
  bool get metronomeEnabled => _metronomeEnabled;
  List<PressedNote>? get currentTriplet => _currentTriplet;
  bool get isPortrait => _isPortrait;
  bool get isDarkMode => _isDarkMode;
  bool get controlsMinimized => _controlsMinimized;
  bool get staffMinimized => _staffMinimized;
  int? get lastOctave => _lastOctave;
  int? get currentOctave => _currentOctave;
  bool get octaveTransitioning => _octaveTransitioning;
  String get fretboardWood => _fretboardWood;
  
  // Setters
  void setMode(ScaleMode mode) {
    _currentMode = mode;
    notifyListeners();
  }
  
  void setRootNote(String note) {
    _rootNote = note;
    notifyListeners();
  }
  
  void setTimeSignature(int beats, int value) {
    _beatsPerMeasure = beats;
    _beatValue = value;
    notifyListeners();
  }
  
  void setDuration(NoteDuration duration) {
    _selectedDuration = duration;
    notifyListeners();
  }
  
  void pressNote(String note, Offset position, {double intensity = 1.0}) {
    final now = DateTime.now();
    final pressedNote = PressedNote(
      note: note,
      position: position,
      pressTime: now,
      intensity: intensity,
    );
    
    _activeNotes.add(pressedNote);
    _tapTimestamps.add(now);
    
    // Keep only recent taps
    while (_tapTimestamps.length > maxTapHistory) {
      _tapTimestamps.removeFirst();
    }
    
    // Update BPM
    _updateBPM();
    
    // Check for triplet
    _checkTriplet();
    
    notifyListeners();
  }
  
  void releaseNote(String note) {
    final now = DateTime.now();
    final noteIndex = _activeNotes.indexWhere((n) => n.note == note && !n.isReleased);
    
    if (noteIndex != -1) {
      final pressedNote = _activeNotes[noteIndex];
      final holdDuration = now.difference(pressedNote.pressTime);
      
      // Smart duration detection based on press time
      final detected = _detectDurationFromPressTime(holdDuration);
      _selectedDuration = detected;
      _detectedDuration = null; // Clear when note is released
      
      _activeNotes[noteIndex] = PressedNote(
        note: pressedNote.note,
        position: pressedNote.position,
        pressTime: pressedNote.pressTime,
        releaseTime: now,
        intensity: pressedNote.intensity,
      );
      
      // Schedule fade-out after linger period
      _scheduleFadeOut(noteIndex);
    }
    
    notifyListeners();
  }
  
  NoteDuration _detectDurationFromPressTime(Duration holdDuration) {
    // Calculate beat duration based on BPM
    final beatDurationMs = (60000 / _detectedBPM);
    
    // Map hold duration to note duration
    // Whole note: 4 beats
    // Half note: 2 beats
    // Quarter note: 1 beat
    // Eighth note: 0.5 beats
    // Sixteenth note: 0.25 beats
    
    final holdMs = holdDuration.inMilliseconds;
    
    if (holdMs >= beatDurationMs * 3.5) {
      return NoteDuration.whole;
    } else if (holdMs >= beatDurationMs * 1.75) {
      return NoteDuration.half;
    } else if (holdMs >= beatDurationMs * 0.75) {
      return NoteDuration.quarter;
    } else if (holdMs >= beatDurationMs * 0.35) {
      return NoteDuration.eighth;
    } else {
      return NoteDuration.sixteenth;
    }
  }
  
  // Update detected duration in real-time for active notes
  void updateDetectedDuration() {
    final now = DateTime.now();
    NoteDuration? newDetectedDuration;
    
    // Check all active (not released) notes
    for (final note in _activeNotes) {
      if (!note.isReleased) {
        final holdDuration = now.difference(note.pressTime);
        final detected = _detectDurationFromPressTime(holdDuration);
        newDetectedDuration = detected;
        break; // Use first active note's duration
      }
    }
    
    if (_detectedDuration != newDetectedDuration) {
      _detectedDuration = newDetectedDuration;
      notifyListeners();
    }
  }
  
  void _scheduleFadeOut(int noteIndex) {
    // Notes linger for 1-3 seconds based on hold duration
    // Then fade over 600ms - handled by widget opacity calculation
    // Notes will be removed when fully faded (opacity < 0.01)
  }
  
  void removeFadedNotes() {
    final now = DateTime.now();
    _activeNotes.removeWhere((note) {
      if (!note.isReleased) return false;
      
      final timeSinceRelease = now.difference(note.releaseTime!);
      final lingerMs = 300 + (note.holdDuration.inMilliseconds * 2).clamp(0, 2700);
      
      if (timeSinceRelease.inMilliseconds > lingerMs) {
        final fadeProgress = (timeSinceRelease.inMilliseconds - lingerMs) / 600.0;
        return fadeProgress >= 1.0; // Fully faded
      }
      return false;
    });
  }
  
  void _updateBPM() {
    if (_tapTimestamps.length < 4) return;
    
    final intervals = <int>[];
    final timestamps = _tapTimestamps.toList();
    
    for (int i = 1; i < timestamps.length; i++) {
      final interval = timestamps[i].difference(timestamps[i - 1]).inMilliseconds;
      if (interval > 0 && interval < 2000) { // Reasonable BPM range (30-1200 BPM)
        intervals.add(interval);
      }
    }
    
    if (intervals.isEmpty) return;
    
    // Calculate average interval
    final avgInterval = intervals.reduce((a, b) => a + b) / intervals.length;
    
    // Convert to BPM (60 seconds / interval in seconds)
    final newBPM = (60000 / avgInterval).clamp(30.0, 300.0);
    
    // Smooth the BPM (weighted average with previous)
    _detectedBPM = (_detectedBPM * 0.7) + (newBPM * 0.3);
    notifyListeners();
  }
  
  void setBPM(double bpm) {
    _detectedBPM = bpm.clamp(30.0, 300.0);
    notifyListeners();
  }
  
  void _checkTriplet() {
    if (_tapTimestamps.length < 3) return;
    
    final timestamps = _tapTimestamps.toList();
    final lastThree = timestamps.sublist(timestamps.length - 3);
    
    // Calculate intervals
    final interval1 = lastThree[1].difference(lastThree[0]).inMilliseconds;
    final interval2 = lastThree[2].difference(lastThree[1]).inMilliseconds;
    
    // Check if intervals are roughly equal (±15% tolerance)
    final avgInterval = (interval1 + interval2) / 2;
    final tolerance = avgInterval * 0.15;
    
    if ((interval1 - interval2).abs() <= tolerance) {
      // Check if they fit within one beat
      final beatDuration = 60000 / _detectedBPM;
      final totalDuration = interval1 + interval2;
      
      if (totalDuration <= beatDuration * 1.2) { // Allow 20% margin
        // Mark last 3 notes as triplet
        final tripletNotes = _activeNotes
            .where((n) => !n.isReleased)
            .take(3)
            .toList();
        
        if (tripletNotes.length == 3) {
          _currentTriplet = tripletNotes;
          notifyListeners();
        }
      }
    } else {
      _currentTriplet = null;
    }
  }
  
  void toggleMetronome() {
    _metronomeEnabled = !_metronomeEnabled;
    notifyListeners();
  }
  
  void toggleOrientation() {
    _isPortrait = !_isPortrait;
    notifyListeners();
  }
  
  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }
  
  void toggleControlsMinimized() {
    _controlsMinimized = !_controlsMinimized;
    notifyListeners();
  }
  
  void toggleStaffMinimized() {
    _staffMinimized = !_staffMinimized;
    notifyListeners();
  }
  
  void setFretboardWood(String wood) {
    _fretboardWood = wood;
    notifyListeners();
  }
  
  void updateOctave(int octave) {
    if (_currentOctave != null && _currentOctave != octave) {
      _lastOctave = _currentOctave;
      _octaveTransitioning = true;
      
      // Reset transition after animation
      Future.delayed(const Duration(milliseconds: 600), () {
        _octaveTransitioning = false;
        notifyListeners();
      });
    }
    _currentOctave = octave;
    notifyListeners();
  }
  
  // Get scale notes for highlighting
  List<String> getScaleNotes() {
    final chromatic = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final rootIndex = chromatic.indexOf(_rootNote);
    
    switch (_currentMode) {
      case ScaleMode.major:
        return [0, 2, 4, 5, 7, 9, 11].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.dorian:
        return [0, 2, 3, 5, 7, 9, 10].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.phrygian:
        return [0, 1, 3, 5, 7, 8, 10].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.lydian:
        return [0, 2, 4, 6, 7, 9, 11].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.mixolydian:
        return [0, 2, 4, 5, 7, 9, 10].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.aeolian:
        return [0, 2, 3, 5, 7, 8, 10].map((i) => chromatic[(rootIndex + i) % 12]).toList();
      case ScaleMode.locrian:
        return [0, 1, 3, 5, 6, 8, 10].map((i) => chromatic[(rootIndex + i) % 12]).toList();
    }
  }
}
