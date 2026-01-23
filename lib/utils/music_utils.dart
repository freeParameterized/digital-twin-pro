import 'dart:math';

class MusicUtils {
  // Standard guitar tuning (EADGBE from low to high)
  static const List<String> guitarStrings = ['E', 'A', 'D', 'G', 'B', 'E'];
  static const List<int> guitarStringOctaves = [2, 2, 3, 3, 3, 4];
  
  // Chromatic scale
  static const List<String> chromaticNotes = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'
  ];
  
  // Calculate note at a specific fret on a string
  static String getNoteAtFret(int stringIndex, int fret) {
    final openNote = guitarStrings[stringIndex];
    final openIndex = chromaticNotes.indexOf(openNote);
    final noteIndex = (openIndex + fret) % 12;
    return chromaticNotes[noteIndex];
  }
  
  // Calculate octave at a specific fret
  static int getOctaveAtFret(int stringIndex, int fret) {
    final baseOctave = guitarStringOctaves[stringIndex];
    final openNote = guitarStrings[stringIndex];
    final openIndex = chromaticNotes.indexOf(openNote);
    final totalSemitones = openIndex + fret;
    return baseOctave + (totalSemitones ~/ 12);
  }
  
  // Get full note name (e.g., "C4")
  static String getFullNoteName(int stringIndex, int fret) {
    final note = getNoteAtFret(stringIndex, fret);
    final octave = getOctaveAtFret(stringIndex, fret);
    return '$note$octave';
  }
  
  // Convert note name to MIDI number (C4 = 60)
  static int noteToMidi(String noteName, int octave) {
    final noteIndex = chromaticNotes.indexOf(noteName);
    return 12 + (octave * 12) + noteIndex;
  }
  
  // Convert MIDI number to note name and octave
  static Map<String, dynamic> midiToNote(int midi) {
    final noteIndex = (midi - 12) % 12;
    final octave = ((midi - 12) ~/ 12);
    return {
      'note': chromaticNotes[noteIndex],
      'octave': octave,
    };
  }
  
  // Calculate staff Y position for a note with pixel-perfect alignment
  // Staff has 5 lines with 4 spaces between them
  // Standard treble clef staff positions (from bottom to top):
  // C4 (middle C): Ledger line below staff
  // D4: Space below staff (between ledger and bottom line)
  // E4: Bottom line (line 1) - exactly at staffTop
  // F4: First space - centered between line 1 and line 2
  // G4: Second line (line 2) - at staffTop + lineSpacing
  // A4: Second space - centered between line 2 and line 3
  // B4: Third line (line 3, middle) - at staffTop + 2*lineSpacing
  // C5: Third space - centered between line 3 and line 4
  // D5: Fourth line (line 4) - at staffTop + 3*lineSpacing
  // E5: Fourth space - centered between line 4 and line 5
  // F5: Top line (line 5) - at staffTop + 4*lineSpacing
  static double noteToStaffY(String noteName, int octave, double staffHeight, double staffTop) {
    // Calculate line spacing (distance between adjacent lines)
    // 5 lines create 4 intervals, so lineSpacing = staffHeight / 4
    final double lineSpacing = staffHeight / 4.0;
    
    // Calculate semitones from C4 (middle C)
    final midi = noteToMidi(noteName, octave);
    final c4Midi = noteToMidi('C', 4);
    final semitonesFromC4 = midi - c4Midi;
    
    // C4 is on a ledger line below the staff
    // The ledger line is exactly at staffTop - (lineSpacing / 2)
    // Each semitone moves up by exactly (lineSpacing / 2) pixels
    // This ensures perfect alignment:
    // - Line notes (E4, G4, B4, D5, F5) have their center exactly on the line
    // - Space notes (F4, A4, C5, E5) have their center exactly between lines
    
    // C4 ledger line position
    final double c4Y = staffTop - (lineSpacing / 2.0);
    
    // Each semitone = lineSpacing / 2 (half a space)
    // Moving up in pitch means moving down in Y coordinates
    final double yPosition = c4Y - (semitonesFromC4 * (lineSpacing / 2.0));
    
    return yPosition;
  }
  
  // Get staff line/space info for a note
  static Map<String, dynamic> getStaffPosition(String noteName, int octave) {
    final midi = noteToMidi(noteName, octave);
    final c4Midi = noteToMidi('C', 4);
    final semitonesFromC4 = midi - c4Midi;
    
    // C4 is ledger line -2 (below staff)
    // E4 (bottom line) is position 0
    final position = semitonesFromC4 + 2;
    final isLine = position % 2 == 0;
    final lineIndex = position ~/ 2;
    
    return {
      'position': position,
      'isLine': isLine,
      'lineIndex': lineIndex,
    };
  }
  
  // Verify note position for debugging
  // Returns expected Y position and whether it's on a line or space
  static Map<String, dynamic> verifyNotePosition(
    String noteName,
    int octave,
    double staffHeight,
    double staffTop,
  ) {
    final yPosition = noteToStaffY(noteName, octave, staffHeight, staffTop);
    final staffInfo = getStaffPosition(noteName, octave);
    final lineSpacing = staffHeight / 4.0;
    
    // Calculate expected position based on line/space
    double expectedY;
    if (staffInfo['isLine'] as bool) {
      // Line note: center should be exactly on the line
      final lineIndex = staffInfo['lineIndex'] as int;
      if (lineIndex == -1) {
        // Ledger line below (C4)
        expectedY = staffTop - (lineSpacing / 2.0);
      } else if (lineIndex >= 0 && lineIndex <= 4) {
        // Staff lines (E4, G4, B4, D5, F5)
        expectedY = staffTop + (lineIndex * lineSpacing);
      } else {
        // Ledger lines above
        expectedY = staffTop + (4 * lineSpacing) + ((lineIndex - 4) * lineSpacing);
      }
    } else {
      // Space note: center should be exactly between two lines
      final position = staffInfo['position'] as int;
      if (position < 0) {
        // Space below staff (D4)
        expectedY = staffTop - (lineSpacing / 4.0);
      } else {
        // Staff spaces (F4, A4, C5, E5)
        final spaceIndex = position ~/ 2;
        expectedY = staffTop + ((spaceIndex - 0.5) * lineSpacing);
      }
    }
    
    return {
      'calculatedY': yPosition,
      'expectedY': expectedY,
      'difference': (yPosition - expectedY).abs(),
      'isLine': staffInfo['isLine'],
      'note': '$noteName$octave',
    };
  }
  
  // Get frequency from MIDI note
  static double midiToFrequency(int midi) {
    // A4 (MIDI 69) = 440 Hz
    return 440.0 * pow(2, (midi - 69) / 12);
  }
}

