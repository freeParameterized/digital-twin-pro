import 'dart:math';
import 'package:flutter/material.dart';

/// KHAN ACADEMY STYLE PHOTON REWARD SYSTEM
/// 
/// Visual feedback for correct answers / successful actions:
/// - Photons burst from source and fly to score counter
/// - Uses Quadratic Bezier curves for "jumping arc" (not straight line)
/// - 10-20 particles per burst
/// - Each particle has randomized control point for organic feel
class PhotonRewardController extends ChangeNotifier {
  final List<RewardPhoton> _photons = [];
  final Random _random = Random();
  
  // Target position (score counter / progress bar)
  Offset _targetPosition = Offset.zero;
  
  List<RewardPhoton> get photons => List.unmodifiable(_photons);
  bool get hasActivePhotons => _photons.isNotEmpty;
  
  /// Set the target position (where photons fly to)
  void setTargetPosition(Offset target) {
    _targetPosition = target;
  }
  
  /// Trigger photon burst from source position
  /// 
  /// [source] - Starting position (e.g., correct answer slot)
  /// [amount] - Number to display (e.g., +40)
  /// [color] - Base color for photons
  void triggerReward({
    required Offset source,
    int amount = 40,
    Color color = const Color(0xFFFFD700), // Gold
    int particleCount = 15,
  }) {
    // Create photons with randomized bezier paths
    for (int i = 0; i < particleCount; i++) {
      // Stagger start times slightly for "burst" effect
      final delay = i * 0.03;
      
      _photons.add(RewardPhoton(
        start: source + Offset(
          (_random.nextDouble() - 0.5) * 30,
          (_random.nextDouble() - 0.5) * 30,
        ),
        end: _targetPosition + Offset(
          (_random.nextDouble() - 0.5) * 20,
          (_random.nextDouble() - 0.5) * 10,
        ),
        color: color,
        size: 6 + _random.nextDouble() * 6,
        delay: delay,
        speed: 1.5 + _random.nextDouble() * 0.8,
      ));
    }
    
    notifyListeners();
  }
  
  /// Trigger "+N Photons" reward with number display
  void triggerPhotonGain({
    required Offset source,
    required int amount,
    Color color = const Color(0xFFFFD700),
  }) {
    // More particles for larger amounts
    int count = (amount / 10).clamp(8, 25).toInt();
    
    triggerReward(
      source: source,
      amount: amount,
      color: color,
      particleCount: count,
    );
  }
  
  /// Update all photon positions (call from ticker)
  void update(double dt) {
    for (var photon in _photons) {
      photon.update(dt);
    }
    
    // Remove completed photons
    _photons.removeWhere((p) => p.isComplete);
    
    if (_photons.isNotEmpty) {
      notifyListeners();
    }
  }
  
  /// Clear all photons
  void clear() {
    _photons.clear();
    notifyListeners();
  }
}

/// Single reward photon with bezier flight path
class RewardPhoton {
  final Offset start;
  final Offset end;
  final Offset controlPoint;
  final Color color;
  final double size;
  final double delay;
  final double speed;
  
  double _progress = 0.0;
  double _delayTimer = 0.0;
  bool _started = false;
  
  bool get isComplete => _progress >= 1.0 && _started;
  bool get isActive => _started && _progress < 1.0;
  double get progress => _progress;
  
  RewardPhoton({
    required this.start,
    required this.end,
    required this.color,
    this.size = 8,
    this.delay = 0,
    this.speed = 2.0,
  }) : controlPoint = _generateControlPoint(start, end);
  
  /// Generate jumping arc control point
  static Offset _generateControlPoint(Offset start, Offset end) {
    final random = Random();
    final midX = (start.dx + end.dx) / 2;
    final midY = min(start.dy, end.dy); // Arc peaks above both points
    
    // Random horizontal offset
    final hOffset = (random.nextDouble() - 0.5) * 150;
    
    // Strong upward bias for "jumping" feel
    final vOffset = -80 - random.nextDouble() * 120;
    
    return Offset(midX + hOffset, midY + vOffset);
  }
  
  /// Get current position using quadratic bezier
  /// B(t) = (1-t)²P₀ + 2(1-t)tP₁ + t²P₂
  Offset get currentPosition {
    if (!_started) return start;
    
    final t = _progress;
    final mt = 1.0 - t;
    
    return Offset(
      mt * mt * start.dx + 2 * mt * t * controlPoint.dx + t * t * end.dx,
      mt * mt * start.dy + 2 * mt * t * controlPoint.dy + t * t * end.dy,
    );
  }
  
