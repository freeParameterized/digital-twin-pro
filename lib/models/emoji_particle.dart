import 'dart:math';
import 'dart:ui' show Offset; // For camera pan tracking
import 'package:vector_math/vector_math_64.dart';

/// "POLARIZED ELECTRON" PHYSICS: Ice Slide + Screech Stop
/// 
/// THE "SPEED" LOGIC:
/// - INERTIA: Emojis remain STATIONARY when bin is still
/// - ICE SLIDE: During movement, emojis slide on "simulated ice" with nearly ZERO friction
/// - SCREECH STOP: When bin docks/stops, apply sudden HIGH friction that brings them 
///   to a halt after a brief, momentum-heavy slide
/// - FLING: Exaggerated "throw" based on speed of bin swap
/// 
/// Coordinate System:
/// - Normalized 0.0 to 1.0 relative to tote interior
/// - (0.5, 0.5, 0.0) = Center floor of tote
class ToteContentState {
  final String char; // Emoji character
  
  // Position: Local coordinates relative to tote floor/walls (normalized 0-1)
  double x;
  double y; // Horizontal depth (front-back)
  double z; // Vertical (0 = floor, 1 = top) - MINIMAL Z, stay grounded
  
  // Velocity for inertia simulation
  double vx;
  double vy;
  double vz;
  
  // Previous position for Verlet integration
  double _prevX;
  double _prevY;
  double _prevZ;
  
  // POLARIZED ELECTRON STATE
  bool _isSliding = false; // True when bin is moving (ice mode)
  double _screechTimer = 0; // Timer for screech stop effect
  
  // AIR HOCKEY PHYSICS CONSTANTS
  // Key: HIGH friction when stopped, LOW friction when sliding, MINIMAL bounce
  static const double restitution = 0.25; // LOW bounce - quick settle
  static const double iceFriction = 0.985; // Low friction during slide
  static const double screechFriction = 0.70; // HIGH friction for quick stop
  static const double stoppedFriction = 0.50; // VERY HIGH friction when stationary
  static const double wallRestitution = 0.40; // Low wall bounce
  static const double radius = 0.08; // Normalized radius
  static const double gravity = 1.2; // Higher gravity for quick settle
  static const double screechDuration = 0.15; // 150ms screech (faster stop)
  
  // Velocity threshold for "stopped" state
  static const double stopThreshold = 0.02;
  
  // Random generator for erratic "spice"
  static final Random _rng = Random();
  
  ToteContentState({
    required this.char,
    this.x = 0.5,
    this.y = 0.5,
    this.z = 0.1, // Start near floor - STAY GROUNDED
    this.vx = 0,
    this.vy = 0,
    this.vz = 0,
  }) : _prevX = x,
       _prevY = y,
       _prevZ = z;
  
