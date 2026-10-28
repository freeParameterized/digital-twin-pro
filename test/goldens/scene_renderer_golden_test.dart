// Golden lock for the legacy Dart render pipeline.
//
// These tests paint SceneRenderer (lib/engine/scene_renderer.dart) into fixed
// size images from deterministic, hand built scenes. They capture TODAY'S
// behaviour, including the known "left-front column / centroid paradox"
// draw-order artifact described in RENDER_PIPELINE_DOCUMENTATION.md. Do not
// "fix" a golden that looks wrong; the point is to detect any change while the
// logic is moved around (Dart -> C++).
//
// Kept deterministic on purpose:
//   - no text or fonts (faceDisplayMode 'hidden', no labels overlay, no emoji
//     particles),
//   - no photo textures,
//   - the only randomness in the renderer (floor speckles) is seeded.
//
// Regenerate only on purpose:  flutter test --update-goldens test/goldens
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_renderer.dart';

// ---------------------------------------------------------------------------
// Scene geometry helpers. These mirror the constants used by
// _DigitalTwinCanvasState._buildRackGeometry on main at the time the goldens
// were recorded (inch = 25.4 mm, 20" x 15" x 29" totes, 1.5" x 3.5" lumber).
// ---------------------------------------------------------------------------
const double _inch = 25.4;
const int _rows = 3;
const int _cols = 3;

const Color _frameColor = Color(0xFF8D6E63); // beams
const Color _postColor = Color(0xFF5D4037); // posts
const Color _bodyA = Color(0xFF1565C0);
const Color _bodyB = Color(0xFF2E7D32);
const Color _bodyC = Color(0xFFC62828);
const Color _lid = Color(0xFFFFEB3B);

double get _rackH => (_rows * 18.0 * _inch) + (10 * _inch);
double get _rackD => 32 * _inch;
double get _rackW => (_cols * (20 * _inch + 1.5 * _inch)) + (1.5 * _inch);
double get _rackBottomY => _rackH + 200.0;
Vector3 get _toteSize => Vector3(20 * _inch - 20, 15 * _inch, 29 * _inch);

List<Box3D> _buildLumber() {
  final lumber = <Box3D>[];
  Box3D post(double x, double z) => Box3D(
        position: Vector3(x, 0, z),
        size: Vector3(1.5 * _inch, _rackH, 3.5 * _inch),
        color: _postColor,
      );
  lumber.add(post(0, 0));
  lumber.add(post(_rackW, 0));
  lumber.add(post(0, _rackD));
  lumber.add(post(_rackW, _rackD));
  for (int s = 0; s < _rows; s++) {
    final h = s * 18.0 * _inch + 100;
    for (int i = 0; i <= _cols; i++) {
      final x = i * (20 * _inch + 1.5 * _inch);
      lumber.add(Box3D(
        position: Vector3(x, h, 0),
        size: Vector3(1.5 * _inch, 3.5 * _inch, _rackD),
        color: _frameColor,
      ));
    }
  }
  return lumber;
}

Vector3 _slotPos(int row, int col) => Vector3(
      col * (20 * _inch + 1.5 * _inch) + (1.5 * _inch),
      row * 18.0 * _inch + 100 + 3.5 * _inch,
      0,
    );

Box3D _rackTote(
  String id,
  int row,
  int col,
  Color color, {
  String style = 'box',
  bool xray = false,
  bool selected = false,
}) =>
    Box3D(
      id: id,
      position: _slotPos(row, col),
      size: _toteSize,
      color: color,
      lidColor: _lid,
      style: style,
      isXrayMode: xray,
      isSelected: selected,
    );

Box3D _floorTote(String id, double x, double z, Color color) => Box3D(
      id: id,
      position: Vector3(x, _rackBottomY - 15.0 * _inch, z),
      size: _toteSize,
      color: color,
      lidColor: _lid,
      isOrphaned: true,
    );

// ---------------------------------------------------------------------------
// Cameras
// ---------------------------------------------------------------------------
class _Camera {
  final String name;
  final bool isIso;
  final double zoom;
  final Vector3 lookAt; // world point placed at the image centre
  const _Camera(this.name, this.isIso, this.zoom, this.lookAt);

  Offset panFor(Size size) {
    final viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    // project(center = 0) gives rotated * zoom; pan cancels it so lookAt lands
    // on the image centre.
    final p = Projection3D.project(lookAt, viewMat, zoom, Offset.zero);
    return Offset(-p.dx, -p.dy);
  }
}

List<_Camera> _cameras() {
  final rackCenter = Vector3(_rackW / 2, _rackH / 2, _rackD / 2);
  // Bottom-left slot, where the doc reports the beam-through-tote artifact.
  final bottomLeft = _slotPos(_rows - 1, 0) + _toteSize / 2;
  return [
    _Camera('front', false, 0.16, rackCenter),
    _Camera('iso', true, 0.12, rackCenter),
    // Same iso view matrix (the renderer has only front/iso) but zoomed in on
    // the lower-left column so the centroid-paradox draw order is visible.
    _Camera('paradox', true, 0.34, bottomLeft),
  ];
}

// ---------------------------------------------------------------------------
// Scenes
// ---------------------------------------------------------------------------
class _Scene {
  final String name;
  final List<Box3D> lumber;
  final List<Box3D> totes;
  final Box3D? activeTote;
  final Box3D? ghostBox;
  final double rotateX, rotateY;
  final bool showRunway;
  final String materialSystem;
  const _Scene({
    required this.name,
    required this.lumber,
    required this.totes,
    this.activeTote,
    this.ghostBox,
    this.rotateX = 0,
    this.rotateY = 0,
    this.showRunway = false,
    this.materialSystem = 'wood',
  });
}

