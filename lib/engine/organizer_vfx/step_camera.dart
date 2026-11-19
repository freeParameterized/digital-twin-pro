import 'dart:math';
import 'dart:ui' show Offset;

import 'package:vector_math/vector_math_64.dart';

import '../scene_builder.dart' show RackDimensions;
import 'merge_choreography.dart';
import 'merge_session.dart';

/// Camera framing and motion for the AI organizer.
///
/// The canvas draws a world point w at screenCentre + pan + zoom * view(w).xy
/// (orthographic), and `_animateCameraTo(w, zoom)` centres w on screen.

/// Fits [pts] into the screen area left free by the organizer's header
/// ([topUiPx]) and its log + controls ([bottomUiPx]), with [marginFrac] of
/// that area kept clear on every side. Returns the world point to centre
/// (so the fitted points sit in the middle of the free area) and the zoom.
(Vector3, double) frameWorldPoints(Iterable<Vector3> pts, Matrix4 view, double screenW, double screenH,
    {double topUiPx = 120, double bottomUiPx = 240, double marginFrac = 0.08, double minZoom = 0.05, double maxZoom = 0.6}) {
  double minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
  for (final p in pts) {
    final r = view.transformed3(p.clone());
    minX = min(minX, r.x);
    maxX = max(maxX, r.x);
    minY = min(minY, r.y);
    maxY = max(maxY, r.y);
  }
  final availW = screenW * (1 - 2 * marginFrac);
  final availH = max(160.0, screenH - topUiPx - bottomUiPx) * (1 - 2 * marginFrac);
  final zoom = min(availW / max(1.0, maxX - minX), availH / max(1.0, maxY - minY)).clamp(minZoom, maxZoom);
  // Centre of the free band, in screen px below the screen centre.
  final freeCentreDy = (topUiPx + (screenH - bottomUiPx)) / 2 - screenH / 2;
  final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
  // The view point that must sit at the screen centre so (cx, cy) lands in
  // the middle of the free band.
  final centreView = Vector3(cx, cy - freeCentreDy / zoom, 0);
  return (Matrix4.inverted(view).transformed3(centreView), zoom);
}

/// Every corner of an axis-aligned box of half-size [h] around [c].
Iterable<Vector3> _corners(Vector3 c, Vector3 h) sync* {
  for (int i = 0; i < 8; i++) {
    yield c + Vector3((i & 1) != 0 ? h.x : -h.x, (i & 2) != 0 ? h.y : -h.y, (i & 4) != 0 ? h.z : -h.z);
  }
}

/// Camera for a swap or move: both bins, the whole flight path (sampled
/// from the real [exchangePoseAt] the overlay animates), a slice of the
/// neighbouring bins for context, and a margin. Direct neighbours get a
/// close shot; bins far apart pull the camera back. Never tighter than
/// [maxZoom].
(Vector3, double) exchangeCameraFrame((int, int) from, (int, int) to, Matrix4 view, double screenW, double screenH,
    {bool swap = true, double topUiPx = 120, double bottomUiPx = 240, double maxZoom = 0.32}) {
  final size = RackDimensions.toteSize();
  final h = size * 0.5;
  // Spinning bins sweep a little wider than their resting box.
  final hFly = h * 1.15;
  final a = MergeSession.slotCenter(from.$1, from.$2);
  final b = MergeSession.slotCenter(to.$1, to.$2);
  // Neighbour context: a quarter slot each side, a fifth of a row above/below.
  final ctx = h + Vector3(RackDimensions.slotPitch * 0.25, RackDimensions.rowPitch * 0.2, 0);
  final pts = <Vector3>[
    ..._corners(a, ctx),
    ..._corners(b, ctx),
  ];
  for (int i = 0; i <= 16; i++) {
    final u = i / 16;
    pts.addAll(_corners(exchangePoseAt(a, b, size, u, side: 1).$1, hFly));
    if (swap) pts.addAll(_corners(exchangePoseAt(b, a, size, u, side: -1).$1, hFly));
  }
  return frameWorldPoints(pts, view, screenW, screenH, topUiPx: topUiPx, bottomUiPx: bottomUiPx, maxZoom: maxZoom);
}

/// Shot for a merge step before APPLY: the same frame the merge itself uses
/// (so pressing APPLY does not jump the camera), built from the slots.
(Vector3, double) mergeStepCameraFrame((int, int) donor, (int, int) survivor, (int, int) dock, Matrix4 view,
    double screenW, double screenH, {double floorY = double.nan}) {
  final setup = MergeSetup(
    donorStart: MergeSession.slotCenter(donor.$1, donor.$2),
    survivorStart: MergeSession.slotCenter(survivor.$1, survivor.$2),
    toteSize: RackDimensions.toteSize(),
  );
  return mergeCameraFrame(setup, dock, view, screenW, screenH, floorY: floorY);
}

/// A smooth camera move between two (view-plane centre, zoom) states.
///
/// Zoom changes in log space (each halving takes the same time, so it reads
/// as a steady push-in or pull-out), the centre glides with the same easing,
/// and long moves ease out a little mid-way so both ends stay in context,
/// like a camera operator pulling back to reframe instead of whip-panning.
class CameraGlide {
  final Offset from, to; // view-plane point at the screen centre
  final double zoomFrom, zoomTo;
  final double hop; // extra log-zoom pulled back at mid-move
  final int durationMs;

  CameraGlide._(this.from, this.to, this.zoomFrom, this.zoomTo, this.hop, this.durationMs);

  /// [pan]/[zoom]: the canvas' current values. [target]/[targetZoom]: the
  /// view-plane point to centre and the zoom to end on.
  factory CameraGlide.fromPan(Offset pan, double zoom, Offset target, double targetZoom, double screenW) {
    final z0 = max(zoom, 1e-4), z1 = max(targetZoom, 1e-4);
    final from = Offset(-pan.dx / z0, -pan.dy / z0);
    // Distance travelled, in screen widths at the tighter of the two zooms.
    final travel = (target - from).distance * min(z0, z1) / max(1.0, screenW);
    final hop = ((travel - 0.6).clamp(0.0, 1.4)) * 0.4;
    final ms = (560 + 360 * travel.clamp(0.0, 1.5) + 220 * (log(z1) - log(z0)).abs()).clamp(560.0, 1200.0).round();
    return CameraGlide._(from, target, z0, z1, hop, ms);
  }

  static double ease(double t) {
    t = t.clamp(0.0, 1.0);
    return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;
  }

  double zoomAt(double t) {
    final u = ease(t);
    return exp(log(zoomFrom) + (log(zoomTo) - log(zoomFrom)) * u - hop * 4 * u * (1 - u));
  }

  Offset centreAt(double t) => Offset.lerp(from, to, ease(t))!;

  /// The canvas pan that puts [centreAt] on the screen centre at [zoomAt].
  Offset panAt(double t) {
    final z = zoomAt(t), c = centreAt(t);
    return Offset(-c.dx * z, -c.dy * z);
  }
}
