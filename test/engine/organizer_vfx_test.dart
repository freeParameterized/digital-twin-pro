import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

import 'package:free_inventory_management_system/engine/organizer_vfx/hover_motion.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/merge_choreography.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/rigid_body.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';

void main() {
  final size = RackDimensions.toteSize();
  Vector3 centre(int r, int c) => RackDimensions.slotPosition(r, c) + size * 0.5;

  group('merge choreography', () {
    for (final pair in [
      ((0, 0), (0, 1)), // neighbours
      ((0, 0), (3, 4)), // far apart
      ((1, 2), (3, 2)), // same column
    ]) {
      final s = MergeSetup(donorStart: centre(pair.$1.$1, pair.$1.$2), survivorStart: centre(pair.$2.$1, pair.$2.$2), toteSize: size, seed: 7);

      test('starts in the slots and is continuous across phases $pair', () {
        final f0 = mergeFrameAt(s, 0);
        expect((f0.donorPos - s.donorStart).length, lessThan(1e-6));
        expect((f0.survivorPos - s.survivorStart).length, lessThan(1e-6));
        for (final b in [MergeTiming.vortexStart, MergeTiming.impactStart, MergeTiming.obliterateStart, MergeTiming.hoverStart]) {
          final a = mergeFrameAt(s, b - 1e-6), c = mergeFrameAt(s, b + 1e-6);
          expect((a.survivorPos - c.survivorPos).length, lessThan(1.0), reason: 'survivor jump at $b');
          if (c.donorAlive) expect((a.donorPos - c.donorPos).length, lessThan(1.0), reason: 'donor jump at $b');
        }
      });

      test('vortex converges (radius shrinks) after the swing-out $pair', () {
        double prev = double.infinity;
        for (double u = 0.25; u <= 1.0; u += 0.01) {
          final r = vortexRadius(s, u);
          expect(r, lessThanOrEqualTo(prev + 1e-9));
          prev = r;
        }
        expect(vortexRadius(s, 1), closeTo(s.contactRadius, 1e-6));
      });

      test('angular speed keeps increasing $pair', () {
        double prevW = -1;
        for (double u = 0.02; u <= 1.0; u += 0.02) {
          final w = vortexAngle(s, u) - vortexAngle(s, u - 0.02);
          expect(w, greaterThan(prevW));
          prevW = w;
        }
      });

      test('totes meet at the impact point $pair', () {
        final f = mergeFrameAt(s, MergeTiming.obliterateStart - 1e-6);
        expect((f.donorPos - f.survivorPos).length, lessThan(s.contactRadius * 0.35));
        expect(((f.donorPos + f.survivorPos) * 0.5 - s.impactPoint).length, lessThan(1.0));
      });

      test('survivor ends upright, donor gone $pair', () {
        final f = mergeFrameAt(s, MergeTiming.hoverStart - 1e-4);
        expect(f.donorAlive, isFalse);
        final up = f.survivorRot.rotated(Vector3(0, -1, 0));
        expect(up.y, lessThan(-0.999));
      });
    }

    test('deterministic for a seed', () {
      final a = MergeSetup(donorStart: centre(0, 0), survivorStart: centre(2, 3), toteSize: size, seed: 3);
      final b = MergeSetup(donorStart: centre(0, 0), survivorStart: centre(2, 3), toteSize: size, seed: 3);
      for (double t = 0; t < 3.2; t += 0.1) {
        expect((mergeFrameAt(a, t).donorPos - mergeFrameAt(b, t).donorPos).length, 0);
      }
    });
  });

  group('hover motion', () {
    final mooring = Vector3(1000, 500, -900);
    final from = Vector3(1600, 200, -900);
    HoverMotion make() => HoverMotion(mooring: mooring, dockPoint: Vector3(1000, 800, 0), from: from, t0: 0, seed: 1);

    test('arrival overshoots the mooring (bouncy) then settles', () {
      final h = make();
      final axis = (from - mooring).normalized();
      double minAlong = double.infinity;
      for (double t = 0; t < 1.0; t += 0.005) {
        minAlong = min(minAlong, (h.springPositionAt(t) - mooring).dot(axis));
      }
      expect(minAlong, lessThan(-0.15 * (from - mooring).length)); // overshoot past target
      expect((h.springPositionAt(1.5) - mooring).length, lessThan(0.02 * (from - mooring).length));
    });

    test('bob stays within bounds and is not frozen', () {
      final h = make();
      double lo = double.infinity, hi = -double.infinity;
      for (double t = 2; t < 8; t += 0.01) {
        final p = h.poseAt(t);
        lo = min(lo, p.bob);
        hi = max(hi, p.bob);
      }
      expect(hi - lo, greaterThan(40));
      expect(max(hi.abs(), lo.abs()), lessThanOrEqualTo(HoverMotion.bobAmp1 + HoverMotion.bobAmp2 + 1e-6));
    });

    test('tugs toward the dock periodically', () {
      final h = make();
      double maxTug = 0;
      for (double t = 1.2; t < 3.0; t += 0.01) {
        maxTug = max(maxTug, h.poseAt(t).tug);
      }
      expect(maxTug, greaterThan(0.9));
    });

    test('springs back after a grab and release', () {
      final h = make();
      final dropped = mooring + Vector3(-500, 300, 0);
      h.restartFrom(dropped, 10);
      expect((h.springPositionAt(10) - dropped).length, lessThan(1e-6));
      expect((h.springPositionAt(11.5) - mooring).length, lessThan(0.02 * 583.1));
    });
  });

  group('debris rigid bodies', () {
    test('panels fall, tumble and come to rest on the floor without tunnelling', () {
      const floorY = 2500.0;
      final world = DebrisWorld(floorY: floorY);
      world.bodies.addAll(shatterTote(
        center: Vector3(1000, 800, -900),
        rotation: Quaternion.axisAngle(Vector3(0, 1, 0), 0.7),
        size: size,
        body: const Color(0xFF333333),
        lid: const Color(0xFFFFEB3B),
        baseVelocity: Vector3.zero(),
        impactDir: Vector3(1, 0, 0),
        seed: 42,
      ));
      expect(world.bodies, hasLength(6));
      double t = 0;
      while (t < 6 && !world.allSleeping) {
        world.step(1 / 60);
        t += 1 / 60;
        for (final b in world.bodies) {
          for (final c in b.worldCorners) {
            expect(c.y, lessThan(floorY + 40), reason: 'tunnelled through the floor');
          }
        }
      }
      for (final b in world.bodies) {
        expect(b.touchedFloor, isTrue);
        expect(b.position.y, greaterThan(floorY - max(size.x, max(size.y, size.z))));
      }
      // Ragdoll-ish: at least one piece ends up rotated away from its spawn pose.
      expect(world.bodies.any((b) => (b.rotation.w.abs() - 1).abs() > 0.05), isTrue);
    });

    test('same seed, same collapse', () {
      List<Vector3> run() {
        final w = DebrisWorld(floorY: 2500);
        w.bodies.addAll(shatterTote(
          center: Vector3(0, 800, -900),
          rotation: Quaternion.identity(),
          size: size,
          body: const Color(0xFF333333),
          lid: const Color(0xFFFFEB3B),
          baseVelocity: Vector3.zero(),
          impactDir: Vector3(1, 0, 0),
          seed: 9,
        ));
        for (int i = 0; i < 120; i++) {
          w.step(1 / 60);
        }
        return [for (final b in w.bodies) b.position.clone()];
      }

      final a = run(), b = run();
      for (int i = 0; i < a.length; i++) {
        expect((a[i] - b[i]).length, lessThan(1e-9));
      }
    });
  });
}
