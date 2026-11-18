import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // For HapticFeedback
import 'package:flutter/physics.dart'; // For FrictionSimulation
import 'package:vector_math/vector_math_64.dart' as v;
import '../models/instruction_step.dart';

/// TOPPLE PHYSICS CONTROLLER
/// 
/// Manages the "Topple & Dissolve" physics animation:
/// 0. Slide off shelf: Tote eases forward/out as if touch-activated, then releases
/// 1. Launch: Tote flies from shelf to floor (1-2.5ft in front)
/// 2. Split: Lid separates mid-air with different gravity
/// 3. Landing: Box lands open-side up (20-80° tilt facing camera)
/// 4. Slide: AIR HOCKEY friction simulation across floor
/// 5. Impact: Glass sound + HapticFeedback + 4px squash animation
/// 6. Dissolve: After 1.2s rest, fade to transparent (300ms)
/// 
/// Uses FrictionSimulation for realistic floor slide behavior.
class TopplePhysicsController {
  final TickerProvider vsync;
  late AnimationController _controller;
  
  // Physics state
  ToppleState? _boxState;
  ToppleState? _lidState;
  
  // AIR HOCKEY: Friction simulation for floor slide
  FrictionSimulation? _floorSlideSimX;
  FrictionSimulation? _floorSlideSimZ;
  bool _hasLanded = false;
  bool _hasTriggeredHaptic = false;
  double _squashScale = 1.0; // For impact squash animation
  
  // Animation phases
  static const double _slideOffPhase = 0.15; // Phase 0: Slide off shelf (0-15%)
  static const double _launchPhase = 0.25;   // Launch until 25%
  static const double _splitPhase = 0.40;   // Lid separates at 40%
  static const double _landPhase = 0.55;    // Box lands at 55%
  static const double _slidePhase = 0.70;   // Air hockey slide until 70%
  static const double _restPhase = 0.85;    // Rest until 85% (1.2s soak)
  static const double _dissolvePhase = 1.0; // Dissolve from 85% to 100% (300ms)
  
  // AIR HOCKEY: Friction coefficient (high drag like puck on table)
  static const double _frictionCoefficient = 0.08;
  
  // Callbacks
  Function(ToppleState box, ToppleState? lid, double phase)? onUpdate;
  VoidCallback? onComplete;
  VoidCallback? onImpact;
  VoidCallback? onGlassImpact; // Distinct: loud glass sound when box/lid hits floor
  
