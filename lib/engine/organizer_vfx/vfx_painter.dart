// Organizer VFX painter: real oriented 3D boxes (tumbling totes, debris
// panels, lids), the Saturn-ring vortex, ribbon trails, impact flash and
// shockwave, item chips, and the hover/dock helpers (ghost slot, tether,
// hover shadow, magnet highlight).
//
// Shares Projection3D with SceneRenderer so everything lines up with the
// rack; SceneRenderer itself is untouched (goldens stay locked).
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;

import '../projection_3d.dart';

class VfxBox {
  final v.Vector3 center;
  final v.Quaternion rotation;
  final v.Vector3 size;
  final Color body;
  final Color? lid; // null = no lid (debris panel)
  final double opacity;
  final Color? glow;

  const VfxBox({
    required this.center,
    required this.rotation,
    required this.size,
    required this.body,
    this.lid,
    this.opacity = 1.0,
    this.glow,
  });
}

class VfxChip {
  final v.Vector3 position;
  final String text;
  final double opacity;
  final double scale;
  const VfxChip(this.position, this.text, this.opacity, this.scale);
}

class VfxTrail {
  final List<v.Vector3> points; // oldest first
  final Color color;
  const VfxTrail(this.points, this.color);
}

class VfxScene {
  List<VfxBox> boxes = [];
  List<VfxTrail> trails = [];
  List<VfxChip> chips = [];

  // Saturn ring vortex
  v.Vector3? ringCenter;
  v.Vector3 e1 = v.Vector3(1, 0, 0), e2 = v.Vector3(0, 0, -1);
  double ringRadius = 0, ringAngle = 0, ringIntensity = 0;
  double tornado = 0; // 0..1 funnel strength (vortex phase only)
  int seed = 0;

  // Impact
  v.Vector3? flashAt;
  double flash = 0, shockRadius = 0, shockAlpha = 0;
  double shakeX = 0, shakeY = 0;

  // Hover / dock helpers
  v.Vector3? ghostCenter;
  v.Vector3? ghostSize;
  double ghostPulse = 0;
  v.Vector3? tetherFrom, tetherTo;
  v.Vector3? shadowAt;
  double shadowWidth = 0, shadowAlpha = 0;
  v.Vector3? highlightCenter;
  v.Vector3? highlightSize;
  Color highlightColor = Colors.greenAccent;
  String? badge;
  v.Vector3? badgeAt;
  String? hint;
  v.Vector3? hintAt;
}

class OrganizerVfxPainter extends CustomPainter {
  final VfxScene scene;
  final Matrix4 viewMatrix;
  final double zoom;
  final Offset screenCenter;
  final Color accent;

  OrganizerVfxPainter({
    required this.scene,
    required this.viewMatrix,
    required this.zoom,
    required this.screenCenter,
    required this.accent,
  });

  Offset _p(v.Vector3 w) => Projection3D.project(w, viewMatrix, zoom, screenCenter);
  double _depth(v.Vector3 w) => viewMatrix.transformed3(w.clone()).z;

  // Light direction in view space (from upper-left-front; +y is down).
  static final v.Vector3 _light = v.Vector3(0.35, 0.75, 0.55)..normalize();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(scene.shakeX, scene.shakeY);

    _drawShadow(canvas);
    _drawGhostAndHighlight(canvas);
    _drawTether(canvas);
    _drawTornado(canvas);
    _drawRing(canvas, back: true);
    _drawTrails(canvas);

    final boxes = [...scene.boxes]..sort((a, b) => _depth(b.center).compareTo(_depth(a.center)));
    for (final b in boxes) {
      _drawToteOrPanel(canvas, b);
    }

    _drawRing(canvas, back: false);
    _drawChips(canvas);
    _drawFlash(canvas);
    _drawBadge(canvas);

