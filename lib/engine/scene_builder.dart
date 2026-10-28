// Scene builder: pure Dart, no widgets, no dart:io, no dart:ffi.
//
// Turns inventory state (Tote models + a few theme values) into the Box3D
// lists that SceneRenderer paints. This is the seam for the later C++ port:
// everything in here is plain arithmetic over plain data. The widget
// (lib/widgets/digital_twin_canvas.dart) owns animation, image loading and
// SlotState bookkeeping and calls into this module.
//
// All geometry constants here were lifted verbatim from
// _DigitalTwinCanvasState._buildRackGeometry; the golden tests in
// test/goldens lock the rendered result.
import 'dart:ui' show Color;

import 'package:vector_math/vector_math_64.dart';

import '../models/tote.dart';
import 'projection_3d.dart';

/// Debug cyan that older saves used as a placeholder body colour
/// (either pure cyan or Material Colors.cyan).
const int _debugCyan = 0xFF00FFFF;
const int _materialCyan = 0xFF00BCD4;
const int _white = 0xFFFFFFFF;

/// Rack dimensions in millimetres for a rows x cols rack.
class RackDimensions {
  static const double inch = 25.4;
  static const double slotPitch = 20 * inch + 1.5 * inch; // tote width + post
  static const double rowPitch = 18.0 * inch;
  static const double beamOffsetY = 100; // first beam below the rack top
  static const double beamHeight = 3.5 * inch;
  static const double lumberThickness = 1.5 * inch;
  static const double toteHeight = 15.0 * inch;
  static const double defaultOrphanZ = -1000.0; // negative Z = in front

  final int rows;
  final int cols;
  const RackDimensions({required this.rows, required this.cols});

  double get height => (rows * rowPitch) + (10 * inch);
  double get depth => 32 * inch;
  double get width => (cols * slotPitch) + lumberThickness;

  /// Floor level used by the renderer (runway / floor totes).
  double get floorY => height + 200.0;

  /// Box3D size of a tote (matches Tote.defaultSize).
  static Vector3 toteSize() => Vector3(20 * inch - 20, toteHeight, 29 * inch);

  /// Top-front-left corner of the tote in rack slot (row, col).
  static Vector3 slotPosition(int row, int col) => Vector3(
        col * slotPitch + lumberThickness,
        row * rowPitch + beamOffsetY + beamHeight,
        0,
      );
}

/// Posts (four corners) and the depth-running beams at each column divider.
List<Box3D> buildRackLumber(RackDimensions dims, {required Color frameColor, required Color postColor}) {
  const inch = RackDimensions.inch;
  final lumber = <Box3D>[];
  final rackH = dims.height;
  final rackD = dims.depth;
  final rackW = dims.width;

  Box3D post(double x, double z) => Box3D(
        position: Vector3(x, 0, z),
        size: Vector3(1.5 * inch, rackH, 3.5 * inch),
        color: postColor,
      );
  lumber.add(post(0, 0));
  lumber.add(post(rackW, 0));
  lumber.add(post(0, rackD));
  lumber.add(post(rackW, rackD));

  for (int s = 0; s < dims.rows; s++) {
    final h = s * RackDimensions.rowPitch + RackDimensions.beamOffsetY;
    for (int i = 0; i <= dims.cols; i++) {
      final x = i * RackDimensions.slotPitch;
      lumber.add(Box3D(
        position: Vector3(x, h, 0),
        size: Vector3(1.5 * inch, RackDimensions.beamHeight, rackD),
        color: frameColor,
      ));
    }
  }
  return lumber;
}

/// World position of a tote: rack slot, or floor parking when row < 0.
Vector3 toteTargetPosition(Tote tote, RackDimensions dims) {
  if (tote.row < 0) {
    final x = tote.orphanX ?? (tote.col * RackDimensions.slotPitch + RackDimensions.lumberThickness);
    final y = tote.orphanY != null
        ? (dims.floorY - tote.orphanY!)
        : (dims.floorY - RackDimensions.toteHeight);
    final z = tote.orphanZ ?? RackDimensions.defaultOrphanZ;
    return Vector3(x, y, z);
  }
  return RackDimensions.slotPosition(tote.row, tote.col);
}

/// Body colour, replacing the legacy debug cyan on rack totes with the theme default.
Color resolveBodyColor(Tote tote, Color defaultBodyColor) {
  final isCyan = tote.bodyColor.toARGB32() == _debugCyan || tote.bodyColor.toARGB32() == _materialCyan;
  return isCyan && tote.row >= 0 ? defaultBodyColor : tote.bodyColor;
}

/// Lid colour, replacing white-on-debug-cyan rack totes with the theme default.
Color resolveLidColor(Tote tote, Color defaultLidColor) {
  final isPlaceholder = tote.lidColor.toARGB32() == _white && tote.bodyColor.toARGB32() == _debugCyan;
  return isPlaceholder && tote.row >= 0 ? defaultLidColor : tote.lidColor;
}

/// Lightweight particle copies for the renderer (x-ray emoji mode).
List<EmojiParticleData> particleDataFor(Tote tote) {
  List<EmojiParticleData> particleData = [];
  try {
    if (tote.particles.isNotEmpty) {
      particleData = tote.particles.map((p) => EmojiParticleData(char: p.char, pos: p.pos.clone())).toList();
    }
  } catch (_) {
    if (tote.emojis.isNotEmpty) {
      tote.initParticles(tote.emojis);
      particleData = tote.particles.map((p) => EmojiParticleData(char: p.char, pos: p.pos.clone())).toList();
    }
  }
  return particleData;
}

/// Non-geometric look of a tote, applied to a new or reused Box3D.
void applyToteAppearance(
  Box3D box,
  Tote tote, {
  required Color bodyColor,
  required Color lidColor,
  required String displayAlias,
  required bool isSelected,
  required List<EmojiParticleData> particles,
}) {
  box.color = bodyColor;
  box.lidColor = lidColor;
  box.style = tote.style;
  box.isXrayMode = tote.isXrayMode;
  box.photoPath = tote.photoPath;
  box.tapeAngles = tote.tapeAngles;
  box.particles = particles;
  box.displayAlias = displayAlias;
  box.isOrphaned = tote.row < 0;
  box.isSelected = isSelected;
}

/// A fresh Box3D for a tote at [position].
Box3D buildToteBox(
  Tote tote,
  Vector3 position, {
  required Color bodyColor,
  required Color lidColor,
  required String displayAlias,
  required bool isSelected,
  required List<EmojiParticleData> particles,
}) {
  return Box3D(
    id: tote.id,
    position: position,
    size: RackDimensions.toteSize(),
    color: bodyColor,
    lidColor: lidColor,
    style: tote.style,
    isXrayMode: tote.isXrayMode,
    photoPath: tote.photoPath,
    tapeAngles: tote.tapeAngles,
    isSelected: isSelected,
    particles: particles,
    displayAlias: displayAlias,
    isOrphaned: tote.row < 0,
  );
}

/// Ghost box for a selected empty rack slot. No id, so it is not draggable.
Box3D buildEmptySlotGhost(
  int row,
  int col, {
  required Color bodyColor,
  required Color lidColor,
  required String style,
  required String displayAlias,
}) {
  return Box3D(
    position: RackDimensions.slotPosition(row, col),
    size: RackDimensions.toteSize(),
    color: bodyColor,
    lidColor: lidColor,
    style: style,
    isGhost: true,
    isOrphaned: false,
    displayAlias: displayAlias,
  );
}