  TopplePhysicsController({required this.vsync}) {
    _controller = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 2600), // must match _executeRemove
    );
    
    _controller.addListener(_updatePhysics);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        onComplete?.call();
      }
    });
  }
  
  bool get isAnimating => _controller.isAnimating;
  double get progress => _controller.value;
  ToppleState? get boxState => _boxState;
  ToppleState? get lidState => _lidState;
  
  /// Start topple animation with visual metadata
  v.Vector3? _slideOffStartPosition;

  void startTopple({
    required v.Vector3 startPosition,
    required VisualMetadata meta,
    required Size toteSize,
  }) {
    _slideOffStartPosition = startPosition.clone();
    // Initialize box state
    _boxState = ToppleState(
      position: startPosition.clone(),
      rotation: v.Vector3.zero(),
      velocity: v.Vector3(
        (meta.landingPoint.x - startPosition.x) * 2,
        800, // Initial upward velocity
        (meta.landingPoint.z - startPosition.z) * 2,
      ),
      size: toteSize,
      opacity: 1.0,
      targetPosition: meta.landingPoint.clone(),
      targetRotation: _calculateLandingRotation(meta.landingAngle),
    );
    
    // Initialize lid state (slightly offset)
    _lidState = ToppleState(
      position: startPosition.clone() + v.Vector3(0, toteSize.height * 0.9, 0),
      rotation: v.Vector3.zero(),
      velocity: v.Vector3(
        meta.lidOffsetX * 3,
        600, // Slightly less upward velocity
        meta.lidOffsetZ * 2,
      ),
      size: Size(toteSize.width, toteSize.height * 0.15), // Lid is thin
      opacity: 1.0,
      targetPosition: meta.landingPoint.clone() + v.Vector3(
        meta.lidOffsetX,
        0,
        meta.lidOffsetZ,
      ),
      targetRotation: meta.lidFaceUp 
          ? v.Vector3(0, 0, 0) 
          : v.Vector3(pi, 0, 0), // Face up or face down
    );
    
    _controller.forward(from: 0);
  }
  
  /// Cancel animation immediately, snap to final state
  void cancelAndSnap() {
    if (_controller.isAnimating) {
      _controller.stop();
      
      // Snap to final dissolved state
      if (_boxState != null) {
        _boxState = _boxState!.copyWith(
          position: _boxState!.targetPosition,
          rotation: _boxState!.targetRotation,
          opacity: 0.0,
        );
      }
      if (_lidState != null) {
        _lidState = _lidState!.copyWith(
          position: _lidState!.targetPosition,
          rotation: _lidState!.targetRotation,
          opacity: 0.0,
        );
      }
      
      onUpdate?.call(_boxState!, _lidState, 1.0);
    }
  }
  
  void _updatePhysics() {
    if (_boxState == null) return;
    
    final t = _controller.value;
    
    if (t < _slideOffPhase) {
      // PHASE 0: Slide off shelf (ease forward as if touch-activated)
      _updateSlideOffPhase(t / _slideOffPhase);
    } else if (t < _launchPhase) {
      // PHASE 1: Launch (box and lid together, rising)
      _updateLaunchPhase((t - _slideOffPhase) / (_launchPhase - _slideOffPhase));
    } else if (t < _landPhase) {
      // PHASE 2: Split & Fall (lid separates, both falling)
      _updateSplitPhase((t - _launchPhase) / (_landPhase - _launchPhase));
    } else if (t < _slidePhase) {
      // PHASE 3: AIR HOCKEY SLIDE (friction simulation on floor)
      _updateSlidePhase((t - _landPhase) / (_slidePhase - _landPhase));
    } else if (t < _restPhase) {
      // PHASE 4: Rest (objects settled, waiting 1.2s)
      _updateRestPhase((t - _slidePhase) / (_restPhase - _slidePhase));
    } else {
      // PHASE 5: Dissolve (gradient fade over 300ms)
      _updateDissolvePhase((t - _restPhase) / (1.0 - _restPhase));
    }
    
    onUpdate?.call(_boxState!, _lidState, t);
  }
  
  void _updateSlideOffPhase(double t) {
    // Ease forward off shelf as if touch-activated, then release
    final easedT = Curves.easeInOutCubic.transform(t);
    final startPos = _slideOffStartPosition ?? _boxState!.position;
    const slideOutZ = -80.0; // mm forward off shelf
    const slideOutY = 20.0;  // Slight lift
    _boxState = _boxState!.copyWith(
      position: v.Vector3(
        startPos.x,
        startPos.y + slideOutY * easedT,
        startPos.z + slideOutZ * easedT,
      ),
      rotation: v.Vector3(easedT * 0.1, 0, 0),
    );
    if (_lidState != null) {
      _lidState = _lidState!.copyWith(
        position: _boxState!.position + v.Vector3(0, _boxState!.size.height * 0.9, 0),
        rotation: _boxState!.rotation,
      );
    }
  }

  void _updateLaunchPhase(double t) {
    // Eased upward arc
    final easedT = Curves.easeOutQuad.transform(t);
    
    // Box rises and starts moving forward
    final startPos = _boxState!.position;
    final arcHeight = 150.0; // Peak height of arc
    final yOffset = arcHeight * sin(easedT * pi); // Parabolic arc
    
    _boxState = _boxState!.copyWith(
      position: v.Vector3(
        _lerpDouble(startPos.x, _boxState!.targetPosition.x * 0.3, easedT),
        startPos.y + yOffset,
        _lerpDouble(startPos.z, _boxState!.targetPosition.z * 0.3, easedT),
      ),
      rotation: v.Vector3(
        easedT * 0.2, // Slight tumble
        easedT * 0.3,
        0,
      ),
    );
    
    // Lid follows box (still attached)
    if (_lidState != null) {
      _lidState = _lidState!.copyWith(
        position: _boxState!.position + v.Vector3(0, _boxState!.size.height * 0.9, 0),
        rotation: _boxState!.rotation,
      );
    }
  }
  
  void _updateSplitPhase(double t) {
    // Eased fall with gravity
    final easedT = Curves.easeInQuad.transform(t);
    
    // Box falls and rotates to landing angle
    _boxState = _boxState!.copyWith(
      position: _lerpVector3(
        _boxState!.position,
        _boxState!.targetPosition,
        easedT,
      ),
      rotation: _lerpVector3(
        _boxState!.rotation,
        _boxState!.targetRotation,
        easedT,
      ),
    );
    
    // Lid falls separately with different gravity
    if (_lidState != null) {
      final lidEasedT = Curves.easeInCubic.transform(t); // Heavier curve
      
      _lidState = _lidState!.copyWith(
        position: _lerpVector3(
          _lidState!.position,
          _lidState!.targetPosition,
          lidEasedT,
        ),
        rotation: v.Vector3(
          _lidState!.targetRotation.x * lidEasedT,
          t * pi * 0.5, // Spin while falling
          _lidState!.targetRotation.z * lidEasedT,
        ),
      );
    }
  }
  
  /// Manual Vector3 lerp since vector_math doesn't have static lerp
  v.Vector3 _lerpVector3(v.Vector3 a, v.Vector3 b, double t) {
    return v.Vector3(
      a.x + (b.x - a.x) * t,
      a.y + (b.y - a.y) * t,
      a.z + (b.z - a.z) * t,
    );
  }
  
  /// AIR HOCKEY SLIDE: FrictionSimulation for realistic floor movement
  void _updateSlidePhase(double t) {
    // Trigger haptic and squash on first frame of slide (impact moment)
    if (!_hasLanded) {
      _hasLanded = true;
      _triggerImpact();
    }
    
    // Impact squash animation (4px vertical squash over 80ms = first 20% of slide)
    if (t < 0.2) {
      // Squash: scale goes 1.0 -> 0.85 -> 1.0
      final squashT = t / 0.2;
      _squashScale = 1.0 - (0.15 * sin(squashT * pi));
    } else {
      _squashScale = 1.0;
    }
    
    // Initialize friction simulations on first call
    if (_floorSlideSimX == null) {
      final initialVelocityX = (_boxState!.targetPosition.x - _boxState!.position.x) * 2;
      final initialVelocityZ = (_boxState!.targetPosition.z - _boxState!.position.z) * 2;
      
      _floorSlideSimX = FrictionSimulation(
        _frictionCoefficient,
        _boxState!.position.x,
        initialVelocityX,
      );
      _floorSlideSimZ = FrictionSimulation(
        _frictionCoefficient,
        _boxState!.position.z,
        initialVelocityZ,
      );
    }
    
    // Simulate friction slide (t maps to ~500ms of simulation time)
    final simTime = t * 0.5;
    final slideX = _floorSlideSimX!.x(simTime);
    final slideZ = _floorSlideSimZ!.x(simTime);
    
    // Check if slide has stopped (velocity near zero)
    final velocityX = _floorSlideSimX!.dx(simTime);
    final velocityZ = _floorSlideSimZ!.dx(simTime);
    final isStopped = velocityX.abs() < 0.1 && velocityZ.abs() < 0.1;
    
    if (isStopped || t > 0.8) {
      // Snap to target when slide stops
      _boxState = _boxState!.copyWith(
        position: _boxState!.targetPosition,
        rotation: _boxState!.targetRotation,
      );
    } else {
      // Apply sliding position
      _boxState = _boxState!.copyWith(
        position: v.Vector3(
          slideX.clamp(_boxState!.targetPosition.x - 50, _boxState!.targetPosition.x + 50),
          _boxState!.targetPosition.y,
          slideZ.clamp(_boxState!.targetPosition.z - 50, _boxState!.targetPosition.z + 50),
        ),
        rotation: _boxState!.targetRotation,
      );
    }
    
    // Lid settles with similar but independent slide
    if (_lidState != null) {
      final lidT = Curves.easeOut.transform(t);
      _lidState = _lidState!.copyWith(
        position: _lerpVector3(_lidState!.position, _lidState!.targetPosition, lidT),
        rotation: _lidState!.targetRotation,
      );
    }
  }
  
  /// Trigger glass impact sound and haptic feedback
  void _triggerImpact() {
    if (_hasTriggeredHaptic) return;
    _hasTriggeredHaptic = true;
    
    if (onGlassImpact != null) {
      onGlassImpact!();
    }
    if (onImpact != null) {
      onImpact!();
    } else {
      HapticFeedback.heavyImpact();
    }
  }
  
  void _updateRestPhase(double t) {
    // Objects are settled, just waiting (1.2 seconds soak)
    // Small settling micro-movements for "weight" feel
    final settle = sin(t * pi * 2) * (1 - t) * 1.5;
    
    _boxState = _boxState!.copyWith(
      position: _boxState!.targetPosition + v.Vector3(0, settle, 0),
      rotation: _boxState!.targetRotation,
    );
    
    if (_lidState != null) {
      _lidState = _lidState!.copyWith(
        position: _lidState!.targetPosition + v.Vector3(settle * 0.3, 0, 0),
        rotation: _lidState!.targetRotation,
      );
    }
  }
  
  void _updateDissolvePhase(double t) {
    // Fade to transparent with gradient effect
    final opacity = 1.0 - Curves.easeInQuad.transform(t);
    
    _boxState = _boxState!.copyWith(opacity: opacity);
    
    if (_lidState != null) {
      // Lid fades slightly faster
      final lidOpacity = 1.0 - Curves.easeInCubic.transform(t);
      _lidState = _lidState!.copyWith(opacity: lidOpacity);
    }
  }
  
  /// Calculate landing rotation matrix for open-side up
  v.Vector3 _calculateLandingRotation(double tiltAngle) {
    // Convert degrees to radians
    final tiltRad = tiltAngle * pi / 180;
    
    // Box should be:
    // - Open side up (rotated 90° on X axis from vertical)
    // - Tilted toward camera (additional tilt on X)
    // - Slight random Y rotation for variety
    
    return v.Vector3(
      pi / 2 - tiltRad, // Open side up with tilt
      Random().nextDouble() * 0.4 - 0.2, // Small Y variation
      0,
    );
  }
  
  double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
  
  void reset() {
    _controller.reset();
    _boxState = null;
    _lidState = null;
    _slideOffStartPosition = null;
    _floorSlideSimX = null;
    _floorSlideSimZ = null;
    _hasLanded = false;
    _hasTriggeredHaptic = false;
    _squashScale = 1.0;
  }
  
  /// Get current squash scale for rendering (1.0 = normal, 0.85 = squashed)
  double get squashScale => _squashScale;
  
  void dispose() {
    _controller.dispose();
  }
}

