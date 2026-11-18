// Offscreen frame dump of the AI organizer merge (vortex -> smash ->
// ragdoll collapse -> confetti point -> bobbing hover -> grab/dock or
// auto-place). Renders the real rack through SceneRenderer (merging totes
// hidden, as the canvas does) plus the VFX layer, into contact sheets.
//
// Writes PNGs only when VFX_FRAMES_DIR is set:
//   VFX_FRAMES_DIR=/tmp/frames flutter test test/engine/organizer_vfx_frames_test.dart
// Without it the test still runs the whole sequence (smoke test).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' as v;

import 'package:free_inventory_management_system/engine/organizer_vfx/merge_choreography.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/merge_session.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/vfx_painter.dart';
import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';
import 'package:free_inventory_management_system/engine/scene_renderer.dart';

const int rows = 5, cols = 5;
const dims = RackDimensions(rows: rows, cols: cols);
const accent = Color(0xFF00E5FF);

class _Tote {
  final String id;
  final int r, c;
  final Color body;
  const _Tote(this.id, this.r, this.c, this.body);
}

const totes = [
  _Tote('donor', 0, 1, Color(0xFF6A1B9A)),
  _Tote('surv', 2, 3, Color(0xFF1565C0)),
  _Tote('a', 0, 0, Color(0xFF2E7D32)),
  _Tote('b', 0, 4, Color(0xFF455A64)),
  _Tote('c', 1, 1, Color(0xFFC62828)),
  _Tote('d', 1, 2, Color(0xFF00838F)),
  _Tote('e', 2, 0, Color(0xFF5D4037)),
  _Tote('f', 3, 1, Color(0xFF283593)),
  _Tote('g', 3, 4, Color(0xFF37474F)),
  _Tote('h', 4, 0, Color(0xFF4E342E)),
  _Tote('i', 4, 4, Color(0xFF1B5E20)),
];

List<Box3D> rackTotes(Set<String> hidden) => [
      for (final t in totes)
        if (!hidden.contains(t.id))
          Box3D(id: t.id, position: RackDimensions.slotPosition(t.r, t.c), size: RackDimensions.toteSize(), color: t.body, lidColor: const Color(0xFFFFEB3B)),
    ];

MergeSession newSession() {
  final size = RackDimensions.toteSize();
  return MergeSession(
    donorId: 'donor',
    survivorId: 'surv',
    setup: MergeSetup(
      donorStart: MergeSession.slotCenter(0, 1),
      survivorStart: MergeSession.slotCenter(2, 3),
      toteSize: size,
      seed: 11,
    ),
    donorBody: const Color(0xFF6A1B9A),
    donorLid: const Color(0xFFFFEB3B),
    survivorBody: const Color(0xFF1565C0),
    survivorLid: const Color(0xFFFFEB3B),
    chipTexts: const ['Hammer', 'Wrench set', 'Drill bits', 'Pliers'],
    survivorItemsBefore: 3,
    rows: rows,
    cols: cols,
    recommended: (4, 2),
    startTime: 0,
    goodness: (r, c) => r / (rows - 1),
    hintFor: (r, c) => r < rows - 1 ? 'Heavy: better low' : null,
  );
}

class _Cam {
  final Matrix4 view;
  final double zoom;
  final Offset pan;
  _Cam(this.view, this.zoom, this.pan);
}

bool closeCam = false;

_Cam fitCam(bool iso, Size cell) {
  if (closeCam) {
    final view = iso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    final s = newSession();
    final (world, zoom) = mergeCameraFrame(s.setup, s.recommended, view, cell.width, cell.height, floorY: dims.floorY, bottomUiPx: 60);
    final sc = Offset(cell.width / 2, cell.height / 2);
    final projected = Projection3D.project(world, view, zoom, sc);
    return _Cam(view, zoom, sc - projected);
  }
  final view = iso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
  final zoom = iso ? cell.width / (dims.width * 1.9) : cell.width / (dims.width * 1.55);
  final mid = v.Vector3(dims.width / 2, dims.floorY * 0.52, -500);
  final r = view.transformed3(mid);
  final want = Offset(cell.width / 2, cell.height / 2);
  final center = want - Offset(r.x * zoom, r.y * zoom);
  return _Cam(view, zoom, center - Offset(cell.width / 2, cell.height / 2));
}

void paintFrame(Canvas canvas, Size cell, MergeSession s, bool iso, String caption) {
  canvas.drawRect(Offset.zero & cell, Paint()..color = const Color(0xFF0B0F14));
  final cam = fitCam(iso, cell);
  final hidden = {'donor', 'surv'};
  SceneRenderer(
    lumber: buildRackLumber(dims, frameColor: const Color(0xFF8D6E63), postColor: const Color(0xFF5D4037)),
    totes: rackTotes(hidden),
    activeTote: null,
    ghostBox: null,
    rotateX: 0,
    rotateY: 0,
    isIso: iso,
    zoom: cam.zoom,
    pan: cam.pan,
    floorTexture: 'void',
    showInteractiveEmojis: false,
    gridRows: rows,
    gridCols: cols,
    faceDisplayMode: 'hidden',
  ).paint(canvas, cell);
  // Organizer backdrop, as in the overlay.
  canvas.drawRect(Offset.zero & cell, Paint()..color = Colors.black.withOpacity(0.35));
  OrganizerVfxPainter(
    scene: s.buildScene(accent: accent),
    viewMatrix: cam.view,
    zoom: cam.zoom,
    screenCenter: Offset(cell.width / 2, cell.height / 2) + cam.pan,
    accent: accent,
  ).paint(canvas, cell);
  final tp = TextPainter(
    text: TextSpan(text: caption, style: const TextStyle(color: Colors.white, fontSize: 14)),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: cell.width - 12);
  tp.paint(canvas, const Offset(8, 6));
}

