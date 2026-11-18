// Tiny rigid-body sim for organizer debris (tote panels, lid).
// World units are millimetres; +Y points DOWN (row 0 is the top shelf),
// so gravity is +Y and the floor is the plane y = floorY.
// Pure Dart (vector_math only) so it is unit-testable and deterministic.
import 'dart:math';
import 'dart:ui' show Color;

import 'package:vector_math/vector_math_64.dart';

class RigidBox {
  Vector3 position; // centre of mass
  Quaternion rotation;
  Vector3 velocity;
  Vector3 angularVelocity; // world space, rad/s
  final Vector3 size; // full extents
  final Color color;
  final double mass;
  double opacity = 1.0;
  bool sleeping = false;
  bool touchedFloor = false;

  RigidBox({
    required this.position,
    required this.rotation,
    required this.size,
    required this.color,
    Vector3? velocity,
    Vector3? angularVelocity,
    this.mass = 1.0,
  })  : velocity = velocity ?? Vector3.zero(),
        angularVelocity = angularVelocity ?? Vector3.zero();

  /// Body-space inverse inertia diagonal of a solid box.
  Vector3 get _invInertiaBody {
    final w2 = size.x * size.x, h2 = size.y * size.y, d2 = size.z * size.z;
    return Vector3(12 / (mass * (h2 + d2)), 12 / (mass * (w2 + d2)), 12 / (mass * (w2 + h2)));
  }

  Matrix3 get _invInertiaWorld {
    final r = rotation.asRotationMatrix();
    final i = _invInertiaBody;
    final d = Matrix3.zero()..setDiagonal(i);
    return r.multiplied(d).multiplied(r.transposed());
  }

  List<Vector3> get localCorners {
    final h = size * 0.5;
    return [
      for (final sx in [-1.0, 1.0])
        for (final sy in [-1.0, 1.0])
          for (final sz in [-1.0, 1.0]) Vector3(h.x * sx, h.y * sy, h.z * sz),
    ];
  }

  List<Vector3> get worldCorners => [for (final c in localCorners) position + rotation.rotated(c)];
}

class DebrisWorld {
  final double floorY;
  final double gravity; // mm/s^2
  final double restitution;
  final double friction;
  final List<RigidBox> bodies = [];
  static const double _dt = 1 / 240.0;
  double _accum = 0;

  DebrisWorld({
    required this.floorY,
    this.gravity = 9810 * 1.35, // a touch heavier than real: reads snappier on a phone
    this.restitution = 0.28,
    this.friction = 0.55,
  });

  /// Advance by [dt] seconds using fixed sub-steps (frame-rate independent).
  void step(double dt) {
    _accum += dt.clamp(0.0, 0.1);
    while (_accum >= _dt) {
      _substep(_dt);
      _accum -= _dt;
    }
  }

  bool get allSleeping => bodies.every((b) => b.sleeping);

  void _substep(double h) {
    for (final b in bodies) {
      if (b.sleeping) continue;
      b.velocity.y += gravity * h;
      b.velocity.scale(0.9995);
      b.angularVelocity.scale(0.996);
      b.position.add(b.velocity * h);
      // q' = q + 0.5 * (w,0) * q * h
      final w = b.angularVelocity;
      final dq = Quaternion(w.x, w.y, w.z, 0) * b.rotation;
      b.rotation = Quaternion(
        b.rotation.x + dq.x * 0.5 * h,
        b.rotation.y + dq.y * 0.5 * h,
        b.rotation.z + dq.z * 0.5 * h,
        b.rotation.w + dq.w * 0.5 * h,
      )..normalize();
      _collideFloor(b);
    }
  }

