import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

import 'package:free_inventory_management_system/engine/organizer_vfx/merge_choreography.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/merge_session.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/step_camera.dart';
import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';

// S25 Ultra portrait, logical px.
const w = 411.0, h = 891.0, top = 130.0, bottom = 300.0;

/// Screen position of [p] once the canvas centres [centre] at [zoom].
Offset onScreen(Vector3 p, Vector3 centre, double zoom, Matrix4 view) {
  final c = view.transformed3(centre.clone());
  final q = view.transformed3(p.clone());
  return Offset(w / 2 + (q.x - c.x) * zoom, h / 2 + (q.y - c.y) * zoom);
}

void main() {
  for (final iso in [true, false]) {
    final view = iso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    final name = iso ? 'iso' : 'front';

    test('$name: the whole swap flight stays in the free band', () {
      for (final pair in [((2, 1), (2, 2)), ((0, 0), (4, 4)), ((1, 3), (3, 3))]) {
        final (c, z) = exchangeCameraFrame(pair.$1, pair.$2, view, w, h, topUiPx: top, bottomUiPx: bottom);
        final size = RackDimensions.toteSize();
        final a = MergeSession.slotCenter(pair.$1.$1, pair.$1.$2);
        final b = MergeSession.slotCenter(pair.$2.$1, pair.$2.$2);
        for (int i = 0; i <= 20; i++) {
          for (final pose in [exchangePoseAt(a, b, size, i / 20, side: 1), exchangePoseAt(b, a, size, i / 20, side: -1)]) {
            final s = onScreen(pose.$1, c, z, view);
            expect(s.dx, inInclusiveRange(0, w), reason: '$pair u=${i / 20} x');
            expect(s.dy, inInclusiveRange(top, h - bottom), reason: '$pair u=${i / 20} y');
          }
        }
      }
    });

    test('$name: neighbours get a closer shot than far bins, both wider than the old 0.42', () {
      final (_, zNear) = exchangeCameraFrame((2, 1), (2, 2), view, w, h, topUiPx: top, bottomUiPx: bottom);
      final (_, zFar) = exchangeCameraFrame((0, 0), (4, 4), view, w, h, topUiPx: top, bottomUiPx: bottom);
      // ignore: avoid_print
      print('$name zoom: neighbours ${zNear.toStringAsFixed(3)}, far ${zFar.toStringAsFixed(3)}');
      expect(zNear, greaterThan(zFar));
      expect(zNear, lessThan(0.42));
    });
  }

  test('merge step shot matches the merge APPLY shot', () {
    final view = Projection3D.getIsoMatrix();
    final floorY = RackDimensions(rows: 5, cols: 5).floorY;
    final pre = mergeStepCameraFrame((1, 0), (1, 3), (1, 3), view, w, h, floorY: floorY);
    final setup = MergeSetup(
      donorStart: MergeSession.slotCenter(1, 0),
      survivorStart: MergeSession.slotCenter(1, 3),
      toteSize: RackDimensions.toteSize(),
    );
    final apply = mergeCameraFrame(setup, (1, 3), view, w, h, floorY: floorY);
    expect((pre.$1 - apply.$1).length, lessThan(1e-6));
    expect(pre.$2, closeTo(apply.$2, 1e-9));
  });

  test('CameraGlide starts and ends exactly, zooms smoothly, pulls back on long moves', () {
    const pan0 = Offset(40, -30);
    const z0 = 0.4;
    const target = Offset(2600, 900);
    const z1 = 0.25;
    final g = CameraGlide.fromPan(pan0, z0, target, z1, w);
    expect(g.panAt(0).dx, closeTo(pan0.dx, 1e-9));
    expect(g.panAt(0).dy, closeTo(pan0.dy, 1e-9));
    expect(g.zoomAt(0), closeTo(z0, 1e-12));
    expect(g.zoomAt(1), closeTo(z1, 1e-12));
    expect(g.panAt(1).dx, closeTo(-target.dx * z1, 1e-6));
    expect(g.panAt(1).dy, closeTo(-target.dy * z1, 1e-6));
    expect(g.hop, greaterThan(0), reason: 'a long move pulls back mid-way');
    expect(g.zoomAt(0.5), lessThan(z1), reason: 'mid-way it is wider than both ends');
    double prev = g.zoomAt(0);
    for (int i = 1; i <= 100; i++) {
      final z = g.zoomAt(i / 100);
      expect((z - prev).abs(), lessThan(0.02), reason: 'no zoom jumps');
      prev = z;
    }
    final short = CameraGlide.fromPan(Offset.zero, 0.3, const Offset(50, 0), 0.3, w);
    expect(short.hop, 0, reason: 'short moves do not bounce');
  });
}