/// State of a toppling object (box or lid)
class ToppleState {
  final v.Vector3 position;
  final v.Vector3 rotation;
  final v.Vector3 velocity;
  final Size size;
  final double opacity;
  final v.Vector3 targetPosition;
  final v.Vector3 targetRotation;
  
  ToppleState({
    required this.position,
    required this.rotation,
    required this.velocity,
    required this.size,
    required this.opacity,
    required this.targetPosition,
    required this.targetRotation,
  });
  
  ToppleState copyWith({
    v.Vector3? position,
    v.Vector3? rotation,
    v.Vector3? velocity,
    Size? size,
    double? opacity,
    v.Vector3? targetPosition,
    v.Vector3? targetRotation,
  }) {
    return ToppleState(
      position: position ?? this.position,
      rotation: rotation ?? this.rotation,
      velocity: velocity ?? this.velocity,
      size: size ?? this.size,
      opacity: opacity ?? this.opacity,
      targetPosition: targetPosition ?? this.targetPosition,
      targetRotation: targetRotation ?? this.targetRotation,
    );
  }
  
  /// Get transformation matrix for rendering
  Matrix4 get transformMatrix {
    return Matrix4.identity()
      ..translate(position.x, position.y, position.z)
      ..rotateX(rotation.x)
      ..rotateY(rotation.y)
      ..rotateZ(rotation.z);
  }
}

