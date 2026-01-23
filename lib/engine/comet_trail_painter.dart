import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;

/// SATURN RINGS / COMET TRAIL PAINTER
/// 
/// Implements a tear-drop streamer effect using:
/// - Historical position list (newest first, oldest last)
/// - Tapering stroke width (100% at head -> 10% at tail)
/// - Gradient opacity (100% at head -> 0% at tail)
/// - Smooth bezier curves between points
/// 
/// Visual: Looks like Saturn's rings edge-on or a comet tail
class CometTrailPainter extends CustomPainter {
  final List<Offset> history; // [Newest/Head, ..., Oldest/Tail]
  final Color baseColor;
  final double maxWidth;
  final bool showGlow;
  
  CometTrailPainter({
    required this.history,
    this.baseColor = const Color(0xFF00FF41),
    this.maxWidth = 12.0,
    this.showGlow = true,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    if (history.length < 2) return;
    
    // Draw outer glow first (if enabled)
    if (showGlow) {
      _drawGlowTrail(canvas);
    }
    
    // Draw main trail with tapering
    _drawTaperingTrail(canvas);
    
    // Draw bright core at head
    _drawHeadGlow(canvas);
  }
  
  void _drawGlowTrail(Canvas canvas) {
    final path = Path();
    path.moveTo(history.first.dx, history.first.dy);
    
    // Create smooth curve through history points
    for (int i = 1; i < history.length; i++) {
      final prev = history[i - 1];
      final curr = history[i];
      
      // Use quadratic bezier for smoothness
      final mid = Offset(
        (prev.dx + curr.dx) / 2,
        (prev.dy + curr.dy) / 2,
      );
      path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    
    // Glow paint with blur
    final glowPaint = Paint()
      ..shader = ui.Gradient.linear(
        history.first,
        history.last,
        [
          baseColor.withOpacity(0.4),
          baseColor.withOpacity(0.0),
        ],
      )
      ..strokeWidth = maxWidth * 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    
    canvas.drawPath(path, glowPaint);
  }
  
  void _drawTaperingTrail(Canvas canvas) {
    if (history.length < 3) return;
    
    // SPLINE SMOOTHING: Draw smooth bezier curve through history points
    // Use midpoints as control points for natural curves
    for (int i = 0; i < history.length - 2; i++) {
      final p0 = history[i];
      final p1 = history[i + 1];
      final p2 = history[i + 2];
      
      // Calculate midpoints for smooth connection
      final mid1 = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      final mid2 = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
      
      // NON-LINEAR TAPER: ease-out curve (fast start, slow end)
      final progress = i / (history.length - 1);
      final easeOutProgress = 1.0 - pow(1.0 - progress, 2); // Ease-out
      final taper = 1.0 - (easeOutProgress * 0.92); // 8.0 -> ~0.6 at tail
      
      // NON-LINEAR OPACITY: ease-out for smoother fade
      final opacity = pow(1.0 - progress, 1.5).clamp(0.0, 1.0);
      
      // Draw smooth quadratic bezier segment
      final segmentPath = Path()
        ..moveTo(mid1.dx, mid1.dy)
        ..quadraticBezierTo(p1.dx, p1.dy, mid2.dx, mid2.dy);
      
      final segmentPaint = Paint()
        ..color = baseColor.withOpacity(opacity * 0.85)
        ..strokeWidth = maxWidth * taper
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      
      canvas.drawPath(segmentPath, segmentPaint);
    }
  }
  
  void _drawHeadGlow(Canvas canvas) {
    if (history.isEmpty) return;
    
    final head = history.first;
    
    // ENHANCED HEAD GLOW: Three-layer "energy ball" effect
    
    // Layer 1: Large outer aura (very soft, wide)
    final outerAura = Paint()
      ..color = baseColor.withOpacity(0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 25);
    canvas.drawCircle(head, maxWidth * 1.8, outerAura);
    
    // Layer 2: Medium glow (brighter)
    final midGlow = Paint()
      ..color = baseColor.withOpacity(0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(head, maxWidth * 0.9, midGlow);
    
    // Layer 3: Inner bright core (crisp white)
    final corePaint = Paint()
      ..color = Colors.white.withOpacity(0.95);
    canvas.drawCircle(head, maxWidth * 0.3, corePaint);
    
    // Layer 4: Tiny hot center
    final hotCenter = Paint()
      ..color = Colors.white;
    canvas.drawCircle(head, maxWidth * 0.12, hotCenter);
  }
  
  @override
  bool shouldRepaint(CometTrailPainter oldDelegate) {
    return history.length != oldDelegate.history.length ||
           (history.isNotEmpty && oldDelegate.history.isNotEmpty &&
            history.first != oldDelegate.history.first);
  }
}

/// SATURN RINGS TRAIL OVERLAY
/// 
/// Widget wrapper for comet trail painter
/// Automatically manages position history from a stream of positions
class SaturnRingsTrail extends StatefulWidget {
  final Stream<Offset> positionStream;
  final Color color;
  final double width;
  final int historyLength;
  final Widget? child;
  
  const SaturnRingsTrail({
    super.key,
    required this.positionStream,
    this.color = const Color(0xFF00FF41),
    this.width = 10.0,
    this.historyLength = 20,
    this.child,
  });
  
  @override
  State<SaturnRingsTrail> createState() => _SaturnRingsTrailState();
}

class _SaturnRingsTrailState extends State<SaturnRingsTrail> {
  final List<Offset> _history = [];
  
  @override
  void initState() {
    super.initState();
    widget.positionStream.listen(_onPositionUpdate);
  }
  
  void _onPositionUpdate(Offset pos) {
    setState(() {
      _history.insert(0, pos);
      if (_history.length > widget.historyLength) {
        _history.removeLast();
      }
    });
  }
  
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: CometTrailPainter(
        history: _history,
        baseColor: widget.color,
        maxWidth: widget.width,
      ),
      child: widget.child,
    );
  }
}

/// MULTI-OBJECT COMET TRAIL PAINTER
/// 
/// Renders trails for multiple moving objects simultaneously
/// Used for emoji swarm effects
class MultiCometTrailPainter extends CustomPainter {
  final Map<String, List<Offset>> histories; // id -> position history
  final Map<String, Color> colors; // id -> trail color
  final double maxWidth;
  