  /// POLARIZED ELECTRON PHYSICS: Ice slide + screech stop
  void updatePhysics(double dt, {Vector3? impulse, bool binIsMoving = false}) {
    // Track sliding state
    if (binIsMoving && !_isSliding) {
      _isSliding = true;
      _screechTimer = 0;
    } else if (!binIsMoving && _isSliding) {
      // Bin stopped - start screech timer
      _screechTimer += dt;
      if (_screechTimer > screechDuration) {
        _isSliding = false;
        _screechTimer = 0;
      }
    }
    
    // Apply impulse if provided (from camera pan, slot movement)
    if (impulse != null) {
      vx += impulse.x;
      vy += impulse.y;
      vz += impulse.z;
      _isSliding = true; // Start sliding on impulse
      _screechTimer = 0;
    }
    
    // LOW GRAVITY: 1/3 earth gravity for "hoppy" feel
    vz -= gravity * dt;
    
    // AIR HOCKEY FRICTION: Ice slide -> Screech stop -> Dead stop
    double currentFriction;
    double speed = sqrt(vx * vx + vy * vy);
    
    if (_isSliding && _screechTimer == 0) {
      // ICE MODE: Low friction during active movement
      currentFriction = iceFriction;
      // Tiny random drift only if moving fast
      if (speed > 0.1) {
        vx += (_rng.nextDouble() - 0.5) * 0.01;
        vy += (_rng.nextDouble() - 0.5) * 0.01;
      }
    } else if (_screechTimer > 0) {
      // SCREECH STOP: Rapidly increasing friction (the "thud")
      double screechProgress = _screechTimer / screechDuration;
      // Exponential friction ramp for quick deceleration
      currentFriction = iceFriction - (iceFriction - screechFriction) * (screechProgress * screechProgress);
    } else {
      // STATIONARY: Maximum friction - KILL all velocity
      currentFriction = stoppedFriction;
    }
    
    // Apply friction
    vx *= currentFriction;
    vy *= currentFriction;
    vz *= 0.95; // Strong vertical damping
    
    // HARD STOP: If below threshold, kill velocity completely
    if (speed < stopThreshold && !_isSliding) {
      vx = 0;
      vy = 0;
    }
    
    // Store previous position
    _prevX = x;
    _prevY = y;
    _prevZ = z;
    
    // Update position
    x += vx * dt;
    y += vy * dt;
    z += vz * dt;
    
    // WALL COLLISIONS with HIGH RESTITUTION bounce
    // X walls (left/right)
    if (x < radius) {
      x = radius;
      vx = -vx * wallRestitution;
      vy *= 0.95;
    } else if (x > 1.0 - radius) {
      x = 1.0 - radius;
      vx = -vx * wallRestitution;
      vy *= 0.95;
    }
    
    // Y walls (front/back)
    if (y < radius) {
      y = radius;
      vy = -vy * wallRestitution;
      vx *= 0.95;
    } else if (y > 1.0 - radius) {
      y = 1.0 - radius;
      vy = -vy * wallRestitution;
      vx *= 0.95;
    }
    
    // FLOOR COLLISION = Air Hockey "Thud"
    if (z < radius) {
      z = radius;
      
      // MINIMAL BOUNCE - quick settle to floor
      if (vz < -0.15) {
        // Small bounce, no random bonus
        vz = -vz * restitution;
        // Kill bounce if it's tiny
        if (vz < 0.05) vz = 0;
      } else {
        // Below threshold = instant stop
        vz = 0;
      }
      
      // Floor friction (additional to air friction)
      vx *= 0.92;
      vy *= 0.92;
    }
    
    // Ceiling (rare)
    if (z > 1.0 - radius) {
      z = 1.0 - radius;
      vz = -vz * 0.5;
    }
  }
  
  /// EXAGGERATED FLING: Apply 1.8x inverse force when bin moves
  /// 
  /// "Speed" Effect: When bin stops moving, emojis FLY forward
  /// Greater speed = exponentially higher inertia
  void applyInertiaImpulse(Vector3 containerMovement) {
    // EXAGGERATED SCALAR: 1.8x multiplier for violent throw
    double flingMultiplier = 1.8;
    
    // Exponential scaling: faster movement = more dramatic effect
    double speed = containerMovement.length;
    if (speed > 0.5) flingMultiplier = 2.2; // Even more dramatic at high speed
    
    // Inverse of container movement = emoji slides opposite direction
    vx -= containerMovement.x * 0.02 * flingMultiplier;
    vy -= containerMovement.y * 0.02 * flingMultiplier;
    vz -= containerMovement.z * 0.005 * flingMultiplier;
    
    // Add random "tumble" for organic feel
    vx += (_rng.nextDouble() - 0.5) * 0.1;
    vy += (_rng.nextDouble() - 0.5) * 0.1;
  }
  
  /// Check if content is at rest (for optimization)
  bool get isAtRest {
    double speed = sqrt(vx * vx + vy * vy + vz * vz);
    return speed < 0.005 && z <= radius + 0.01;
  }
  
  /// Convert to world coordinates for rendering
  Vector3 toWorldCoords(Vector3 toteSize) {
    return Vector3(
      (x - 0.5) * toteSize.x * 0.9,
      (y - 0.5) * toteSize.z * 0.9,
      (z - 0.5) * toteSize.y * 0.9,
    );
  }
  
  /// Reset to random position (for resetPhysics hook)
  void reset(Random rng) {
    x = 0.2 + rng.nextDouble() * 0.6;
    y = 0.2 + rng.nextDouble() * 0.6;
    z = 0.5 + rng.nextDouble() * 0.3; // Start mid-height to drop
    vx = (rng.nextDouble() - 0.5) * 0.5;
    vy = (rng.nextDouble() - 0.5) * 0.5;
    vz = 0;
    _prevX = x;
    _prevY = y;
    _prevZ = z;
  }
  
  /// Clone for state preservation
  ToteContentState clone() => ToteContentState(
    char: char,
    x: x,
    y: y,
    z: z,
    vx: vx,
    vy: vy,
    vz: vz,
  );
}

/// HEAP STORAGE: Global persistent emoji physics state
/// 
/// JUICED PHYSICS FEATURES:
/// - Survives navigation (emojis stay where they landed)
/// - Exaggerated fling on bin swap (1.8x multiplier)
/// - Camera pan impulse for immersion
/// - Physics continues during camera transitions (ZERO LATENCY)
class PersistentEmojiPhysics {
  static final Map<String, List<ToteContentState>> _contentStates = {};
  static Offset _lastCameraPan = Offset.zero;
  static double _lastCameraZoom = 1.0;
  static Vector3 _binVelocity = Vector3.zero(); // Track bin movement for "throw" calc
  