_Scene _rackScene() => _Scene(
      name: 'rack_slots',
      lumber: _buildLumber(),
      totes: [
        _rackTote('t00', 0, 0, _bodyA),
        _rackTote('t01', 0, 1, _bodyB),
        _rackTote('t10', 1, 0, _bodyC),
        _rackTote('t12', 1, 2, _bodyA),
        _rackTote('t20', 2, 0, _bodyB),
        _rackTote('t22', 2, 2, _bodyC),
      ],
    );

_Scene _floorScene() => _Scene(
      name: 'floor_orphan',
      lumber: _buildLumber(),
      totes: [
        _rackTote('t00', 0, 0, _bodyA),
        _rackTote('t21', 2, 1, _bodyB),
        _floorTote('f1', 300, -1000, _bodyC),
      ],
    );

_Scene _xrayGhostActiveScene() {
  final active = _rackTote('act', 1, 1, _bodyB, selected: true);
  // Lifted off the rail and pulled toward the viewer, as during a drag.
  active.position = active.position + Vector3(120, -1.5 * _inch, -20 * _inch);
  final ghostSnap = Box3D(
    position: _slotPos(1, 1),
    size: _toteSize,
    color: const Color(0xFF3F51B5),
    isGhost: true,
    style: 'box',
  );
  final parkedGhost = Box3D(
    position: _slotPos(2, 2),
    size: _toteSize,
    color: const Color(0xB3283593),
    lidColor: const Color(0xFF7986CB),
    isGhost: true,
    style: 'box',
  );
  return _Scene(
    name: 'xray_ghost_active',
    lumber: _buildLumber(),
    totes: [
      _rackTote('t00', 0, 0, _bodyA, xray: true),
      _rackTote('t20', 2, 0, _bodyC),
      _rackTote('t02', 0, 2, _bodyC, xray: true),
      active,
      parkedGhost,
    ],
    activeTote: active,
    ghostBox: ghostSnap,
    rotateX: 0.12,
    rotateY: -0.18,
    showRunway: true,
  );
}

_Scene _trapezoidSelectedScene() => _Scene(
      name: 'trapezoid_selected',
      lumber: _buildLumber(),
      totes: [
        _rackTote('t00', 0, 0, _bodyA, style: 'trapezoid'),
        _rackTote('t11', 1, 1, _bodyB, style: 'trapezoid', selected: true),
        _rackTote('t20', 2, 0, _bodyC, style: 'trapezoid'),
        _rackTote('t22', 2, 2, _bodyA, style: 'trapezoid'),
      ],
    );

_Scene _plasticScene() => _Scene(
      name: 'plastic_tubes',
      materialSystem: 'plastic',
      lumber: _buildLumber(),
      totes: [
        _rackTote('t00', 0, 0, _bodyA),
        _rackTote('t21', 2, 1, _bodyB),
      ],
    );

Widget _paint(_Scene scene, _Camera cam, Size size) {
  return Center(
    child: RepaintBoundary(
      key: const ValueKey('scene-golden'),
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: CustomPaint(
          size: size,
          painter: SceneRenderer(
            lumber: scene.lumber,
            totes: scene.totes,
            activeTote: scene.activeTote,
            ghostBox: scene.ghostBox,
            rotateX: scene.rotateX,
            rotateY: scene.rotateY,
            isIso: cam.isIso,
            zoom: cam.zoom,
            pan: cam.panFor(size),
            floorTexture: 'concrete',
            showInteractiveEmojis: false,
            gridRows: _rows,
            gridCols: _cols,
            showRunway: scene.showRunway,
            materialSystem: scene.materialSystem,
            faceDisplayMode: 'hidden',
          ),
        ),
      ),
    ),
  );
}

void main() {
  const size = Size(400, 300);
  final scenes = <_Scene Function()>[
    _rackScene,
    _floorScene,
    _xrayGhostActiveScene,
    _trapezoidSelectedScene,
  ];

  for (final makeScene in scenes) {
    for (final cam in _cameras()) {
      final scene = makeScene();
      testWidgets('SceneRenderer ${scene.name} / ${cam.name}', (tester) async {
        await tester.binding.setSurfaceSize(const Size(480, 360));
        await tester.pumpWidget(Directionality(
          textDirection: ui.TextDirection.ltr,
          child: ColoredBox(color: const Color(0xFF101010), child: _paint(scene, cam, size)),
        ));
        await expectLater(
          find.byKey(const ValueKey('scene-golden')),
          matchesGoldenFile('${scene.name}_${cam.name}.png'),
        );
      });
    }
  }

  // Plastic material (cylinder lumber path), iso only.
  testWidgets('SceneRenderer plastic_tubes / iso', (tester) async {
    final scene = _plasticScene();
    final cam = _cameras()[1];
    await tester.binding.setSurfaceSize(const Size(480, 360));
    await tester.pumpWidget(Directionality(
      textDirection: ui.TextDirection.ltr,
      child: ColoredBox(color: const Color(0xFF101010), child: _paint(scene, cam, size)),
    ));
    await expectLater(
      find.byKey(const ValueKey('scene-golden')),
      matchesGoldenFile('${scene.name}_${cam.name}.png'),
    );
  });
}
