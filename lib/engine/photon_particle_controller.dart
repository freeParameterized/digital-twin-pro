import 'dart:math';
import 'package:flutter/material.dart';

/// PHOTONIC SPARK VFX: Macromedia Flash / Early-00s Multimedia aesthetic
/// 
/// TIMING: Exactly 1.666667 seconds lifecycle (the "8th grade PPT" timing)
/// 
/// PHYSICS:
/// - Phase 1 (0.0s - 0.5s): Rapid rise with "static electricity" energy
/// - Phase 2 (0.5s - 1.67s): Apex, drag slowdown, graceful ember descent
/// 
/// AESTHETICS:
/// - Pulsating scale
/// - Fade to alpha 0 at end of life
/// - Theme-colored glow
class PhotonicSpark {
  Offset position;
  Offset velocity;
  double opacity = 1.0;
  double lifeTime = 0.0;
  double scale;
  double rotation = 0.0;
  double pulsePhase;
  
  static const double maxLife = 1.666667; // The 8th grade PPT timing

  PhotonicSpark({
    required this.position, 
    required this.velocity, 
    required this.scale,
    this.pulsePhase = 0.0,
  });

  bool get isDead => lifeTime >= maxLife;
  
  /// Get current scale with pulsation effect
  double get currentScale {
    double pulse = sin(lifeTime * 8 + pulsePhase) * 0.15;
    return scale * (1.0 + pulse) * opacity;
  }

  void update(double dt) {
    lifeTime += dt;
    double progress = lifeTime / maxLife;

    // STATIC ELECTRICITY PHYSICS
    if (progress < 0.3) {
      // Phase 1: Whisking upward with high energy
      position += velocity * dt;
      // Slight horizontal drift for organic feel
      velocity = Offset(
        velocity.dx * 0.98 + (Random().nextDouble() - 0.5) * 20,
        velocity.dy * 0.95,
      );
    } else {
      // Phase 2: Gravity-driven ember descent
      // Heavy drag on horizontal, gravity on vertical
      velocity = Offset(
        velocity.dx * 0.92, 
        velocity.dy + 350 * dt,  // Gravity pull
      );
      position += velocity * dt;
    }
    
    // Rotation for sparkle effect
    rotation += dt * 3.0;

    // Fade out with easing as it nears death
    double fadeStart = 0.4;
    if (progress > fadeStart) {
      opacity = (1.0 - ((progress - fadeStart) / (1.0 - fadeStart))).clamp(0.0, 1.0);
      // Apply ease-out curve
      opacity = opacity * opacity;
    }
  }
}

/// PHOTON PARTICLE CONTROLLER
/// 
/// Manages the transient list of sparks with:
/// - 3-4 sparks per trigger (as specified)
/// - Overlapping lifecycles allowed for rapid successive triggers
/// - Theme-colored rendering
class PhotonParticleController extends ChangeNotifier {
  final List<PhotonicSpark> _sparks = [];
  final Random _random = Random();
  
  // Track concurrent instances (limit to prevent overload)
  int _activeGroups = 0;
  static const int maxConcurrentGroups = 3;

  List<PhotonicSpark> get sparks => List.unmodifiable(_sparks);
  bool get hasActiveSparks => _sparks.isNotEmpty;

  /// Trigger spark burst from origin point
  /// 
  /// Called on: Description add, successful merge, photon gain
  void triggerSparks(Offset origin) {
    // Limit concurrent instances to 3-4 as specified
    if (_activeGroups >= maxConcurrentGroups) return;
    
    _activeGroups++;
    
    // Instantiate 3-4 sparks as requested
    int count = _random.nextInt(2) + 3; // 3 or 4 sparks
    
    for (int i = 0; i < count; i++) {
      _sparks.add(
        PhotonicSpark(
          position: origin + Offset(
            (_random.nextDouble() - 0.5) * 20,
            (_random.nextDouble() - 0.5) * 10,
          ),
          // Initial "whisking" burst vector - strong upward, varied horizontal
          velocity: Offset(
            (_random.nextDouble() - 0.5) * 180, 
            -280 - (_random.nextDouble() * 220), // Strong upward burst
          ),
          scale: 0.7 + _random.nextDouble() * 0.5,
          pulsePhase: _random.nextDouble() * 3.14159,
        ),
      );
    }
    
    notifyListeners();
  }
  