  /// Update progress
  void update(double dt) {
    if (!_started) {
      _delayTimer += dt;
      if (_delayTimer >= delay) {
        _started = true;
      }
      return;
    }
    
    _progress = (_progress + dt * speed).clamp(0.0, 1.0);
  }
}

/// PHOTON REWARD PAINTER
/// 
/// Renders all active photons with glow effects
class PhotonRewardPainter extends CustomPainter {
  final List<RewardPhoton> photons;
  
  PhotonRewardPainter({required this.photons});
  
  @override
  void paint(Canvas canvas, Size size) {
    for (final photon in photons) {
      if (!photon.isActive) continue;
      _drawPhoton(canvas, photon);
    }
  }
  
  void _drawPhoton(Canvas canvas, RewardPhoton photon) {
    final pos = photon.currentPosition;
    final progress = photon.progress;
    
    // Fade out near end, scale down
    final opacity = progress < 0.7 ? 1.0 : (1.0 - progress) / 0.3;
    final scale = progress < 0.8 ? 1.0 : 1.0 - (progress - 0.8) / 0.2 * 0.5;
    final currentSize = photon.size * scale;
    
    // Trail effect (draw smaller circles behind)
    if (progress > 0.1) {
      final trailCount = 5;
      for (int i = 1; i <= trailCount; i++) {
        final trailProgress = (progress - i * 0.02).clamp(0.0, 1.0);
        final t = trailProgress;
        final mt = 1.0 - t;
        final trailPos = Offset(
          mt * mt * photon.start.dx + 2 * mt * t * photon.controlPoint.dx + t * t * photon.end.dx,
          mt * mt * photon.start.dy + 2 * mt * t * photon.controlPoint.dy + t * t * photon.end.dy,
        );
        
        final trailOpacity = opacity * (1.0 - i / trailCount) * 0.5;
        final trailSize = currentSize * (1.0 - i / trailCount * 0.6);
        
        final trailPaint = Paint()
          ..color = photon.color.withOpacity(trailOpacity);
        canvas.drawCircle(trailPos, trailSize * 0.5, trailPaint);
      }
    }
    
    // Outer glow
    final glowPaint = Paint()
      ..color = photon.color.withOpacity(opacity * 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(pos, currentSize * 1.8, glowPaint);
    
    // Middle glow
    final midPaint = Paint()
      ..color = photon.color.withOpacity(opacity * 0.7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(pos, currentSize, midPaint);
    
    // Inner bright core
    final corePaint = Paint()
      ..color = Colors.white.withOpacity(opacity * 0.95);
    canvas.drawCircle(pos, currentSize * 0.4, corePaint);
  }
  
  @override
  bool shouldRepaint(PhotonRewardPainter oldDelegate) => true;
}

/// PHOTON REWARD OVERLAY WIDGET
/// 
/// Wrapped in RepaintBoundary for performance
class PhotonRewardOverlay extends StatelessWidget {
  final PhotonRewardController controller;
  
  const PhotonRewardOverlay({
    super.key,
    required this.controller,
  });
  
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (!controller.hasActivePhotons) {
            return const SizedBox.shrink();
          }
          
          return CustomPaint(
            painter: PhotonRewardPainter(photons: controller.photons),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

/// PHOTON SCORE DISPLAY
/// 
/// Animated "+N Photons" popup that appears at source, then fades
class PhotonScorePopup extends StatefulWidget {
  final int amount;
  final Offset position;
  final Color color;
  final VoidCallback? onComplete;
  
  const PhotonScorePopup({
    super.key,
    required this.amount,
    required this.position,
    this.color = const Color(0xFFFFD700),
    this.onComplete,
  });
  
  @override
  State<PhotonScorePopup> createState() => _PhotonScorePopupState();
}

class _PhotonScorePopupState extends State<PhotonScorePopup>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;
  late Animation<double> _opacityAnim;
  late Animation<Offset> _positionAnim;
  
  @override
  void initState() {
    super.initState();
    
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.5, end: 1.2), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.2, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.8), weight: 20),
    ]).animate(_controller);
    
    _opacityAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 55),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_controller);
    
    _positionAnim = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -60), // Float upward
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    
    _controller.forward().then((_) => widget.onComplete?.call());
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Positioned(
          left: widget.position.dx - 50,
          top: widget.position.dy + _positionAnim.value.dy - 20,
          child: Opacity(
            opacity: _opacityAnim.value,
            child: Transform.scale(
              scale: _scaleAnim.value,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: widget.color, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withOpacity(0.4),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt, color: widget.color, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      '+${widget.amount}',
                      style: TextStyle(
                        color: widget.color,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