  /// Get or create content state for a tote
  static List<ToteContentState> getOrCreate(String toteId, String emojis) {
    if (!_contentStates.containsKey(toteId)) {
      _contentStates[toteId] = _initializeContents(emojis);
    }
    return _contentStates[toteId]!;
  }
  
  /// Initialize with emoji drop-in effect
  static List<ToteContentState> _initializeContents(String emojis) {
    final rng = Random();
    final List<ToteContentState> contents = [];
    
    // Parse emoji string into individual characters
    final chars = emojis.runes.map((r) => String.fromCharCode(r)).toList();
    
    for (int i = 0; i < chars.length && i < 30; i++) {
      final content = ToteContentState(
        char: chars[i],
        x: 0.2 + rng.nextDouble() * 0.6,
        y: 0.2 + rng.nextDouble() * 0.6,
        z: 0.6 + rng.nextDouble() * 0.3, // Start above floor to drop
      );
      // Small random initial velocity for drop spread
      content.vx = (rng.nextDouble() - 0.5) * 0.4;
      content.vy = (rng.nextDouble() - 0.5) * 0.4;
      contents.add(content);
    }
    
    return contents;
  }
  
  /// ZERO LATENCY: Update all physics (continues during camera transitions)
  static void updateAll(double dt) {
    for (var contents in _contentStates.values) {
      for (var content in contents) {
        content.updatePhysics(dt);
      }
    }
    
    // Decay bin velocity over time
    _binVelocity *= 0.9;
  }
  
  /// Apply impulse from camera movement - EXAGGERATED for "speed" effect
  static void applyCameraImpulse(Offset newPan, double newZoom, List<String> visibleToteIds) {
    // Calculate camera delta
    final panDelta = newPan - _lastCameraPan;
    final zoomDelta = newZoom - _lastCameraZoom;
    
    // Calculate movement speed for exponential scaling
    double speed = panDelta.distance;
    
    // EXAGGERATED IMPULSE: Higher multiplier, lower threshold
    if (speed > 2 || zoomDelta.abs() > 0.02) {
      // Exponential scaling: faster camera = more dramatic effect
      double speedMultiplier = 1.0 + (speed / 50.0).clamp(0, 2.0);
      
      final impulse = Vector3(
        panDelta.dx * 0.001 * speedMultiplier,
        panDelta.dy * 0.001 * speedMultiplier,
        zoomDelta * 0.15,
      );
      
      for (var toteId in visibleToteIds) {
        if (_contentStates.containsKey(toteId)) {
          for (var content in _contentStates[toteId]!) {
            content.applyInertiaImpulse(impulse);
          }
        }
      }
    }
    
    _lastCameraPan = newPan;
    _lastCameraZoom = newZoom;
  }
  
  /// EXAGGERATED FLING: Apply "throw" force when bin moves/stops
  /// 
  /// "Speed" Movie Effect:
  /// - Greater speed = exponentially higher inertia
  /// - Emojis fly forward when bin stops
  static void applyToteMovementImpulse(String toteId, Vector3 movement) {
    if (_contentStates.containsKey(toteId)) {
      // Track bin velocity for "throw" calculation
      _binVelocity = movement;
      
      // EXAGGERATED: 1.8x to 2.2x multiplier based on speed
      double speed = movement.length;
      double flingMultiplier = speed > 100 ? 2.2 : 1.8;
      
      final impulse = movement * -0.025 * flingMultiplier;
      
      for (var content in _contentStates[toteId]!) {
        content.applyInertiaImpulse(impulse);
      }
    }
  }
  
  /// Apply "throw" force when bin STOPS moving (deceleration fling)
  static void applyDecelerationFling(String toteId) {
    if (_contentStates.containsKey(toteId) && _binVelocity.length > 10) {
      // When bin stops suddenly, contents fly forward with stored momentum
      for (var content in _contentStates[toteId]!) {
        content.applyInertiaImpulse(_binVelocity * -0.03);
      }
    }
  }
  
  /// SETTINGS HOOK: Reset all physics states (drop emojis fresh)
  static void resetPhysics() {
    final rng = Random();
    for (var entry in _contentStates.entries) {
      for (var content in entry.value) {
        content.reset(rng);
      }
    }
  }
  
  /// Clear state for a specific tote (when contents change)
  static void clearTote(String toteId) {
    _contentStates.remove(toteId);
  }
  