  void _collideFloor(RigidBox b) {
    final n = Vector3(0, -1, 0); // floor normal points UP (towards -y)
    final invM = 1 / b.mass;
    double maxPen = 0;
    bool contact = false;
    for (int iter = 0; iter < 2; iter++) {
      final invI = b._invInertiaWorld;
      for (final cl in b.localCorners) {
        final r = b.rotation.rotated(cl);
        final p = b.position + r;
        final pen = p.y - floorY;
        if (pen <= 0) continue;
        contact = true;
        if (pen > maxPen) maxPen = pen;
        final vc = b.velocity + b.angularVelocity.cross(r);
        final vn = vc.dot(n);
        if (vn >= 0) continue; // already separating
        final e = vn.abs() < 250 ? 0.0 : restitution; // no jitter when resting
        final rn = r.cross(n);
        final k = invM + n.dot(invI.transformed(rn).cross(r));
        final j = -(1 + e) * vn / k;
        final imp = n * j;
        b.velocity.add(imp * invM);
        b.angularVelocity.add(invI.transformed(r.cross(imp)));

        // Coulomb friction
        final vc2 = b.velocity + b.angularVelocity.cross(r);
        final vt = vc2 - n * vc2.dot(n);
        final vtl = vt.length;
        if (vtl > 1e-6) {
          final t = vt / vtl;
          final rt = r.cross(t);
          final kt = invM + t.dot(invI.transformed(rt).cross(r));
          var jt = -vc2.dot(t) / kt;
          final maxF = friction * j;
          jt = jt.clamp(-maxF, maxF);
          final ft = t * jt;
          b.velocity.add(ft * invM);
          b.angularVelocity.add(invI.transformed(r.cross(ft)));
        }
      }
    }
    if (contact) {
      b.touchedFloor = true;
      b.position.y -= maxPen * 0.8; // positional correction (push up)
      if (b.velocity.length < 20 && b.angularVelocity.length < 0.35) {
        b.velocity.setZero();
        b.angularVelocity.setZero();
        b.sleeping = true;
      }
    }
  }
}

/// Shatter a closed tote (centre, rotation, size) into five panels + lid.
/// [impactDir] is the direction the smash came from (debris flies away from it).
List<RigidBox> shatterTote({
  required Vector3 center,
  required Quaternion rotation,
  required Vector3 size,
  required Color body,
  required Color lid,
  required Vector3 baseVelocity,
  required Vector3 impactDir,
  required int seed,
  double thickness = 14,
}) {
  final rnd = Random(seed);
  double j(double a) => (rnd.nextDouble() * 2 - 1) * a;
  final h = size * 0.5;
  final pieces = <RigidBox>[];

  void panel(Vector3 localOffset, Vector3 panelSize, Color c, Vector3 outward, {double kick = 1.0}) {
    final worldOut = rotation.rotated(outward.normalized());
    final away = impactDir.length2 > 0 ? impactDir.normalized() : Vector3.zero();
    final v = baseVelocity +
        worldOut * (1300 * kick + j(400)) +
        away * (700 + j(250)) +
        Vector3(j(250), -900 - rnd.nextDouble() * 700, j(250)); // up-kick (-y)
    pieces.add(RigidBox(
      position: center + rotation.rotated(localOffset),
      rotation: rotation.clone(),
      size: panelSize,
      color: c,
      velocity: v,
      angularVelocity: Vector3(j(9), j(9), j(9)),
      mass: 1.0,
    ));
  }

  final t = thickness;
  panel(Vector3(0, 0, -h.z), Vector3(size.x, size.y, t), body, Vector3(0, 0, -1)); // front
  panel(Vector3(0, 0, h.z), Vector3(size.x, size.y, t), body, Vector3(0, 0, 1)); // back
  panel(Vector3(-h.x, 0, 0), Vector3(t, size.y, size.z), body, Vector3(-1, 0, 0)); // left
  panel(Vector3(h.x, 0, 0), Vector3(t, size.y, size.z), body, Vector3(1, 0, 0)); // right
  panel(Vector3(0, h.y, 0), Vector3(size.x, t, size.z), body, Vector3(0, 1, 0), kick: 0.4); // bottom
  final lidH = size.y * 0.2;
  panel(Vector3(0, -h.y - lidH / 2, 0), Vector3(size.x * 1.08, lidH, size.z * 1.08), lid, Vector3(0, -1, 0),
      kick: 1.4); // lid pops off upward
  return pieces;
}