    canvas.restore();
  }

  // ------------------------------------------------------------- boxes
  static const _faces = <(List<int>, List<double>)>[
    // corner index = (x>0?1:0) | (y>0?2:0) | (z>0?4:0)
    ([0, 1, 3, 2], [0, 0, -1]), // front  (-z, toward viewer)
    ([4, 6, 7, 5], [0, 0, 1]), // back
    ([0, 4, 5, 1], [0, -1, 0]), // top    (-y is up)
    ([2, 3, 7, 6], [0, 1, 0]), // bottom
    ([0, 2, 6, 4], [-1, 0, 0]), // left
    ([1, 5, 7, 3], [1, 0, 0]), // right
  ];

  void _drawToteOrPanel(Canvas c, VfxBox b) {
    if (b.opacity <= 0.01) return;
    if (b.glow != null) {
      final p = _p(b.center);
      c.drawCircle(
          p,
          b.size.x * zoom * 0.95,
          Paint()
            ..color = b.glow!.withOpacity(0.35 * b.opacity)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
    }
    _drawOrientedBox(c, b.center, b.rotation, b.size, b.body, b.opacity);
    if (b.lid != null) {
      final lidH = b.size.y * 0.2;
      final lidCenter = b.center + b.rotation.rotated(v.Vector3(0, -b.size.y / 2 - lidH / 2, 0));
      _drawOrientedBox(c, lidCenter, b.rotation, v.Vector3(b.size.x * 1.08, lidH, b.size.z * 1.08), b.lid!, b.opacity);
    }
  }

  void _drawOrientedBox(Canvas c, v.Vector3 center, v.Quaternion q, v.Vector3 size, Color color, double opacity) {
    final h = size * 0.5;
    final pts = List<Offset>.generate(8, (i) {
      final local = v.Vector3((i & 1) != 0 ? h.x : -h.x, (i & 2) != 0 ? h.y : -h.y, (i & 4) != 0 ? h.z : -h.z);
      return _p(center + q.rotated(local));
    });
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.black.withOpacity(0.55 * opacity);
    for (final (idx, n) in _faces) {
      final nw = q.rotated(v.Vector3(n[0], n[1], n[2]));
      final nv = viewMatrix.rotated3(nw);
      if (nv.z >= -1e-4) continue; // back-facing
      final lit = 0.5 + 0.5 * max(0.0, -nv.dot(_light));
      final col = Color.lerp(Colors.black, color, lit)!.withOpacity(opacity);
      final path = Path()..moveTo(pts[idx[0]].dx, pts[idx[0]].dy);
      for (int k = 1; k < 4; k++) {
        path.lineTo(pts[idx[k]].dx, pts[idx[k]].dy);
      }
      path.close();
      c.drawPath(path, Paint()..color = col);
      c.drawPath(path, edge);
    }
  }

  // -------------------------------------------------------------- ring
  void _drawRing(Canvas c, {required bool back}) {
    final rc = scene.ringCenter;
    if (rc == null || scene.ringIntensity <= 0.01 || scene.ringRadius <= 0) return;
    final cDepth = _depth(rc);
    final rnd = Random(scene.seed);
    const n = 120;
    final dust = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < n; i++) {
      final band = 0.85 + rnd.nextDouble() * 0.9; // ring width
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final a = 2 * pi * i / n + scene.ringAngle * speed;
      final lift = (rnd.nextDouble() - 0.5) * 80;
      final w = rc + scene.e1 * (cos(a) * scene.ringRadius * band) + scene.e2 * (sin(a) * scene.ringRadius * band) + v.Vector3(0, lift, 0);
      final isBack = _depth(w) > cDepth;
      if (isBack != back) continue;
      final p = _p(w);
      final col = i % 3 == 0 ? Colors.orangeAccent : (i % 3 == 1 ? accent : Colors.white);
      dust.color = col.withOpacity((back ? 0.45 : 0.85) * scene.ringIntensity);
      c.drawCircle(p, (2.0 + rnd.nextDouble() * 3.0) * (back ? 0.8 : 1.0), dust);
    }
    if (!back) {
      // Glowing ring band (two arcs make the Saturn ellipse read clearly).
      final path = Path();
      for (int k = 0; k <= 64; k++) {
        final a = 2 * pi * k / 64;
        final w = rc + scene.e1 * (cos(a) * scene.ringRadius * 1.25) + scene.e2 * (sin(a) * scene.ringRadius * 1.25);
        final p = _p(w);
        if (k == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16
            ..color = accent.withOpacity(0.32 * scene.ringIntensity)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white.withOpacity(0.6 * scene.ringIntensity));
    }
  }

  /// Tornado funnel: three helical strands spinning up out of the ring,
  /// narrowing with height, rotating with the (accelerating) ring angle.
  void _drawTornado(Canvas c) {
    final rc = scene.ringCenter;
    if (rc == null || scene.tornado <= 0.02 || scene.ringRadius <= 0) return;
    final height = scene.ringRadius * 2.4;
    for (int k = 0; k < 3; k++) {
      Offset? prev;
      for (int i = 0; i <= 48; i++) {
        final s = i / 48;
        final r = scene.ringRadius * (1.2 - 0.85 * s);
        final a = scene.ringAngle * 1.4 + k * 2 * pi / 3 + s * 7;
        final w = rc + v.Vector3(cos(a) * r, -height * s + scene.ringRadius * 0.15, sin(a) * r);
        final p = _p(w);
        if (prev != null) {
          final fade = (1 - s) * scene.tornado;
          c.drawLine(
              prev,
              p,
              Paint()
                ..strokeCap = StrokeCap.round
                ..strokeWidth = 1 + 4 * (1 - s)
                ..color = (k == 1 ? Colors.orangeAccent : accent).withOpacity(0.55 * fade));
        }
        prev = p;
      }
    }
  }

  // ------------------------------------------------------------ trails
  void _drawTrails(Canvas c) {
    for (final t in scene.trails) {
      if (t.points.length < 2) continue;
      final pts = t.points.map(_p).toList();
      for (int i = 0; i < pts.length - 1; i++) {
        final f = (i + 1) / pts.length; // 0 old .. 1 new
        c.drawLine(
            pts[i],
            pts[i + 1],
            Paint()
              ..color = t.color.withOpacity(0.65 * f)
              ..strokeWidth = 2 + 9 * f
              ..strokeCap = StrokeCap.round);
      }
    }
  }

  // ------------------------------------------------------------- flash
  void _drawFlash(Canvas c) {
    final at = scene.flashAt;
    if (at == null) return;
    final p = _p(at);
    if (scene.shockAlpha > 0.01 && scene.shockRadius > 0) {
      final r = scene.shockRadius * zoom;
      c.drawOval(
          Rect.fromCenter(center: p, width: r * 2, height: r * 0.9),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 + 5 * scene.shockAlpha
            ..color = Color.lerp(Colors.white, accent, 1 - scene.shockAlpha)!.withOpacity(0.75 * scene.shockAlpha * scene.shockAlpha));
    }
    if (scene.flash > 0.01) {
      final r = 40 + 260 * zoom * 3 * scene.flash;
      c.drawCircle(
          p,
          r,
          Paint()
            ..shader = ui.Gradient.radial(p, r, [
              Colors.white.withOpacity(0.95 * scene.flash),
              accent.withOpacity(0.45 * scene.flash),
              Colors.transparent,
            ], [0.0, 0.35, 1.0]));
    }
  }

  // ------------------------------------------------------------- chips
  void _drawChips(Canvas c) {
    for (final chip in scene.chips) {
      if (chip.opacity <= 0.02) continue;
      final p = _p(chip.position);
      final tp = TextPainter(
        text: TextSpan(
          text: chip.text,
          style: TextStyle(fontSize: 13 * chip.scale, color: Colors.white.withOpacity(chip.opacity), fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 120);
      final rect = Rect.fromCenter(center: p, width: tp.width + 14, height: tp.height + 8);
      c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()..color = Colors.black.withOpacity(0.7 * chip.opacity));
      c.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = accent.withOpacity(0.8 * chip.opacity));
      tp.paint(c, rect.topLeft + const Offset(7, 4));
    }
  }

  // ------------------------------------------------------ hover helpers
  void _drawShadow(Canvas c) {
    final at = scene.shadowAt;
    if (at == null || scene.shadowAlpha <= 0.01) return;
    final p = _p(at);
    final w = scene.shadowWidth * zoom;
    c.drawOval(
        Rect.fromCenter(center: p, width: w, height: w * 0.28),
        Paint()
          ..color = Colors.black.withOpacity(0.55 * scene.shadowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    c.drawOval(
        Rect.fromCenter(center: p, width: w * 0.7, height: w * 0.18),
        Paint()
          ..color = accent.withOpacity(0.18 * scene.shadowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
  }

  void _drawSlotOutline(Canvas c, v.Vector3 center, v.Vector3 size, Color color, double alpha, {bool dashed = false, bool fill = false}) {
    final h = size * 0.5;
    final corners = List<Offset>.generate(8, (i) {
      return _p(center + v.Vector3((i & 1) != 0 ? h.x : -h.x, (i & 2) != 0 ? h.y : -h.y, (i & 4) != 0 ? h.z : -h.z));
    });
    const edges = [
      [0, 1], [1, 3], [3, 2], [2, 0], // front
      [4, 5], [5, 7], [7, 6], [6, 4], // back
      [0, 4], [1, 5], [2, 6], [3, 7],
    ];
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color.withOpacity(alpha);
    if (fill) {
      final front = Path()
        ..moveTo(corners[0].dx, corners[0].dy)
        ..lineTo(corners[1].dx, corners[1].dy)
        ..lineTo(corners[3].dx, corners[3].dy)
        ..lineTo(corners[2].dx, corners[2].dy)
        ..close();
      c.drawPath(front, Paint()..color = color.withOpacity(alpha * 0.22));
    }
    for (final e in edges) {
      if (dashed) {
        _dashedLine(c, corners[e[0]], corners[e[1]], paint, 8, 6);
      } else {
        c.drawLine(corners[e[0]], corners[e[1]], paint);
      }
    }
  }

  void _drawGhostAndHighlight(Canvas c) {
    if (scene.ghostCenter != null && scene.ghostSize != null) {
      _drawSlotOutline(c, scene.ghostCenter!, scene.ghostSize!, accent, 0.35 + 0.45 * scene.ghostPulse, dashed: true, fill: true);
    }
    if (scene.highlightCenter != null && scene.highlightSize != null) {
      _drawSlotOutline(c, scene.highlightCenter!, scene.highlightSize!, scene.highlightColor, 0.95, fill: true);
    }
    if (scene.hint != null && scene.hintAt != null) {
      _label(c, _p(scene.hintAt!) + const Offset(0, -18), scene.hint!, Colors.orangeAccent);
    }
  }

  void _drawTether(Canvas c) {
    if (scene.tetherFrom == null || scene.tetherTo == null) return;
    final a = _p(scene.tetherFrom!), b = _p(scene.tetherTo!);
    // Slight sag so it reads like a mooring line.
    final mid = Offset((a.dx + b.dx) / 2, max(a.dy, b.dy) + 18);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = accent.withOpacity(0.55);
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        c.drawPath(m.extractPath(d, min(d + 7, m.length)), paint);
        d += 12;
      }
    }
  }

  void _drawBadge(Canvas c) {
    if (scene.badge == null || scene.badgeAt == null) return;
    _label(c, _p(scene.badgeAt!), scene.badge!, accent);
  }

  void _label(Canvas c, Offset at, String text, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(center: at, width: tp.width + 16, height: tp.height + 8);
    c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)), Paint()..color = color.withOpacity(0.92));
    tp.paint(c, rect.topLeft + const Offset(8, 4));
  }

  void _dashedLine(Canvas c, Offset a, Offset b, Paint p, double dash, double gap) {
    final d = b - a;
    final len = d.distance;
    if (len < 1) return;
    final dir = d / len;
    double s = 0;
    while (s < len) {
      final e = min(s + dash, len);
      c.drawLine(a + dir * s, a + dir * e, p);
      s += dash + gap;
    }
  }

  @override
  bool shouldRepaint(OrganizerVfxPainter old) => true;
}
