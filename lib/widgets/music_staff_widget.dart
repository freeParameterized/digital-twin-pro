import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/theory_state.dart';
import '../utils/music_utils.dart';

class MusicStaffWidget extends StatefulWidget {
  const MusicStaffWidget({super.key});

  @override
  State<MusicStaffWidget> createState() => _MusicStaffWidgetState();
}

class _MusicStaffWidgetState extends State<MusicStaffWidget>
    with SingleTickerProviderStateMixin {
  Timer? _updateTimer;
  late AnimationController _octaveTransitionController;
  int? _previousOctave;
  int? _currentOctave;
  bool _isTransitioningUp = false;

  @override
  void initState() {
    super.initState();
    _octaveTransitionController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateTimer?.cancel();
    // Update every 50ms for smooth fade animations
    _updateTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) {
        final state = Provider.of<TheoryState>(context, listen: false);
        state.removeFadedNotes();
        
        // Check for octave transitions
        if (state.currentOctave != null && state.currentOctave != _currentOctave) {
          _previousOctave = _currentOctave;
          _currentOctave = state.currentOctave;
          if (_previousOctave != null) {
            _isTransitioningUp = _currentOctave! > _previousOctave!;
            _octaveTransitionController.forward(from: 0);
          }
        }
        
        setState(() {
          // Trigger rebuild for opacity updates
        });
      }
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _octaveTransitionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<TheoryState>(context);
    
    if (state.staffMinimized) {
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          state.toggleStaffMinimized();
        },
        child: Container(
          color: Colors.white,
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.expand_more,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Show Staff',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: Container(
        color: Colors.white,
        child: Stack(
          children: [
            // Staff background with octave transition effects
            _buildStaffWithTransitions(state),
            // Render all active notes
            ...state.activeNotes.map((note) => _buildNoteWidget(note, state)),
            // Render triplet bracket if active
            if (state.currentTriplet != null && state.currentTriplet!.length == 3)
              _buildTripletBracket(state.currentTriplet!, state),
            // Octave indicator (+8/-8)
            if (state.octaveTransitioning)
              _buildOctaveIndicator(state),
            // Hide button
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.expand_less),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  state.toggleStaffMinimized();
                },
                tooltip: 'Hide Staff',
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildStaffWithTransitions(TheoryState state) {
    return AnimatedBuilder(
      animation: _octaveTransitionController,
      builder: (context, child) {
        return Stack(
          children: [
            // Main staff (always visible)
            CustomPaint(
              painter: StaffPainter(
                beatsPerMeasure: state.beatsPerMeasure,
                beatValue: state.beatValue,
                opacity: 1.0,
              ),
              size: Size.infinite,
            ),
            // Previous octave staff (fading out)
            if (_previousOctave != null && _octaveTransitionController.value > 0)
              Transform.translate(
                offset: Offset(0, _isTransitioningUp ? -_octaveTransitionController.value * 40 : _octaveTransitionController.value * 40),
                child: Opacity(
                  opacity: 1.0 - _octaveTransitionController.value,
                  child: CustomPaint(
                    painter: StaffPainter(
                      beatsPerMeasure: state.beatsPerMeasure,
                      beatValue: state.beatValue,
                      opacity: 0.3,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            // Next octave staff (fading in)
            if (_currentOctave != null && _octaveTransitionController.value > 0)
              Transform.translate(
                offset: Offset(0, _isTransitioningUp ? (1 - _octaveTransitionController.value) * 40 : -(1 - _octaveTransitionController.value) * 40),
                child: Opacity(
                  opacity: _octaveTransitionController.value * 0.3,
                  child: CustomPaint(
                    painter: StaffPainter(
                      beatsPerMeasure: state.beatsPerMeasure,
                      beatValue: state.beatValue,
                      opacity: 0.3,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
  
  Widget _buildOctaveIndicator(TheoryState state) {
    if (!state.octaveTransitioning || _currentOctave == null || _previousOctave == null) {
      return const SizedBox.shrink();
    }
    
    final isUp = _currentOctave! > _previousOctave!;
    final symbol = isUp ? '+8' : '-8';
    
    return AnimatedBuilder(
      animation: _octaveTransitionController,
      builder: (context, child) {
        return Positioned(
          left: 60,
          top: isUp ? 10 : 150,
          child: Opacity(
            opacity: _octaveTransitionController.value < 0.5 
                ? _octaveTransitionController.value * 2 
                : 2 - (_octaveTransitionController.value * 2),
            child: Text(
              symbol,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade700,
                shadows: [
                  Shadow(
                    color: Colors.blue.withValues(alpha: 0.5),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildNoteWidget(dynamic pressedNote, TheoryState state) {
    final noteParts = _parseNote(pressedNote.note);
    if (noteParts == null) return const SizedBox.shrink();
    
    final noteName = noteParts['note'] as String;
    final actualOctave = noteParts['octave'] as int;
    
    // Display range: C4 (middle C) to C5 (one octave up)
    // All notes are normalized to show in this range for teaching
    // The goal is to show which line/space the note falls on, regardless of actual octave
    const displayRangeMin = 4; // C4
    const displayRangeMax = 5; // C5
    
    // Normalize notes to the C4-C5 range while preserving their note name
    // This ensures B is always below C, A is always below B, etc.
    int displayOctave;
    int octaveDiff;
    
    if (actualOctave < displayRangeMin) {
      // Note is below the range - bring it up to octave 4
      displayOctave = displayRangeMin;
      octaveDiff = actualOctave - displayRangeMin; // negative (e.g., -1 for octave 3)
    } else if (actualOctave > displayRangeMax) {
      // Note is above the range - bring it down to octave 5
      // Keep the note name: G6 becomes G5, B6 becomes B5, etc.
      displayOctave = displayRangeMax;
      octaveDiff = actualOctave - displayRangeMax; // positive (e.g., +1 for octave 6)
    } else {
      // Note is within range - show in actual position
      displayOctave = actualOctave;
      octaveDiff = 0;
    }
    
    // Calculate Y position on staff
    const staffHeight = 100.0; // Height for C4 to C5 range
    const staffTop = 20.0;
    final displayYPosition = MusicUtils.noteToStaffY(noteName, displayOctave, staffHeight, staffTop);
    
    // Ensure notes are fully visible - expand clamping range significantly
    final staffBottom = staffTop + staffHeight;
    final clampedY = displayYPosition.clamp(staffTop - 30, staffBottom + 20);
    
    // Show octave indicator if note is outside the display range
    final showOctaveIndicator = octaveDiff != 0;
    
    final noteX = _calculateNoteX(pressedNote, state);
    
    // Calculate opacity based on note state
    double opacity = 1.0;
    if (pressedNote.isReleased) {
      // Fade out after linger period
      final timeSinceRelease = DateTime.now().difference(pressedNote.releaseTime!);
      final lingerMs = 300 + (pressedNote.holdDuration.inMilliseconds * 2).clamp(0, 2700);
      
      if (timeSinceRelease.inMilliseconds > lingerMs) {
        final fadeProgress = (timeSinceRelease.inMilliseconds - lingerMs) / 600.0;
        opacity = (1.0 - fadeProgress).clamp(0.0, 1.0);
      }
    }
    
    // Note head widget is 20x16, with note head centered at (10, 8)
    // We want the note head center to be exactly at clampedY
    // So top = clampedY - 8 (half of widget height)
    final noteHeadCenterY = clampedY;
    final noteHeadTop = noteHeadCenterY - 8.0; // Half of widget height (16/2)
    
    // Check if note has sharp/flat
    final hasAccidental = noteName.length > 1 && (noteName[1] == '#' || noteName[1] == 'b');
    final baseNote = hasAccidental ? noteName[0] : noteName;
    final accidental = hasAccidental ? noteName[1] : '';
    
    return Stack(
      children: [
        Positioned(
          left: noteX,
          top: noteHeadTop,
          child: Opacity(
            opacity: opacity,
            child: _buildNoteHead(state.selectedDuration, state.currentTriplet?.contains(pressedNote) ?? false, noteName: noteName)
                .animate()
                .fadeIn(duration: 100.ms)
                .scale(
                  begin: const Offset(0.8, 0.8),
                  end: const Offset(1.0, 1.0),
                  duration: 150.ms,
                  curve: Curves.easeOut,
                )
                .shimmer(
                  duration: 300.ms,
                  color: Colors.blue.withValues(alpha: 0.3),
                ),
          ),
        ),
        // Show sharp/flat symbol next to note head if present
        if (hasAccidental)
          Positioned(
            left: noteX - 12,
            top: noteHeadTop + 2,
            child: Opacity(
              opacity: opacity,
              child: Text(
                accidental == '#' ? '♯' : '♭',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                  shadows: [
                    Shadow(
                      color: Colors.blue.withValues(alpha: 0.5),
                      blurRadius: 2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        // Octave indicator - always show when in different octave
        if (showOctaveIndicator)
          Positioned(
            left: noteX + 25,
            top: noteHeadTop - 5,
            child: Opacity(
              opacity: opacity,
              child: Text(
                octaveDiff > 0 ? '+${octaveDiff * 8}' : '${octaveDiff * 8}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                  shadows: [
                    Shadow(
                      color: Colors.blue.withValues(alpha: 0.5),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
  
  Widget _buildTripletBracket(List<dynamic> tripletNotes, TheoryState state) {
    if (tripletNotes.length != 3) return const SizedBox.shrink();
    
    // Find the highest and lowest notes for bracket positioning
    final positions = tripletNotes.map((note) {
      final parts = _parseNote(note.note);
      if (parts == null) return 0.0;
      // Use the same staff dimensions and normalization as note display
      const staffHeight = 100.0;
      const staffTop = 20.0;
      const displayRangeMin = 4; // C4
      const displayRangeMax = 5; // C5
      final noteOctave = parts['octave'] as int;
      
      // Normalize to display range (same logic as _buildNoteWidget)
      int displayOctave;
      if (noteOctave < displayRangeMin) {
        displayOctave = displayRangeMin;
      } else if (noteOctave > displayRangeMax) {
        displayOctave = displayRangeMax;
      } else {
        displayOctave = noteOctave;
      }
      
      return MusicUtils.noteToStaffY(
        parts['note'] as String,
        displayOctave,
        staffHeight,
        staffTop,
      );
    }).toList();
    
    final topY = positions.reduce((a, b) => a < b ? a : b) - 20;
    final bottomY = positions.reduce((a, b) => a > b ? a : b) + 20;
    final leftX = 100.0; // Start of notes
    final rightX = 100.0 + 60.0; // End of triplet
    
    return Positioned(
      left: leftX - 10,
      top: topY,
      child: CustomPaint(
        painter: TripletBracketPainter(
          topY: topY,
          bottomY: bottomY,
          leftX: leftX - 10,
          rightX: rightX,
        ),
        size: Size(rightX - leftX + 20, bottomY - topY),
      ),
    );
  }
  
  double _calculateNoteX(dynamic pressedNote, TheoryState state) {
    // Calculate X position based on note order and time signature
    final noteIndex = state.activeNotes.indexOf(pressedNote);
    final baseX = 100.0; // After clef
    final noteSpacing = 40.0;
    
    return baseX + (noteIndex * noteSpacing);
  }
  
  Widget _buildNoteHead(NoteDuration duration, bool isTriplet, {String? noteName}) {
    final isFilled = duration != NoteDuration.whole && duration != NoteDuration.half;
    final hasStem = duration != NoteDuration.whole;
    
    return CustomPaint(
      painter: NotePainter(
        isFilled: isFilled,
        hasStem: hasStem,
        duration: duration,
        isTriplet: isTriplet,
        noteName: noteName, // Pass note name to display sharps/flats
      ),
      size: const Size(20, 16),
    );
  }
  
  Map<String, dynamic>? _parseNote(String note) {
    if (note.length < 2) return null;
    
    final noteName = note.substring(0, note.length - 1);
    final octaveStr = note.substring(note.length - 1);
    final octave = int.tryParse(octaveStr);
    
    if (octave == null) return null;
    
    return {
      'note': noteName,
      'octave': octave,
    };
  }
}

class StaffPainter extends CustomPainter {
  final int beatsPerMeasure;
  final int beatValue;
  final double opacity;
  
  StaffPainter({
    required this.beatsPerMeasure,
    required this.beatValue,
    this.opacity = 1.0,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: opacity)
      ..strokeWidth = 1.5;
    
    // Draw 5 staff lines - standard height for C4 to C5 range
    const staffHeight = 100.0; // Standard height for C4 to C5 range
    const staffTop = 20.0;
    const lineSpacing = staffHeight / 4;
    
    for (int i = 0; i < 5; i++) {
      final y = staffTop + (i * lineSpacing);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
    
    // Draw treble clef using Unicode symbol (𝄞) or sharp emoji
    const clefX = 20.0;
    final clefY = staffTop + (lineSpacing * 2);
    
    // Use treble clef Unicode character or sharp emoji as fallback
    final clefText = TextPainter(
      text: const TextSpan(
        text: '𝄞', // Treble clef Unicode (U+1D11E)
        style: TextStyle(
          color: Colors.black,
          fontSize: 50,
          fontFamily: 'Noto Music', // Fallback fonts will handle if not available
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    clefText.layout();
    
    // Try to paint the treble clef, fallback to sharp if it doesn't render
    try {
      clefText.paint(canvas, Offset(clefX, clefY - lineSpacing * 2));
    } catch (e) {
      // Fallback to sharp emoji
      final sharpText = TextPainter(
        text: TextSpan(
          text: '♯', // Sharp symbol
          style: TextStyle(
            color: Colors.black.withValues(alpha: opacity),
            fontSize: 30,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      sharpText.layout();
      sharpText.paint(canvas, Offset(clefX, clefY - lineSpacing));
    }
    
    // Draw time signature
    final timeSigPaint = TextPainter(
      text: TextSpan(
        text: '$beatsPerMeasure/$beatValue',
        style: TextStyle(
          color: Colors.black.withValues(alpha: opacity),
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    timeSigPaint.layout();
    timeSigPaint.paint(canvas, Offset(clefX + 25, clefY - lineSpacing));
    
    // Draw measure lines
    final measureWidth = size.width / 4; // 4 measures
    for (int i = 1; i < 4; i++) {
      final x = clefX + 60 + (i * measureWidth);
      canvas.drawLine(
        Offset(x, staffTop),
        Offset(x, staffTop + staffHeight),
        paint,
      );
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is StaffPainter) {
      return oldDelegate.beatsPerMeasure != beatsPerMeasure ||
          oldDelegate.beatValue != beatValue ||
          oldDelegate.opacity != opacity;
    }
    return true;
  }
}

class NotePainter extends CustomPainter {
  final bool isFilled;
  final bool hasStem;
  final NoteDuration duration;
  final bool isTriplet;
  final String? noteName; // Note name with sharps/flats for display
  
  NotePainter({
    required this.isFilled,
    required this.hasStem,
    required this.duration,
    required this.isTriplet,
    this.noteName,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue.shade700
      ..style = isFilled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 2;
    
    // Draw note head (ellipse) - perfectly centered in the widget
    // Widget is 20x16, so center is at (10, 8)
    // Note head is 14x10 oval, centered at widget center
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final noteHead = Rect.fromCenter(
      center: center,
      width: 14.0,
      height: 10.0,
    );
    
    canvas.drawOval(noteHead, paint);
    
    // Draw stem
    if (hasStem) {
      final stemPaint = Paint()
        ..color = Colors.blue.shade700
        ..strokeWidth = 2;
      
      final stemTop = center.dy - 20;
      final stemBottom = center.dy;
      canvas.drawLine(
        Offset(size.width / 2 + 7, stemTop),
        Offset(size.width / 2 + 7, stemBottom),
        stemPaint,
      );
      
      // Draw flag for eighth/sixteenth notes
      if (duration == NoteDuration.eighth || duration == NoteDuration.sixteenth) {
        final flagPaint = Paint()
          ..color = Colors.blue.shade700
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        
        final flagPath = Path();
        flagPath.moveTo(size.width / 2 + 7, stemTop);
        flagPath.quadraticBezierTo(
          size.width / 2 + 12,
          stemTop + 5,
          size.width / 2 + 10,
          stemTop + 10,
        );
        canvas.drawPath(flagPath, flagPaint);
      }
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class TripletBracketPainter extends CustomPainter {
  final double topY;
  final double bottomY;
  final double leftX;
  final double rightX;
  
  TripletBracketPainter({
    required this.topY,
    required this.bottomY,
    required this.leftX,
    required this.rightX,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue.shade700
      ..strokeWidth = 1.5;
    
    // Draw horizontal bracket line
    canvas.drawLine(
      Offset(0, 0),
      Offset(size.width, 0),
      paint,
    );
    
    // Draw "3" label
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '3',
        style: TextStyle(
          color: Colors.blue,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(size.width / 2 - 4, -16));
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
