// Hover motion for a tote waiting to be docked: buoyant, a little bouncy,
// like a boat tied at a dock or a hovering craft in a game (motion only).
//
//   arrival   underdamped spring to the mooring point (overshoot, ~2 bounces)
//   bob       two mixed sines so it never looks mechanical
//   sway      pitch/roll lagging the bob (hull rocking), slow yaw drift
//   tug       every ~1.5 s a bigger nudge toward the dock slot ("place me")
//   release   restartFrom() springs it back with the same bouncy overshoot
//
// +Y is DOWN in world space; units are millimetres; time in seconds.
import 'dart:math';

import 'package:vector_math/vector_math_64.dart';

class HoverPose {
  final Vector3 position;
  final Quaternion rotation;
  final double bob; // world mm, + = lower (for the shadow)
  final double tug; // 0..1 pulse

  const HoverPose(this.position, this.rotation, this.bob, this.tug);
}

class HoverMotion {
  static const double zeta = 0.35; // damping ratio (bouncy, settles in ~2 bounces)
  static const double omega = 2 * pi * 1.6; // natural frequency (rad/s)

  static const double bobAmp1 = 38, bobHz1 = 0.9;
  static const double bobAmp2 = 14, bobHz2 = 0.37;
  static const double rollDeg = 3.5, pitchDeg = 3.0, yawDeg = 2.0, yawHz = 0.21;
  static const double tugAmp = 45, tugEvery = 1.5, tugLen = 0.5, tugAfter = 1.2;

  Vector3 mooring;
  Vector3 dockPoint;
  final int seed;
  Vector3 _from;
  double _t0;
  late final double _p1, _p2, _p3;

  HoverMotion({
    required this.mooring,
    required this.dockPoint,
    required Vector3 from,
    required double t0,
    this.seed = 0,
  })  : _from = from.clone(),
        _t0 = t0 {
    final r = Random(seed);
    _p1 = r.nextDouble() * 2 * pi;
    _p2 = r.nextDouble() * 2 * pi;
    _p3 = r.nextDouble() * 2 * pi;
  }

  /// Start a new arrival (e.g. after the user lets go off-slot).
  void restartFrom(Vector3 from, double t) {
    _from = from.clone();
    _t0 = t;
  }

  /// Normalised step response of an underdamped spring, x(0)=1, v(0)=0.
  static double springResponse(double tau) {
    if (tau <= 0) return 1;
    final wd = omega * sqrt(1 - zeta * zeta);
    return exp(-zeta * omega * tau) * (cos(wd * tau) + (zeta / sqrt(1 - zeta * zeta)) * sin(wd * tau));
  }

  /// Spring-only position (no bob/tug); used by tests and the shadow.
  Vector3 springPositionAt(double t) => mooring + (_from - mooring) * springResponse(t - _t0);

  HoverPose poseAt(double t) {
    final tau = max(0.0, t - _t0);
    final pos = springPositionAt(t);

    // Bob and sway fade in as the arrival settles.
    final k = _ramp((tau - 0.15) / 0.6);
    final a1 = 2 * pi * bobHz1 * tau + _p1;
    final a2 = 2 * pi * bobHz2 * tau + _p2;
    final bob = (bobAmp1 * sin(a1) + bobAmp2 * sin(a2)) * k;

    // Tug toward the dock every tugEvery seconds once settled.
    double tug = 0;
    if (tau > tugAfter) {
      final ph = (tau - tugAfter) % tugEvery;
      if (ph < tugLen) tug = pow(sin(pi * ph / tugLen), 2).toDouble();
    }
    var toDock = dockPoint - mooring;
    if (toDock.length2 > 1e-6) toDock.normalize();

    final p = pos + Vector3(0, bob, 0) + toDock * (tugAmp * tug * k);

    const d2r = pi / 180;
    final roll = rollDeg * d2r * sin(a1 - pi / 2) * k;
    final pitch = (pitchDeg * d2r * sin(a2 - pi / 2) + 4 * d2r * tug * (toDock.y.sign == 0 ? 1 : toDock.y.sign)) * k;
    final yaw = yawDeg * d2r * sin(2 * pi * yawHz * tau + _p3) * k;
    final q = Quaternion.axisAngle(Vector3(0, 1, 0), yaw) *
        Quaternion.axisAngle(Vector3(1, 0, 0), pitch) *
        Quaternion.axisAngle(Vector3(0, 0, 1), roll);
    return HoverPose(p, q, bob, tug * k);
  }

  static double _ramp(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}

/// Mooring point for a slot: in front of the rack and a little above the
/// slot, so the ghost slot stays visible behind/below the hovering tote.
Vector3 mooringFor(Vector3 slotCenter, Vector3 toteSize) =>
    slotCenter + Vector3(0, -toteSize.y * 0.55, -(toteSize.z + 220));
