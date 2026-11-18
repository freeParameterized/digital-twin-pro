// Merge choreography: a pure function of time (seconds) -> poses.
//
//   lift        both totes slide out of their slots toward the viewer
//   vortex      Saturn-ring tornado: orbit the midpoint on a tilted ring,
//               swinging out then converging (r shrinks) while the angular
//               speed keeps increasing (theta ~ u^3) and the ring rises
//   impact      smash together: flash + shockwave + shake
//   obliterate  donor is gone (debris sim takes over); survivor recoils and
//               spins down to upright
//   hover       handed to HoverMotion
//
// +Y is DOWN in world space (row 0 = top shelf); -Z is toward the viewer.
import 'dart:math';

import 'package:vector_math/vector_math_64.dart';

enum MergePhase { lift, vortex, impact, obliterate, hover }

class MergeTiming {
  static const double lift = 0.35;
  static const double vortex = 1.30;
  static const double impact = 0.15;
  static const double obliterate = 1.20;

  static const double vortexStart = lift;
  static const double impactStart = lift + vortex; // 1.65
  static const double obliterateStart = impactStart + impact; // 1.80
  static const double hoverStart = obliterateStart + obliterate; // 3.00
}

class MergeSetup {
  final Vector3 donorStart; // tote centres in their slots
  final Vector3 survivorStart;
  final Vector3 toteSize;
  final int seed;

  /// Full turns of the ring during the vortex.
  final double turns;

  /// Self-spin turns of each tote during the vortex.
  final double spinTurns;

  /// Ring tilt (radians) so the ring reads as an ellipse from the front.
  final double tilt;

  MergeSetup({
    required this.donorStart,
    required this.survivorStart,
    required this.toteSize,
    this.seed = 0,
    this.turns = 2.25,
    this.spinTurns = 3.0,
    this.tilt = 0.5,
  });

  double get liftDepth => toteSize.z + 150;
  Vector3 get donorLifted => donorStart + Vector3(0, -40, -liftDepth);
  Vector3 get survivorLifted => survivorStart + Vector3(0, -40, -liftDepth);
  Vector3 get liftedMid => (donorLifted + survivorLifted) * 0.5;

  /// Contact radius: totes touch side by side.
  double get contactRadius => toteSize.x * 0.55;
  double get startRadius => (donorLifted - liftedMid).length;
  double get peakRadius => max(startRadius, toteSize.x * 1.4);

  /// How high the tornado climbs (world -Y).
  double get rise => toteSize.y * 0.6;

  /// Ring basis: e1 points from the midpoint to the donor; e2 completes a
  /// plane that lies mostly in depth, tilted toward vertical.
  (Vector3, Vector3) get ringBasis {
    var e1 = donorLifted - liftedMid;
    if (e1.length2 < 1e-6) e1 = Vector3(1, 0, 0);
    e1.normalize();
    final depth = Vector3(0, 0, -1);
    var e2 = depth - e1 * depth.dot(e1);
    if (e2.length2 < 1e-6) e2 = Vector3(0, -1, 0) - e1 * (-e1.y);
    e2.normalize();
    var up = Vector3(0, -1, 0) - e1 * (-e1.y);
    up = up - e2 * up.dot(e2);
    if (up.length2 > 1e-6) {
      up.normalize();
      e2 = (e2 * cos(tilt) + up * sin(tilt))..normalize();
    }
    return (e1, e2);
  }

  Vector3 get impactPoint => liftedMid + Vector3(0, -rise, 0);
}

class MergeFrame {
  final MergePhase phase;
  final double phaseT; // 0..1 within the phase
  final Vector3 donorPos;
  final Vector3 survivorPos;
  final Quaternion donorRot;
  final Quaternion survivorRot;
  final bool donorAlive;

  // Vortex visuals
  final Vector3 ringCenter;
  final Vector3 e1, e2;
  final double ringRadius;
  final double ringAngle;
  final double ringIntensity; // 0..1 (fades in during vortex, out after impact)

  // Impact visuals
  final double flash; // 0..1
  final double shockRadius; // world mm, 0 = none
  final double shockAlpha;
  final double shakeX, shakeY; // screen px