  MultiCometTrailPainter({
    required this.histories,
    required this.colors,
    this.maxWidth = 8.0,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in histories.entries) {
      final id = entry.key;
      final history = entry.value;
      final color = colors[id] ?? const Color(0xFF00FF41);
      
      if (history.length < 2) continue;
      
      // Draw each trail
      final singlePainter = CometTrailPainter(
        history: history,
        baseColor: color,
        maxWidth: maxWidth,
        showGlow: true,
      );
      singlePainter.paint(canvas, size);
    }
  }
  
  @override
  bool shouldRepaint(MultiCometTrailPainter oldDelegate) => true;
}

/// BEZIER PHOTON PARTICLE
/// 
/// Single particle that follows a quadratic bezier curve
/// Used for "Khan Academy" style reward animations
class BezierPhotonParticle {
  final Offset start;
  final Offset end;
  final Offset controlPoint;
  final Color color;
  final double size;
  
  double _progress = 0.0;
  bool get isDone => _progress >= 1.0;
  
  BezierPhotonParticle({
    required this.start,
    required this.end,
    Color? color,
    double? size,
  }) : controlPoint = _generateControlPoint(start, end),
       color = color ?? const Color(0xFFFFD700),
       size = size ?? 8.0;
  
  /// Generate a random control point for the "jumping" arc
  static Offset _generateControlPoint(Offset start, Offset end) {
    final random = Random();
    final midX = (start.dx + end.dx) / 2;
    final midY = (start.dy + end.dy) / 2;
    
    // Random offset perpendicular to the line, biased upward
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final perpX = -dy;
    final perpY = dx;
    final len = sqrt(perpX * perpX + perpY * perpY);
    
    if (len < 0.001) return Offset(midX, midY - 100);
    
    // Normalize and scale (random magnitude, biased upward)
    final scale = 50 + random.nextDouble() * 100;
    final upwardBias = -50 - random.nextDouble() * 50; // Always jump upward
    
    return Offset(
      midX + (perpX / len) * scale * (random.nextBool() ? 1 : -1),
      midY + upwardBias,
    );
  }
  
  /// Calculate position using quadratic bezier formula
  /// B(t) = (1-t)²P₀ + 2(1-t)tP₁ + t²P₂
  Offset get currentPosition {
    final t = _progress;
    final mt = 1.0 - t;
    
    return Offset(
      mt * mt * start.dx + 2 * mt * t * controlPoint.dx + t * t * end.dx,
      mt * mt * start.dy + 2 * mt * t * controlPoint.dy + t * t * end.dy,
    );
  }
  
  /// Update progress (call each frame)
  void update(double dt, {double speed = 2.0}) {
    _progress = (_progress + dt * speed).clamp(0.0, 1.0);
  }
  
  /// Reset for reuse
  void reset() {
    _progress = 0.0;
  }
}

/// PHOTON BURST PAINTER
/// 
/// Renders multiple bezier photon particles bursting from source to target
class PhotonBurstPainter extends CustomPainter {
  final List<BezierPhotonParticle> particles;
  
  PhotonBurstPainter({required this.particles});
  
  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in particles) {
      if (particle.isDone) continue;
      
      final pos = particle.currentPosition;
      final progress = particle._progress;
      
      // Fade out near end
      final opacity = progress < 0.7 ? 1.0 : (1.0 - progress) / 0.3;
      
      // Outer glow
      final glowPaint = Paint()
        ..color = particle.color.withOpacity(opacity * 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(pos, particle.size * 1.5, glowPaint);
      
      // Inner core
      final corePaint = Paint()
        ..color = Colors.white.withOpacity(opacity);
      canvas.drawCircle(pos, particle.size * 0.4, corePaint);
      
      // Main particle
      final mainPaint = Paint()
        ..color = particle.color.withOpacity(opacity);
      canvas.drawCircle(pos, particle.size * 0.7, mainPaint);
    }
  }
  
  @override
  bool shouldRepaint(PhotonBurstPainter oldDelegate) => true;
}