  /// Trigger "+40 Photons" special burst with more particles
  void triggerPhotonGain(Offset origin, int amount) {
    // More dramatic burst for photon gains
    int extraSparks = (amount / 20).floor().clamp(1, 4);
    
    for (int i = 0; i < 3 + extraSparks; i++) {
      _sparks.add(
        PhotonicSpark(
          position: origin + Offset(
            (_random.nextDouble() - 0.5) * 30,
            (_random.nextDouble() - 0.5) * 15,
          ),
          velocity: Offset(
            (_random.nextDouble() - 0.5) * 220, 
            -320 - (_random.nextDouble() * 280),
          ),
          scale: 0.9 + _random.nextDouble() * 0.6,
          pulsePhase: _random.nextDouble() * 3.14159,
        ),
      );
    }
    
    notifyListeners();
  }

  /// Update physics for all sparks (call from ticker)
  void update(double dt) {
    // Update each spark
    for (var spark in _sparks) {
      spark.update(dt);
    }
    
    // Count dead sparks to decrement active groups
    int deadCount = _sparks.where((s) => s.isDead).length;
    if (deadCount > 0) {
      // Roughly estimate groups completed (4 sparks per group avg)
      _activeGroups = (_activeGroups - (deadCount / 4).ceil()).clamp(0, maxConcurrentGroups);
    }
    
    // Remove dead sparks
    _sparks.removeWhere((s) => s.isDead);
    
    if (_sparks.isNotEmpty || deadCount > 0) {
      notifyListeners();
    }
  }
  
  /// Clear all sparks (for cleanup)
  void clear() {
    _sparks.clear();
    _activeGroups = 0;
    notifyListeners();
  }
}

/// PHOTON SPARK PAINTER
/// 
/// CustomPainter for rendering sparks with:
/// - Theme-colored glow
/// - Molecular gradient aesthetic
/// - Pulsating transparency
class PhotonSparkPainter extends CustomPainter {
  final List<PhotonicSpark> sparks;
  final Color sparkColor;
  final Color glowColor;
  
  PhotonSparkPainter({
    required this.sparks,
    required this.sparkColor,
    required this.glowColor,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    for (var spark in sparks) {
      _drawSpark(canvas, spark);
    }
  }
  
  void _drawSpark(Canvas canvas, PhotonicSpark spark) {
    final center = spark.position;
    final baseRadius = 8.0 * spark.currentScale;
    
    // Outer glow (larger, more transparent)
    final glowPaint = Paint()
      ..color = glowColor.withOpacity(spark.opacity * 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(center, baseRadius * 2.5, glowPaint);
    
    // Middle glow
    final midPaint = Paint()
      ..color = sparkColor.withOpacity(spark.opacity * 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(center, baseRadius * 1.5, midPaint);
    
    // Inner core (bright, sharp)
    final corePaint = Paint()
      ..color = Colors.white.withOpacity(spark.opacity * 0.9);
    canvas.drawCircle(center, baseRadius * 0.5, corePaint);
    
    // Sparkle rays (rotated cross)
    _drawSparkleRays(canvas, center, baseRadius, spark);
  }
  
  void _drawSparkleRays(Canvas canvas, Offset center, double radius, PhotonicSpark spark) {
    final rayPaint = Paint()
      ..color = sparkColor.withOpacity(spark.opacity * 0.7)
      ..strokeWidth = 1.5 * spark.currentScale
      ..strokeCap = StrokeCap.round;
    
    // Draw 4 rays rotated by spark.rotation
    for (int i = 0; i < 4; i++) {
      double angle = spark.rotation + (i * 3.14159 / 2);
      double rayLength = radius * 1.8;
      
      Offset start = center + Offset(
        cos(angle) * radius * 0.6,
        sin(angle) * radius * 0.6,
      );
      Offset end = center + Offset(
        cos(angle) * rayLength,
        sin(angle) * rayLength,
      );
      
      canvas.drawLine(start, end, rayPaint);
    }
  }
  
  @override
  bool shouldRepaint(PhotonSparkPainter oldDelegate) {
    return sparks.length != oldDelegate.sparks.length || sparks.isNotEmpty;
  }
}

/// PHOTON OVERLAY WIDGET
/// 
/// Wrapped in RepaintBoundary for performance
/// Sits ABOVE 3D viewport, BELOW console
class PhotonOverlay extends StatelessWidget {
  final PhotonParticleController controller;
  final Color sparkColor;
  final Color glowColor;
  
  const PhotonOverlay({
    super.key,
    required this.controller,
    required this.sparkColor,
    required this.glowColor,
  });
  
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (!controller.hasActiveSparks) {
            return const SizedBox.shrink();
          }
          
          return CustomPaint(
            painter: PhotonSparkPainter(
              sparks: controller.sparks,
              sparkColor: sparkColor,
              glowColor: glowColor,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}