  const MergeFrame({
    required this.phase,
    required this.phaseT,
    required this.donorPos,
    required this.survivorPos,
    required this.donorRot,
    required this.survivorRot,
    required this.donorAlive,
    required this.ringCenter,
    required this.e1,
    required this.e2,
    required this.ringRadius,
    required this.ringAngle,
    required this.ringIntensity,
    required this.flash,
    required this.shockRadius,
    required this.shockAlpha,
    required this.shakeX,
    required this.shakeY,
  });
}

double _smooth(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _easeOutCubic(double x) {
  final t = 1 - x.clamp(0.0, 1.0);
  return 1 - t * t * t;
}

double _easeInCubic(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * t;
}

/// Ring radius during the vortex, u in 0..1: swing out to the peak in the
/// first quarter, then converge as (1-u')^2 to the contact radius.
double vortexRadius(MergeSetup s, double u) {
  u = u.clamp(0.0, 1.0);
  if (u < 0.25) {
    return s.startRadius + (s.peakRadius - s.startRadius) * _smooth(u / 0.25);
  }
  final v = (u - 0.25) / 0.75;
  return s.contactRadius + (s.peakRadius - s.contactRadius) * (1 - v) * (1 - v);
}

/// Ring angle: theta = 2*pi*turns*u^3, so angular speed grows ~u^2.
double vortexAngle(MergeSetup s, double u) => 2 * pi * s.turns * pow(u.clamp(0.0, 1.0), 3);

double _spin(MergeSetup s, double u) => 2 * pi * s.spinTurns * u * u;

Quaternion _spinQuat(double yaw, double tilt) =>
    Quaternion.axisAngle(Vector3(0, 1, 0), yaw) * Quaternion.axisAngle(Vector3(0, 0, 1), tilt);

MergeFrame mergeFrameAt(MergeSetup s, double t) {
  final (e1, e2) = s.ringBasis;
  final mid = s.liftedMid;
  final zeroQ = Quaternion.identity();

  double shakeX = 0, shakeY = 0;
  final ts = t - MergeTiming.impactStart;
  if (ts >= 0 && ts < 0.4) {
    final amp = 6.0 * pow(1 - ts / 0.4, 2);
    shakeX = amp * sin(ts * 95 + s.seed);
    shakeY = amp * cos(ts * 71 + s.seed * 0.5);
  }

  // ---------------------------------------------------------------- lift
  if (t < MergeTiming.vortexStart) {
    final w = t / MergeTiming.lift;
    final k = _easeOutCubic(w);
    return MergeFrame(
      phase: MergePhase.lift,
      phaseT: w,
      donorPos: s.donorStart + (s.donorLifted - s.donorStart) * k,
      survivorPos: s.survivorStart + (s.survivorLifted - s.survivorStart) * k,
      donorRot: zeroQ,
      survivorRot: zeroQ,
      donorAlive: true,
      ringCenter: mid,
      e1: e1,
      e2: e2,
      ringRadius: s.startRadius,
      ringAngle: 0,
      ringIntensity: 0.25 * k,
      flash: 0,
      shockRadius: 0,
      shockAlpha: 0,
      shakeX: 0,
      shakeY: 0,
    );
  }

  // -------------------------------------------------------------- vortex
  if (t < MergeTiming.impactStart) {
    final u = (t - MergeTiming.vortexStart) / MergeTiming.vortex;
    final r = vortexRadius(s, u);
    final th = vortexAngle(s, u);
    final c = mid + Vector3(0, -s.rise * _smooth(u), 0);
    final dir = e1 * cos(th) + e2 * sin(th);
    final spin = _spin(s, u);
    final wobble = 0.35 * sin(pi * u);
    return MergeFrame(
      phase: MergePhase.vortex,
      phaseT: u,
      donorPos: c + dir * r,
      survivorPos: c - dir * r,
      donorRot: _spinQuat(spin, wobble),
      survivorRot: _spinQuat(-spin, -wobble),
      donorAlive: true,
      ringCenter: c,
      e1: e1,
      e2: e2,
      ringRadius: r,
      ringAngle: th,
      ringIntensity: 0.25 + 0.75 * _smooth(u),
      flash: 0,
      shockRadius: 0,
      shockAlpha: 0,
      shakeX: 0,
      shakeY: 0,
    );
  }

  final thEnd = vortexAngle(s, 1);
  final dirEnd = e1 * cos(thEnd) + e2 * sin(thEnd);
  final spinEnd = _spin(s, 1);
  final ip = s.impactPoint;

  // -------------------------------------------------------------- impact
  if (t < MergeTiming.obliterateStart) {
    final w = (t - MergeTiming.impactStart) / MergeTiming.impact;
    final r = s.contactRadius * (1 - 0.85 * _easeInCubic(w));
    return MergeFrame(
      phase: MergePhase.impact,
      phaseT: w,
      donorPos: ip + dirEnd * r,
      survivorPos: ip - dirEnd * r,
      donorRot: _spinQuat(spinEnd, 0),
      survivorRot: _spinQuat(-spinEnd, 0),
      donorAlive: true,
      ringCenter: ip,
      e1: e1,
      e2: e2,
      ringRadius: r,
      ringAngle: thEnd,
      ringIntensity: 1.0,
      flash: sin(pi * w * 0.5), // ramps to full at contact
      shockRadius: s.contactRadius * (1 + w),
      shockAlpha: 1.0,
      shakeX: shakeX,
      shakeY: shakeY,
    );
  }

  // ----------------------------------------------------------- obliterate
  final survivorFinalSpin = _uprightTarget(-spinEnd);
  if (t < MergeTiming.hoverStart) {
    final w = (t - MergeTiming.obliterateStart) / MergeTiming.obliterate;
    final recoil = s.contactRadius * 0.9 * sin(pi * min(1.0, w * 1.6)) * exp(-2.2 * w);
    final yaw = -spinEnd + (survivorFinalSpin - -spinEnd) * _easeOutCubic(w);
    return MergeFrame(
      phase: MergePhase.obliterate,
      phaseT: w,
      donorPos: ip,
      survivorPos: ip - dirEnd * (s.contactRadius * 0.15 + recoil),
      donorRot: zeroQ,
      survivorRot: _spinQuat(yaw, 0),
      donorAlive: false,
      ringCenter: ip,
      e1: e1,
      e2: e2,
      ringRadius: s.contactRadius * (1 + 2.5 * w),
      ringAngle: thEnd + w * 2,
      ringIntensity: (1 - w) * (1 - w),
      flash: (1 - _easeOutCubic(w * 2.5)).clamp(0.0, 1.0),
      shockRadius: s.contactRadius * (2 + 6 * _easeOutCubic(w)),
      shockAlpha: (1 - w).clamp(0.0, 1.0),
      shakeX: shakeX,
      shakeY: shakeY,
    );
  }

  // ---------------------------------------------------------------- hover
  return MergeFrame(
    phase: MergePhase.hover,
    phaseT: 0,
    donorPos: ip,
    survivorPos: survivorRestPos(s),
    donorRot: zeroQ,
    survivorRot: zeroQ,
    donorAlive: false,
    ringCenter: ip,
    e1: e1,
    e2: e2,
    ringRadius: 0,
    ringAngle: 0,
    ringIntensity: 0,
    flash: 0,
    shockRadius: 0,
    shockAlpha: 0,
    shakeX: 0,
    shakeY: 0,
  );
}

/// Where the survivor ends the obliterate phase (start of the hover).
Vector3 survivorRestPos(MergeSetup s) {
  final thEnd = vortexAngle(s, 1);
  final dirEnd = s.ringBasis.$1 * cos(thEnd) + s.ringBasis.$2 * sin(thEnd);
  // recoil term is ~0 at w = 1 (sin(pi) * e^-2.2)
  return s.impactPoint - dirEnd * (s.contactRadius * 0.15);
}

/// Nearest multiple of 2*pi at least half a turn beyond [yaw] (in the
/// direction of travel), so the spin-down always ends upright.
double _uprightTarget(double yaw) {
  const tau = 2 * pi;
  if (yaw >= 0) return (((yaw + pi) / tau).ceil()) * tau;
  return (((yaw - pi) / tau).floor()) * tau;
}
