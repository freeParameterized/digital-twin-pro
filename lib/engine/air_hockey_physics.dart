import 'dart:math';
import 'package:flutter/physics.dart';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;

/// AIR HOCKEY PHYSICS CONTROLLER
/// 
/// Implements the "puck on table" feel:
/// - Phase A: FrictionSimulation for smooth slide (high drag)
/// - Phase B: Hard stop when y >= targetY (no bouncy spring)
/// - Phase C: Impact "thud" micro-animation (4px squash)
/// 
/// Key Difference from Spring: Uses friction deceleration, then HARD CLAMP
/// at target position - no oscillation, no float.
class AirHockeyPhysicsController {
  AnimationController? _slideController;
  AnimationController? _impactController;
  
  // Position state
  double _currentX = 0.5;
  double _currentY = 0.5;
  double _velocityX = 0;
  double _velocityY = 0;
  
  // Target zone (bottom third = y > 0.67 normalized)
  static const double targetYZone = 0.67;
  static const double floorY = 0.92; // Stop line
  
  // Physics constants
  static const double frictionCoeff = 0.08; // High drag for "air hockey table" feel
  static const double minVelocity = 0.001; // Below this = stopped
  
  // Impact animation state
  double _impactSquash = 1.0; // Scale factor during thud
  bool _isImpacting = false;
  
  // Callbacks
  VoidCallback? onPositionUpdate;
  VoidCallback? onImpact;
  
  // Getters
  double get x => _currentX;
  double get y => _currentY;
  double get squashScale => _impactSquash;
  bool get isSliding => _slideController?.isAnimating ?? false;
  bool get isImpacting => _isImpacting;
  
  /// Initialize with TickerProvider for animation controllers
  void init(TickerProvider vsync) {
    _slideController = AnimationController(
      vsync: vsync,
      duration: const Duration(seconds: 3), // Max slide duration
    );
    
    _impactController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 80), // Quick thud
    );
    
    _impactController!.addListener(_handleImpactAnimation);
  }
  
  /// Start air hockey slide from current position with given velocity
  void startSlide(double velocityX, double velocityY, {double? startX, double? startY}) {
    if (startX != null) _currentX = startX;
    if (startY != null) _currentY = startY;
    
    _velocityX = velocityX;
    _velocityY = velocityY;
    
    // Create friction simulation for Y-axis (primary slide direction)
    final frictionSim = FrictionSimulation(
      frictionCoeff,
      _currentY,
      _velocityY,
    );
    
    // Animate with friction
    _slideController!.reset();
    
    // Manual tick-based physics for full control
    double lastT = 0;
    _slideController!.addListener(() {
      final t = _slideController!.value * 3.0; // Scale to 3 seconds
      final dt = t - lastT;
      lastT = t;
      
      if (dt <= 0) return;
      
      // Apply friction to velocity (exponential decay)
      final frictionFactor = pow(1.0 - frictionCoeff, dt * 60).toDouble();
      _velocityX *= frictionFactor;
      _velocityY *= frictionFactor;
      
      // Update position
      _currentX += _velocityX * dt;
      _currentY += _velocityY * dt;
      
      // Clamp X to bounds
      _currentX = _currentX.clamp(0.05, 0.95);
      
      // THE HARD STOP CHECK - Air Hockey "Thud"
      if (_currentY >= floorY) {
        _slideController!.stop(); // Kill momentum INSTANTLY
        _currentY = floorY; // Snap to floor line
        _velocityY = 0;
        _velocityX = 0;
        
        // Trigger impact "thud" animation
        _playImpactSquash();
        return;
      }
      
      // Also stop if velocity is negligible
      if (_velocityX.abs() < minVelocity && _velocityY.abs() < minVelocity) {
        _slideController!.stop();
        _velocityX = 0;
        _velocityY = 0;
      }
      
      onPositionUpdate?.call();
    });
    
    _slideController!.forward();
  }
  
  /// Apply impulse (fling) to current motion
  void applyImpulse(double impulseX, double impulseY) {
    // If already sliding, add to velocity
    _velocityX += impulseX;
    _velocityY += impulseY;
    
    // If not sliding, start a new slide
    if (!isSliding) {
      startSlide(_velocityX, _velocityY);
    }
  }
  
  /// The "Thud" visual - quick scale squash then restore
  void _playImpactSquash() {
    _isImpacting = true;
    _impactController!.reset();
    _impactController!.forward();
    onImpact?.call();
  }
  
  void _handleImpactAnimation() {
    // Squash curve: 1.0 -> 0.85 -> 1.0 (fast down, slower up)
    final t = _impactController!.value;
    
    if (t < 0.3) {
      // Quick squash down
      _impactSquash = 1.0 - (t / 0.3) * 0.15;
    } else {
      // Slower restore
      _impactSquash = 0.85 + ((t - 0.3) / 0.7) * 0.15;
    }
    
    if (t >= 1.0) {
      _impactSquash = 1.0;
      _isImpacting = false;
    }
    
    onPositionUpdate?.call();
  }
  
  /// Force stop all animations and snap to position
  void forceStop({double? snapX, double? snapY}) {
    _slideController?.stop();
    _impactController?.stop();
    
    if (snapX != null) _currentX = snapX;
    if (snapY != null) _currentY = snapY;
    
    _velocityX = 0;
    _velocityY = 0;
    _impactSquash = 1.0;
    _isImpacting = false;
    
    onPositionUpdate?.call();
  }
  
  /// Reset to center position
  void reset() {
    forceStop(snapX: 0.5, snapY: 0.5);
  }
  
  void dispose() {
    _slideController?.dispose();
    _impactController?.dispose();
  }
}

/// AIR HOCKEY EMOJI STATE
/// 
/// Extended emoji state with Air Hockey physics
class AirHockeyEmoji {
  final String char;
  final AirHockeyPhysicsController physics = AirHockeyPhysicsController();
  
  // Position history for trail rendering
  final List<v.Vector2> _positionHistory = [];
  static const int maxHistoryLength = 20;
  
  // Visual state
  Color glowColor;
  double size;
  
  AirHockeyEmoji({
    required this.char,
    this.glowColor = const Color(0xFF00FF41),
    this.size = 40,
  });
  
  void init(TickerProvider vsync) {
    physics.init(vsync);
    physics.onPositionUpdate = _recordPosition;
  }
  
  void _recordPosition() {
    _positionHistory.insert(0, v.Vector2(physics.x, physics.y));
    if (_positionHistory.length > maxHistoryLength) {
      _positionHistory.removeLast();
    }
  }
  
  List<v.Vector2> get positionHistory => List.unmodifiable(_positionHistory);
  
  void clearHistory() => _positionHistory.clear();
  
  void dispose() => physics.dispose();
}