/// TOPPLE PAINTER
/// 
/// CustomPainter that renders the toppling box and lid
/// with Saturn ring comet trails during the fall.
class TopplePainter extends CustomPainter {
  final ToppleState boxState;
  final ToppleState? lidState;
  final double phase;
  final Color accentColor;
  final Matrix4 viewMatrix;
  final double zoom;
  final Offset screenCenter;
  final List<v.Vector3> boxTrailHistory;
  final List<v.Vector3> lidTrailHistory;
  
  TopplePainter({
    required this.boxState,
    this.lidState,
    required this.phase,
    required this.accentColor,
    required this.viewMatrix,
    required this.zoom,
    required this.screenCenter,
    this.boxTrailHistory = const [],
    this.lidTrailHistory = const [],
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    // Only draw during fall phase (before dissolve)
    if (phase >= 0.8) {
      // Draw dissolving objects with fade
      _drawDissolving(canvas, size);
      return;
    }
    
    // Draw Saturn ring trails during fall
    if (phase > 0.1 && phase < 0.5) {
      _drawSaturnTrail(canvas, boxTrailHistory, accentColor);
      if (lidState != null && lidTrailHistory.isNotEmpty) {
        _drawSaturnTrail(canvas, lidTrailHistory, Colors.orange);
      }
    }
    
    // Draw box
    _drawBox(canvas, boxState, accentColor);
    
    // Draw lid (if separated)
    if (lidState != null && phase > 0.25) {
      _drawLid(canvas, lidState!, Colors.orange);
    }
  }
  
  void _drawSaturnTrail(Canvas canvas, List<v.Vector3> history, Color color) {
    if (history.length < 2) return;
    
    // Project trail points to screen
    final screenPoints = history.map((p) {
      final transformed = viewMatrix.transform3(p);
      return Offset(
        screenCenter.dx + transformed.x * zoom,
        screenCenter.dy - transformed.y * zoom,
      );
    }).toList();
    
    // Draw tapering trail
    for (int i = 0; i < screenPoints.length - 1; i++) {
      final progress = i / screenPoints.length;
      final width = 15.0 * (1.0 - progress * 0.9); // 100% -> 10%
      final opacity = 0.7 * (1.0 - progress); // 70% -> 0%
      
      final paint = Paint()
        ..color = color.withOpacity(opacity * boxState.opacity)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      
      canvas.drawLine(screenPoints[i], screenPoints[i + 1], paint);
    }
  }
  
  void _drawBox(Canvas canvas, ToppleState state, Color color) {
    // Project box position to screen
    final screenPos = _projectToScreen(state.position);
    
    // Draw solid box representation
    final boxRect = Rect.fromCenter(
      center: screenPos,
      width: state.size.width * zoom * 0.5,
      height: state.size.height * zoom * 0.5,
    );
    
    // Glow
    final glowPaint = Paint()
      ..color = color.withOpacity(0.3 * state.opacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawRect(boxRect.inflate(10), glowPaint);
    
    // Box fill
    final fillPaint = Paint()
      ..color = color.withOpacity(0.8 * state.opacity);
    canvas.drawRect(boxRect, fillPaint);
    
    // Box outline
    final outlinePaint = Paint()
      ..color = Colors.white.withOpacity(0.9 * state.opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(boxRect, outlinePaint);
    
    // Draw "open" indication (U shape) when tilted
    if (state.rotation.x > 0.5) {
      final openPath = Path()
        ..moveTo(boxRect.left + 5, boxRect.top + 5)
        ..lineTo(boxRect.left + 5, boxRect.bottom - 5)
        ..lineTo(boxRect.right - 5, boxRect.bottom - 5)
        ..lineTo(boxRect.right - 5, boxRect.top + 5);
      
      final openPaint = Paint()
        ..color = Colors.black.withOpacity(0.5 * state.opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawPath(openPath, openPaint);
    }
  }
  
  void _drawLid(Canvas canvas, ToppleState state, Color color) {
    final screenPos = _projectToScreen(state.position);
    
    final lidRect = Rect.fromCenter(
      center: screenPos,
      width: state.size.width * zoom * 0.5,
      height: state.size.height * zoom * 0.5,
    );
    
    // Glow
    final glowPaint = Paint()
      ..color = color.withOpacity(0.3 * state.opacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawRect(lidRect.inflate(5), glowPaint);
    
    // Lid fill
    final fillPaint = Paint()
      ..color = color.withOpacity(0.7 * state.opacity);
    canvas.drawRect(lidRect, fillPaint);
    
    // Lid outline
    final outlinePaint = Paint()
      ..color = Colors.white.withOpacity(0.8 * state.opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(lidRect, outlinePaint);
  }
  
  void _drawDissolving(Canvas canvas, Size size) {
    // Draw with gradient transparency fade
    final dissolveProgress = (phase - 0.8) / 0.2;
    
    // Box with dissolve shader
    _drawBox(canvas, boxState, accentColor);
    
    if (lidState != null) {
      _drawLid(canvas, lidState!, Colors.orange);
    }
  }
  
  Offset _projectToScreen(v.Vector3 worldPos) {
    final transformed = viewMatrix.transform3(worldPos);
    return Offset(
      screenCenter.dx + transformed.x * zoom,
      screenCenter.dy - transformed.y * zoom,
    );
  }
  
  @override
  bool shouldRepaint(TopplePainter oldDelegate) => true;
}
