import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;
import '../models/theory_state.dart';
import '../utils/music_utils.dart';
import '../services/audio_service.dart';

class FretboardWidget extends StatefulWidget {
  final int numberOfFrets;
  
  const FretboardWidget({
    super.key,
    this.numberOfFrets = 24,
  });

  @override
  State<FretboardWidget> createState() => _FretboardWidgetState();
}

class _FretboardWidgetState extends State<FretboardWidget> with SingleTickerProviderStateMixin {
  final AudioService _audioService = AudioService();
  double _scaleX = 1.0;
  double _scaleY = 1.0;
  Offset _panOffset = Offset.zero;
  Offset? _gripPosition;
  bool _showGrips = false;
  Timer? _colorUpdateTimer;
  double _lastScale = 1.0; // Track previous scale for relative calculation
  
  @override
  void initState() {
    super.initState();
    _audioService.initialize();
    
    // Update colors every 50ms for smooth transitions
    _colorUpdateTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) {
        setState(() {
          // Trigger rebuild for color updates
        });
      }
    });
  }
  
  @override
  void dispose() {
    _colorUpdateTimer?.cancel();
    super.dispose();
  }
  
  void _resetZoom() {
    setState(() {
      _scaleX = 1.0;
      _scaleY = 1.0;
      _panOffset = Offset.zero;
    });
    HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<TheoryState>(context);
    final scaleNotes = state.getScaleNotes();
    final isDark = state.isDarkMode;
    
    // Light tan-orange maple color
    final mapleColor = isDark 
        ? const Color(0xFFD4A574) // Light tan-orange
        : const Color(0xFFE8C5A0); // Slightly lighter for light mode
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final fretboardWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 1000.0;
        final fretboardHeight = constraints.maxHeight.isFinite ? constraints.maxHeight : 600.0;
        
        return GestureDetector(
          onScaleStart: (details) {
            _showGrips = true;
            _gripPosition = details.localFocalPoint;
            _lastScale = 1.0; // Reset scale tracking
            setState(() {});
          },
          onScaleUpdate: (details) {
            setState(() {
              // Calculate relative scale change (not cumulative)
              final relativeScale = details.scale / _lastScale;
              _lastScale = details.scale;
              
              // Detect if primarily horizontal or vertical pinch
              final focalPointDelta = details.localFocalPoint - (_gripPosition ?? details.localFocalPoint);
              final isHorizontalPinch = focalPointDelta.dx.abs() > focalPointDelta.dy.abs();
              
              if (isHorizontalPinch) {
                // Horizontal pinch: zoom X axis
                // Lock max zoom out to 1.0 (original size) - no smaller
                _scaleX = (_scaleX * relativeScale).clamp(1.0, 3.5);
              } else {
                // Vertical pinch: adjust Y scale (height) for natural neck look
                // In portrait, limit Y stretch to keep guitar-like proportions
                // Lock max zoom out to 1.0, max zoom in to 1.3 (reasonable stretch)
                final maxYScale = state.isPortrait ? 1.3 : 2.0;
                _scaleY = (_scaleY * relativeScale).clamp(1.0, maxYScale);
              }
              
              // Pan
              _panOffset += details.focalPointDelta;
              
              _gripPosition = details.localFocalPoint;
            });
          },
          onScaleEnd: (details) {
            _showGrips = false;
            _gripPosition = null;
            setState(() {});
          },
          onDoubleTap: _resetZoom,
          child: Transform(
            transform: Matrix4.identity()
              ..translate(_panOffset.dx, _panOffset.dy, 0.0)
              ..scale(_scaleX, _scaleY, 1.0),
            alignment: FractionalOffset.center,
            child: Container(
              width: fretboardWidth,
              height: fretboardHeight,
              decoration: BoxDecoration(
                color: mapleColor,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    mapleColor,
                    mapleColor.withValues(alpha: 0.9),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  // Background fretboard painting (strings, frets, markers)
                  CustomPaint(
                    painter: FretboardPainter(
                      numberOfFrets: widget.numberOfFrets,
                      scaleNotes: scaleNotes,
                      activeNotes: state.activeNotes,
                      isDarkMode: isDark,
                    ),
                    size: Size(fretboardWidth, fretboardHeight),
                  ),
                  // Interactive note grid
                  _buildFretboardGrid(context, state, scaleNotes),
                  // Grip handles
                  if (_showGrips) _buildGripHandles(fretboardWidth, fretboardHeight),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildGripHandles(double width, double height) {
    return Stack(
      children: [
        // Left grip
        Positioned(
          left: 0,
          top: height / 2 - 20,
          child: Container(
            width: 8,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(4),
                bottomRight: Radius.circular(4),
              ),
            ),
          ),
        ),
        // Right grip
        Positioned(
          right: 0,
          top: height / 2 - 20,
          child: Container(
            width: 8,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                bottomLeft: Radius.circular(4),
              ),
            ),
          ),
        ),
        // Top grip
        Positioned(
          left: width / 2 - 20,
          top: 0,
          child: Container(
            width: 40,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(4),
              ),
            ),
          ),
        ),
        // Bottom grip
        Positioned(
          left: width / 2 - 20,
          bottom: 0,
          child: Container(
            width: 40,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildFretboardGrid(BuildContext context, TheoryState state, List<String> scaleNotes) {
    return SizedBox.expand(
      child: Column(
        mainAxisSize: MainAxisSize.max,
        // Reverse string order: high E (1st string) on top, low E (6th string) on bottom
        children: List.generate(MusicUtils.guitarStrings.length, (index) {
          final stringIndex = MusicUtils.guitarStrings.length - 1 - index; // Reverse the order
          return Expanded(
            child: Row(
              children: List.generate(widget.numberOfFrets + 1, (fret) {
                final noteName = MusicUtils.getNoteAtFret(stringIndex, fret);
                final fullNote = MusicUtils.getFullNoteName(stringIndex, fret);
                final isInScale = scaleNotes.contains(noteName);
                
                // Find pressed note if it exists
                PressedNote? pressedNote;
                bool isPressed = false;
                bool isReleased = false;
                
                for (final note in state.activeNotes) {
                  if (note.note == fullNote) {
                    pressedNote = note;
                    isPressed = !note.isReleased;
                    isReleased = note.isReleased;
                    break;
                  }
                }
                
                // Create dummy note if not found (for color calculation)
                final noteForColor = pressedNote ?? PressedNote(
                  note: fullNote,
                  position: Offset.zero,
                  pressTime: DateTime.now(),
                );
                
                return Expanded(
                  child: GestureDetector(
                    onTapDown: (details) {
                      HapticFeedback.mediumImpact();
                      
                      // Calculate staff position for this note
                      final octave = MusicUtils.getOctaveAtFret(stringIndex, fret);
                      
                      // Track octave changes
                      state.updateOctave(octave);
                      
                      const staffHeight = 80.0;
                      const staffTop = 20.0;
                      final yPosition = MusicUtils.noteToStaffY(noteName, octave, staffHeight, staffTop);
                      
                      // Calculate X position (will be adjusted based on note order)
                      final noteX = 100.0; // Base X after clef
                      final position = Offset(noteX, yPosition);
                      
                      state.pressNote(fullNote, position);
                      
                      // Play audio
                      _audioService.playNote(noteName, octave);
                    },
                    onTapUp: (_) {
                      state.releaseNote(fullNote);
                    },
                    onTapCancel: () {
                      state.releaseNote(fullNote);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: state.isDarkMode 
                                ? Colors.grey.shade700 
                                : Colors.grey.shade600,
                            width: fret == 0 ? 4 : 1.5,
                          ),
                        ),
                      ),
                      child: Center(
                        child: _buildNoteCircle(
                          noteName,
                          isInScale,
                          isPressed,
                          isReleased,
                          noteForColor,
                          state.isDarkMode,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
  
  Widget _buildNoteCircle(
    String noteName,
    bool isInScale,
    bool isPressed,
    bool isReleased,
    PressedNote pressedNote,
    bool isDark,
  ) {
    Color circleColor;
    double size;
    final now = DateTime.now();
    
    if (isPressed) {
      // Currently pressed: Green (with slight delay) → Yellow transition
      final holdDuration = now.difference(pressedNote.pressTime);
      final delayMs = 100; // Slight delay before green appears
      
      if (holdDuration.inMilliseconds < delayMs) {
        // Before delay: slight blue hint
        circleColor = Colors.blue.shade400;
      } else {
        // After delay: Green transitioning to Yellow
        final progress = ((holdDuration.inMilliseconds - delayMs) / 500.0).clamp(0.0, 1.0);
        circleColor = Color.lerp(
          Colors.green.shade400,
          Colors.yellow.shade400,
          progress,
        )!;
      }
      size = 36;
    } else if (isReleased) {
      // Released: Yellow fading to Blue
      final releaseTime = pressedNote.releaseTime ?? now;
      final fadeDuration = now.difference(releaseTime);
      final fadeMs = 300;
      
      if (fadeDuration.inMilliseconds < fadeMs) {
        final progress = (fadeDuration.inMilliseconds / fadeMs).clamp(0.0, 1.0);
        circleColor = Color.lerp(
          Colors.yellow.shade400,
          Colors.blue.shade400,
          progress,
        )!;
      } else {
        // Fully faded to blue
        circleColor = Colors.blue.shade400.withValues(alpha: 0.5);
      }
      size = 32;
    } else if (isInScale) {
      circleColor = Colors.green.shade700.withValues(alpha: 0.6);
      size = 28;
    } else {
      circleColor = isDark 
          ? Colors.black.withValues(alpha: 0.5)
          : Colors.grey.shade800.withValues(alpha: 0.5);
      size = 24;
    }
    
    Widget circle = AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: circleColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark 
              ? Colors.white.withValues(alpha: 0.8)
              : Colors.black.withValues(alpha: 0.8),
          width: 2,
        ),
        boxShadow: (isPressed || isReleased) ? [
          BoxShadow(
            color: circleColor.withValues(alpha: 0.6),
            blurRadius: 12,
            spreadRadius: 2,
          ),
        ] : null,
      ),
      child: Center(
        child: Text(
          noteName,
          style: TextStyle(
            color: Colors.white,
            fontSize: (isPressed || isReleased) ? 14 : 11,
            fontWeight: (isPressed || isReleased) ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
    
    if (isPressed) {
      return circle
          .animate(onPlay: (controller) => controller.repeat())
          .scale(
            begin: const Offset(1.0, 1.0),
            end: const Offset(1.15, 1.15),
            duration: 200.ms,
            curve: Curves.easeOut,
          )
          .then()
          .scale(
            begin: const Offset(1.15, 1.15),
            end: const Offset(1.0, 1.0),
            duration: 200.ms,
            curve: Curves.easeIn,
          );
    }
    
    return circle;
  }
}

class FretboardPainter extends CustomPainter {
  final int numberOfFrets;
  final List<String> scaleNotes;
  final List<dynamic> activeNotes;
  final bool isDarkMode;
  
  FretboardPainter({
    required this.numberOfFrets,
    required this.scaleNotes,
    required this.activeNotes,
    required this.isDarkMode,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    // Draw frets - more visible with thicker lines
    final fretPaint = Paint()
      ..color = isDarkMode ? Colors.grey.shade500 : Colors.grey.shade400
      ..strokeWidth = 2.5; // Thicker for visibility
    
    final fretWidth = size.width / (numberOfFrets + 1);
    for (int i = 0; i <= numberOfFrets + 1; i++) {
      final x = i * fretWidth;
      // Make nut (fret 0) even thicker
      if (i == 0) {
        fretPaint.strokeWidth = 4;
      } else {
        fretPaint.strokeWidth = 2.5;
      }
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), fretPaint);
    }
    
    // Draw strings - more visible, transparent gray/white
    final stringHeight = size.height / MusicUtils.guitarStrings.length;
    for (int i = 0; i < MusicUtils.guitarStrings.length; i++) {
      final y = (i + 0.5) * stringHeight;
      final stringPaint = Paint()
        ..color = isDarkMode 
            ? Colors.white.withValues(alpha: 0.4) // Transparent white in dark mode
            : Colors.grey.shade600.withValues(alpha: 0.6) // Transparent gray in light mode
        ..strokeWidth = i < 3 ? 3.0 : 2.5; // Thicker bass strings, more visible
      canvas.drawLine(Offset(0, y), Offset(size.width, y), stringPaint);
    }
    
    // Draw fret markers (fret "homes") - more visible
    final markerPaint = Paint()
      ..color = isDarkMode ? Colors.white.withValues(alpha: 0.7) : Colors.grey.shade800
      ..style = PaintingStyle.fill;
    
    // Draw fret markers at standard positions
    for (int fret in [3, 5, 7, 9, 12, 15, 17, 19, 21, 24]) {
      if (fret <= numberOfFrets) {
        final x = fret * fretWidth;
        // Double dots at 12th and 24th frets (octave markers)
        if (fret == 12 || fret == 24) {
          canvas.drawCircle(Offset(x, size.height * 0.3), 7, markerPaint); // Larger
          canvas.drawCircle(Offset(x, size.height * 0.7), 7, markerPaint);
        } else {
          canvas.drawCircle(Offset(x, size.height / 2), 6, markerPaint); // Larger
        }
      }
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