Future<void> writeSheet(String path, List<void Function(Canvas, Size)> frames, {int perRow = 4, Size cell = const Size(420, 520)}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final rowsN = (frames.length / perRow).ceil();
  for (int i = 0; i < frames.length; i++) {
    canvas.save();
    canvas.translate((i % perRow) * cell.width, (i ~/ perRow) * cell.height);
    canvas.clipRect(Offset.zero & cell);
    frames[i](canvas, cell);
    canvas.restore();
  }
  final img = await rec.endRecording().toImage((perRow * cell.width).round(), (rowsN * cell.height).round());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(bytes!.buffer.asUint8List());
}

/// Run a session at 60 fps, calling [script] each frame, capturing at [shots].
Future<List<void Function(Canvas, Size)>> run(MergeSession s, List<double> shots, bool iso,
    {void Function(MergeSession, double)? script, List<String>? events}) async {
  final frames = <void Function(Canvas, Size)>[];
  double t = 0;
  int next = 0;
  while (next < shots.length) {
    script?.call(s, t);
    for (final e in s.update(t)) {
      events?.add('${t.toStringAsFixed(2)} ${e.type.name}${e.slot != null ? ' ${e.slot}' : ''}');
    }
    if (t >= shots[next] - 1e-9) {
      // Snapshot by painting into a picture now (state changes later).
      final rec = ui.PictureRecorder();
      final cell = const Size(420, 520);
      final label = 't=${t.toStringAsFixed(2)}s  ${_phaseName(s)}';
      paintFrame(Canvas(rec), cell, s, iso, label);
      final pic = rec.endRecording();
      frames.add((c, size) => c.drawPicture(pic));
      next++;
    }
    t += 1 / 60;
  }
  return frames;
}

String _phaseName(MergeSession s) {
  final t = s.elapsed;
  if (s.isDocked) return 'docked';
  if (s.isFlying) return 'dock flight';
  if (s.isGrabbing) return 'grabbed${s.hoverSlot != null ? ' over ${s.hoverSlot}' : ''}';
  if (s.isHovering) return 'hover (AI places in ${s.countdownRemaining.toStringAsFixed(1)}s)';
  if (t < MergeTiming.vortexStart) return 'lift';
  if (t < MergeTiming.impactStart) return 'vortex';
  if (t < MergeTiming.obliterateStart) return 'impact';
  return 'obliterate';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Platform.environment['VFX_FRAMES_DIR'];

  test('merge with grab + drag + dock (iso)', () async {
    final s = newSession();
    final events = <String>[];
    // Grab at 4.3 s, drag toward slot (1,4) at the mooring depth, release at 5.0 s.
    final grabFrom = v.Vector3.zero();
    final target = MergeSession.slotCenter(1, 4) + v.Vector3(0, 0, -(RackDimensions.toteSize().z + 220));
    final frames = await run(
      s,
      [0.15, 0.6, 1.0, 1.35, 1.6, 1.7, 1.82, 2.1, 2.5, 3.0, 3.4, 4.0, 4.6, 4.95, 5.25, 5.7],
      true,
      events: events,
      script: (s, t) {
        if (t >= 4.3 && t < 4.3 + 1 / 60) {
          s.beginGrab();
          grabFrom.setFrom(s.survivorPos);
        }
        if (s.isGrabbing) {
          final k = ((t - 4.3) / 0.6).clamp(0.0, 1.0);
          final p = grabFrom + (target - grabFrom) * k;
          s.dragTo(p, k > 0.7 ? (1, 4) : null);
        }
        if (t >= 5.0 && s.isGrabbing) s.endGrab(t);
      },
    );
    expect(events.any((e) => e.contains('impact')), isTrue);
    expect(events.any((e) => e.contains('shatter')), isTrue);
    expect(events.any((e) => e.contains('confetti')), isTrue);
    expect(events.any((e) => e.contains('docked (1, 4)')), isTrue, reason: events.join('\n'));
    expect(events.any((e) => e.contains('autoPlace')), isFalse);
    if (outDir != null) {
      await Directory(outDir).create(recursive: true);
      await writeSheet('$outDir/merge_grab_iso.png', frames);
      await File('$outDir/merge_grab_iso_events.txt').writeAsString(events.join('\n'));
    }
  });

  test('merge with no interaction: AI places it (front)', () async {
    final s = newSession();
    final events = <String>[];
    final frames = await run(s, [0.6, 1.3, 1.75, 2.3, 3.2, 4.2, 5.5, 6.6, 7.2, 7.75], false, events: events);
    final auto = events.firstWhere((e) => e.contains('autoPlace'));
    expect(double.parse(auto.split(' ').first), closeTo(MergeTiming.hoverStart + 4.0, 0.05));
    expect(events.any((e) => e.contains('docked (4, 2)')), isTrue, reason: events.join('\n'));
    if (outDir != null) {
      await writeSheet('$outDir/merge_auto_front.png', frames, perRow: 5);
      await File('$outDir/merge_auto_front_events.txt').writeAsString(events.join('\n'));
    }
  });

  test('app camera framing (iso, close)', () async {
    closeCam = true;
    final s = newSession();
    final frames = await run(s, [0.3, 0.9, 1.3, 1.55, 1.7, 1.9, 2.3, 3.5], true);
    closeCam = false;
    if (outDir != null) await writeSheet('$outDir/merge_close_iso.png', frames, perRow: 4);
  });

  test('hover bob over time (front, zoomed strip)', () async {
    final s = newSession();
    final frames = await run(s, [3.4, 3.7, 4.0, 4.3, 4.6, 4.9], false);
    if (outDir != null) await writeSheet('$outDir/hover_bob_front.png', frames, perRow: 6);
  });
}