  /// Clear all state (for logout/reset)
  static void clearAll() {
    _contentStates.clear();
    _lastCameraPan = Offset.zero;
    _lastCameraZoom = 1.0;
    _binVelocity = Vector3.zero();
  }
  
  /// Check if tote has persistent state
  static bool hasState(String toteId) => _contentStates.containsKey(toteId);
  
  /// Debug: Get total content count
  static int get totalContentCount => 
    _contentStates.values.fold(0, (sum, list) => sum + list.length);
}

/// JUICED PHYSICS: "Speed" Movie Style Emoji Particle
/// 
/// KEY FEATURES:
/// - 2D floor plane reference (emojis SLIDE, minimal float)
/// - 90% energy retention (BOUNCY hops)
/// - 0.98 friction (FRICTIONLESS skating rink)
/// - 1/3 earth gravity (moon hops)
/// - Erratic per-frame jitter (no robotic movement)
class EmojiParticle {
  final String char;
  Vector3 pos; 
  Vector3 vel;
  
  // ~4 inch diameter = ~100mm in world space
  double radius = 50.0;
  
  // JUICED PHYSICS CONSTANTS
  static const double bounceRestitution = 0.90; // 90% energy = BOUNCY
  static const double floorRestitution = 0.85; // Strong floor bounce
  static const double friction = 0.98; // FRICTIONLESS SLIDE
  static const double airResistance = 0.998; // Minimal drag
  
  // Random for erratic spice
  static final Random _rng = Random();

  EmojiParticle({required this.char}) 
      : pos = Vector3.zero(), 
        vel = Vector3.zero();

  /// Initialize particle with random spawn position at top of box
  void randomize(Random rng, Vector3 boxSize) {
    pos = Vector3(
      (rng.nextDouble() - 0.5) * boxSize.x * 0.5,
      boxSize.y * 0.35,
      (rng.nextDouble() - 0.5) * boxSize.z * 0.5,
    );
    
    vel = Vector3(
      (rng.nextDouble() - 0.5) * 10.0,
      (rng.nextDouble() - 0.5) * 5.0,
      (rng.nextDouble() - 0.5) * 10.0,
    );
  }

  /// JUICED PHYSICS: "Speed" movie sliding and bouncing
  void update(Vector3 boxSize, Vector3 gravity) {
    // 1. Apply LOW GRAVITY (moon hops - 1/3 normal)
    vel += gravity * 0.33;
    
    // 2. ERRATIC SPICE: Small random jitter (prevents robotic movement)
    vel.x += (_rng.nextDouble() - 0.5) * 0.3;
    vel.z += (_rng.nextDouble() - 0.5) * 0.3;
    
    // 3. Minimal air resistance
    vel *= airResistance;
    
    // 4. Update position
    pos += vel;

    // 5. Collision Physics
    double halfX = (boxSize.x / 2) - radius;
    double halfY = (boxSize.y / 2) - radius;
    double halfZ = (boxSize.z / 2) - radius;

    // X walls - HIGH BOUNCE
    if (pos.x.abs() > halfX) { 
      pos.x = halfX * pos.x.sign; 
      vel.x *= -bounceRestitution;
      vel.y *= 0.95; // Minimal wall friction
      vel.z *= 0.95;
    }
    
    // Y bounds - FLOOR (2D reference plane)
    if (pos.y < -halfY) { 
      pos.y = -halfY;
      
      // BOUNCY HOP with random variance
      if (vel.y < -0.5) {
        double hopBonus = _rng.nextDouble() * 2.0; // Random hop height
        vel.y = (-vel.y * floorRestitution) + hopBonus;
      } else {
        vel.y = 0; // Stay grounded
      }
      
      // FRICTIONLESS SLIDE (0.98 = skating rink)
      vel.x *= friction;
      vel.z *= friction;
    }
    if (pos.y > halfY) { 
      pos.y = halfY;
      vel.y *= -0.5;
    }
    
    // Z walls - HIGH BOUNCE
    if (pos.z.abs() > halfZ) { 
      pos.z = halfZ * pos.z.sign; 
      vel.z *= -bounceRestitution;
      vel.x *= 0.95;
      vel.y *= 0.95;
    }
  }

  /// EXAGGERATED FLING: 1.8x impulse multiplier
  void applyImpulse(Vector3 impulse) {
    vel += impulse * 1.8;
    
    // Add random tumble for organic feel
    vel.x += (_rng.nextDouble() - 0.5) * 2.0;
    vel.z += (_rng.nextDouble() - 0.5) * 2.0;
  }
  
  bool get isAtRest => vel.length < 0.3;
}
