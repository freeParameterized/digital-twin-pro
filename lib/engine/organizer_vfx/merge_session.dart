// One merge, start to dock: drives the choreography, the debris sim, item
// chips, the bobbing hover, grab/drag, the countdown and the dock flight,
// and builds the VfxScene to paint each frame.
//
// No widgets: the overlay feeds it time (seconds) and gestures and reacts to
// the events it returns (sounds, haptics, confetti, docked). That keeps it
// testable and lets an offscreen test render the whole sequence to PNGs.
import 'dart:math';
import 'dart:ui' show Color;

import 'package:vector_math/vector_math_64.dart';

import '../scene_builder.dart';
import 'hover_motion.dart';
import 'merge_choreography.dart';
import 'rigid_body.dart';
import 'vfx_painter.dart';

enum MergeEventType { impact, shatter, confetti, autoPlace, docked }

class MergeEvent {
  final MergeEventType type;
  final Vector3? at; // world point (confetti)
  final (int, int)? slot; // docked
  const MergeEvent(this.type, {this.at, this.slot});
}

class MergeSession {
  final String donorId, survivorId;
  final MergeSetup setup;
  final Color donorBody, donorLid, survivorBody, survivorLid;
  final List<String> chipTexts;
  final int survivorItemsBefore;
  final int rows, cols;
  final double floorY;
  final double countdownLen;
  final double Function(int r, int c)? goodness; // 0..1 for slot tint
  final String? Function(int r, int c)? hintFor;

  (int, int) recommended;
  final double startTime;

  static const double flightLen = 0.6;

  MergeSession({
    required this.donorId,
    required this.survivorId,
    required this.setup,
    required this.donorBody,
    required this.donorLid,
    required this.survivorBody,
    required this.survivorLid,
    required this.chipTexts,
    required this.survivorItemsBefore,
    required this.rows,
    required this.cols,
    required this.recommended,
    required this.startTime,
    double? floorY,
    this.countdownLen = 4.0,
    this.goodness,
    this.hintFor,
  }) : floorY = floorY ?? RackDimensions(rows: rows, cols: cols).floorY;

  // ---------------------------------------------------------------- state
  double _now = 0;
  double? _last;
  bool _impactFired = false, _shattered = false, _confettiFired = false;
  double _shatterAt = 0;
  DebrisWorld? _debris;
  HoverMotion? _hover;
  double _countdownStart = 0;

  bool _grabbing = false;
  Vector3? _grabPos;
  (int, int)? hoverSlot; // magnet target while dragging

  (int, int)? _flightTarget;
  double _flightStart = 0;
  Vector3? _flightFromPos;
  Quaternion? _flightFromRot;
  bool _docked = false;
  (int, int)? _forcedDock;

  Vector3 survivorPos = Vector3.zero();
  Quaternion survivorRot = Quaternion.identity();
  final List<Vector3> _trailDonor = [], _trailSurvivor = [];
  MergeFrame? _frame;

  Vector3 get toteSize => setup.toteSize;
  double get elapsed => _now - startTime;
  bool get isHovering => _hover != null && _flightTarget == null && !_docked && _forcedDock == null;
  bool get isGrabbing => _grabbing;
  bool get isFlying => _flightTarget != null && !_docked;
  bool get isDocked => _docked || _forcedDock != null;
  double get countdownRemaining =>
      isHovering && !_grabbing ? max(0.0, countdownLen - (_now - _countdownStart)) : countdownLen;
  double get countdownFraction => (countdownRemaining / countdownLen).clamp(0.0, 1.0);

  /// Items now visible in the survivor (ticks up as chips arrive).
  int get absorbedChips {
    if (!_shattered) return 0;
    int n = 0;
    for (int i = 0; i < chipTexts.length; i++) {
      if (_now >= _chipStart(i) + _chipLen) n++;
    }
    return n;
  }

  static Vector3 slotCenter(int r, int c) => RackDimensions.slotPosition(r, c) + RackDimensions.toteSize() * 0.5;

  double _chipStart(int i) => startTime + MergeTiming.obliterateStart + 0.08 + i * 0.07;
  static const double _chipLen = 0.6;

  // -------------------------------------------------------------- update
  List<MergeEvent> update(double now) {
    _now = now;
    final dt = _last == null ? 0.0 : (now - _last!).clamp(0.0, 0.1);
    _last = now;
    final events = <MergeEvent>[];
    final t = elapsed;

    // Choreography up to the hover.
    if (t < MergeTiming.hoverStart) {
      final f = mergeFrameAt(setup, t);
      _frame = f;
      survivorPos = f.survivorPos.clone();
      survivorRot = f.survivorRot;
      if (f.phase == MergePhase.vortex || f.phase == MergePhase.impact) {
        _pushTrail(_trailDonor, f.donorPos);
        _pushTrail(_trailSurvivor, f.survivorPos);
      } else if (_trailDonor.isNotEmpty) {
        _trailDonor.removeAt(0);
        if (_trailSurvivor.isNotEmpty) _trailSurvivor.removeAt(0);
      }
    } else {
      _frame = null;
      _trailDonor.clear();
      _trailSurvivor.clear();
    }

    if (!_impactFired && t >= MergeTiming.impactStart) {
      _impactFired = true;
      events.add(const MergeEvent(MergeEventType.impact));
    }

    if (!_shattered && t >= MergeTiming.obliterateStart) {
      _shattered = true;
      _shatterAt = now;
      final last = mergeFrameAt(setup, MergeTiming.obliterateStart - 1e-6);
      var away = last.donorPos - last.survivorPos;
      if (away.length2 < 1e-6) away = Vector3(1, 0, 0);
      away.normalize();
      _debris = DebrisWorld(floorY: floorY)
        ..bodies.addAll(shatterTote(
          center: last.donorPos,
          rotation: last.donorRot,
          size: toteSize,
          body: donorBody,
          lid: donorLid,
          baseVelocity: away * 900,
          impactDir: away,
          seed: setup.seed,
        ));
      events.add(const MergeEvent(MergeEventType.shatter));
    }

    // Debris: ragdoll collapse, then dissolve into confetti.
    final debris = _debris;
    if (debris != null) {
      debris.step(dt);
      final since = now - _shatterAt;
      if (!_confettiFired && since >= 0.95) {
        _confettiFired = true;
        final c = debris.bodies.fold(Vector3.zero(), (a, b) => a + b.position) / debris.bodies.length.toDouble();
        events.add(MergeEvent(MergeEventType.confetti, at: c));
      }
      final fade = ((since - 0.9) / 0.35).clamp(0.0, 1.0);
      for (final b in debris.bodies) {
        b.opacity = 1 - fade;
      }
      if (fade >= 1) _debris = null;
    }

    // Hover handoff.
    if (_hover == null && t >= MergeTiming.hoverStart && _forcedDock == null) {
      final sc = slotCenter(recommended.$1, recommended.$2);
      _hover = HoverMotion(
        mooring: mooringFor(sc, toteSize),
        dockPoint: sc,
        from: survivorRestPos(setup),
        t0: now,
        seed: setup.seed,
      );
      _countdownStart = now;
    }

    if (_forcedDock != null) {
      survivorPos = slotCenter(_forcedDock!.$1, _forcedDock!.$2);
      survivorRot = Quaternion.identity();
    } else if (_flightTarget != null) {
      final w = (now - _flightStart) / flightLen;
      final sc = slotCenter(_flightTarget!.$1, _flightTarget!.$2);
      final (p, q) = dockFlightAt(_flightFromPos!, _flightFromRot!, sc, toteSize, w);
      survivorPos = p;
      survivorRot = q;
      if (w >= 1 && !_docked) {
        _docked = true;
        events.add(MergeEvent(MergeEventType.docked, slot: _flightTarget));
      }
    } else if (_grabbing && _grabPos != null) {
      survivorPos = _grabPos!.clone();
      survivorRot = Quaternion.identity();
    } else if (_hover != null) {
      final pose = _hover!.poseAt(now);
      survivorPos = pose.position;
      survivorRot = pose.rotation;
      if (countdownRemaining <= 0) {
        _startFlight(recommended, now);
        events.add(const MergeEvent(MergeEventType.autoPlace));
      }
    }
    return events;
  }

  void _pushTrail(List<Vector3> list, Vector3 p) {
    list.add(p.clone());
    if (list.length > 18) list.removeAt(0);
  }

  // ------------------------------------------------------------ gestures
  void beginGrab() {
    if (!isHovering) return;
    _grabbing = true;
    _grabPos = survivorPos.clone();
  }

  void dragTo(Vector3 world, (int, int)? slot) {
    if (!_grabbing) return;
    _grabPos = world;
    hoverSlot = slot;
  }

  /// Release: dock on the magnet slot, or spring back to the mooring.
  void endGrab(double now) {
    if (!_grabbing) return;
    _grabbing = false;
    final slot = hoverSlot;
    hoverSlot = null;
    if (slot != null) {
      _startFlight(slot, now);
    } else {
      _hover?.restartFrom(survivorPos, now);
      _countdownStart = now;
    }
  }

  /// "Let AI place" / tap the ghost: fly to the recommended slot now.
  void letAiPlace(double now) {
    if (isHovering) _startFlight(recommended, now);
  }

  void _startFlight((int, int) slot, double now) {
    _flightTarget = slot;
    _flightStart = now;
    _flightFromPos = survivorPos.clone();
    _flightFromRot = survivorRot.clone();
  }

  /// Prime directive snap: where to commit right now.
  (int, int) snapTarget() {
    final target = _flightTarget ?? recommended;
    _forcedDock = target;
    return target;
  }

  // --------------------------------------------------------------- scene
  VfxScene buildScene({required Color accent}) {
    final s = VfxScene()..seed = setup.seed;
    final f = _frame;

    // Totes
    final glow = isHovering || _grabbing ? accent : null;
    s.boxes.add(VfxBox(
      center: survivorPos,
      rotation: survivorRot,
      size: toteSize,
      body: survivorBody,
      lid: survivorLid,
      glow: glow,
    ));
    if (f != null && f.donorAlive) {
      s.boxes.add(VfxBox(center: f.donorPos, rotation: f.donorRot, size: toteSize, body: donorBody, lid: donorLid));
    }
    final debris = _debris;
    if (debris != null) {
      for (final b in debris.bodies) {
        s.boxes.add(VfxBox(center: b.position, rotation: b.rotation, size: b.size, body: b.color, opacity: b.opacity));
      }
    }

    // Vortex + impact
    if (f != null) {
      s.ringCenter = f.ringCenter;
      s.e1 = f.e1;
      s.e2 = f.e2;
      s.ringRadius = f.ringRadius;
      s.ringAngle = f.ringAngle;
      s.ringIntensity = f.ringIntensity;
      s.tornado = f.phase == MergePhase.vortex ? f.phaseT : (f.phase == MergePhase.impact ? 1 - f.phaseT : 0);
      s.flashAt = setup.impactPoint;
      s.flash = f.flash;
      s.shockRadius = f.shockRadius;
      s.shockAlpha = f.shockAlpha;
      s.shakeX = f.shakeX;
      s.shakeY = f.shakeY;
      s.trails = [
        VfxTrail(List.of(_trailDonor), const Color(0xFFFFAB40)),
        VfxTrail(List.of(_trailSurvivor), accent),
      ];
    }

    // Item chips stream from the smash into the survivor.
    if (_shattered) {
      for (int i = 0; i < chipTexts.length; i++) {
        final st = _chipStart(i);
        final w = (_now - st) / _chipLen;
        if (w < 0 || w > 1) continue;
        final rnd = Random(setup.seed * 31 + i);
        final from = setup.impactPoint + Vector3((rnd.nextDouble() - 0.5) * 300, (rnd.nextDouble() - 0.5) * 200, -100);
        final to = survivorPos + Vector3(0, -toteSize.y * 0.4, 0);
        final ctrl = (from + to) * 0.5 + Vector3((rnd.nextDouble() - 0.5) * 400, -toteSize.y * 1.2, -150);
        final k = 1 - pow(1 - w, 2).toDouble();
        final mt = 1 - k;
        final p = from * (mt * mt) + ctrl * (2 * mt * k) + to * (k * k);
        final alpha = (w < 0.15 ? w / 0.15 : (w > 0.85 ? (1 - w) / 0.15 : 1.0)).clamp(0.0, 1.0);
        s.chips.add(VfxChip(p, chipTexts[i], alpha, 1.0 - 0.35 * k));
      }
      final added = absorbedChips;
      if (added > 0 && (!isDocked || _flightTarget != null)) {
        s.badge = '+$added item${added == 1 ? '' : 's'}';
        s.badgeAt = survivorPos + Vector3(0, -toteSize.y * 0.5 - toteSize.y * 0.45, 0);
      }
    }

    // Hover helpers
    if (_hover != null && !_docked && _forcedDock == null) {
      final target = _flightTarget ?? recommended;
      final sc = slotCenter(target.$1, target.$2);
      s.ghostCenter = sc;
      s.ghostSize = toteSize;
      s.ghostPulse = 0.5 + 0.5 * sin(2 * pi * 1.2 * _now);
      if (_flightTarget == null) {
        s.tetherFrom = survivorPos + Vector3(0, toteSize.y * 0.5, -toteSize.z * 0.5);
        s.tetherTo = sc + Vector3(0, toteSize.y * 0.5, -toteSize.z * 0.5);
        final pose = _hover!.poseAt(_now);
        s.shadowAt = Vector3(survivorPos.x, sc.y + toteSize.y * 0.5, sc.z - toteSize.z * 0.5);
        s.shadowWidth = toteSize.x * (0.95 - pose.bob / 600);
        s.shadowAlpha = (0.75 + pose.bob / 150).clamp(0.3, 1.0);
      }
      final hs = hoverSlot;
      if (_grabbing && hs != null) {
        final g = goodness?.call(hs.$1, hs.$2) ?? 1.0;
        s.highlightCenter = slotCenter(hs.$1, hs.$2);
        s.highlightSize = toteSize;
        s.highlightColor = g > 0.66
            ? const Color(0xFF69F0AE)
            : (g > 0.33 ? const Color(0xFFFFD740) : const Color(0xFFFF6E40));
        final hint = hintFor?.call(hs.$1, hs.$2);
        if (hint != null) {
          s.hint = hint;
          s.hintAt = s.highlightCenter! + Vector3(0, -toteSize.y * 0.6, -toteSize.z * 0.5);
        }
      }
    }
    return s;
  }
}

/// Camera framing for a merge: everything that moves (both slots, the
/// vortex, the debris floor, the mooring and dock slot) fits on screen,
/// biased upward so the bottom controls do not cover the action.
/// Returns the world point to centre and the zoom (as the canvas'
/// _animateCameraTo expects).
(Vector3, double) mergeCameraFrame(MergeSetup s, (int, int) dock, Matrix4 view, double screenW, double screenH,
    {double floorY = double.nan, double bottomUiPx = 140}) {
  final size = s.toteSize;
  final h = size * 0.5;
  final dockC = MergeSession.slotCenter(dock.$1, dock.$2);
  final pts = <Vector3>[
    s.donorStart - h, s.donorStart + h,
    s.survivorStart - h, s.survivorStart + h,
    s.impactPoint + Vector3(-s.peakRadius - h.x, -size.y * 2.6, -s.peakRadius),
    s.impactPoint + Vector3(s.peakRadius + h.x, 0, s.peakRadius),
    dockC - h, dockC + h,
    mooringFor(dockC, size) - h,
    if (!floorY.isNaN) Vector3(s.impactPoint.x, floorY, s.impactPoint.z),
  ];
  final mn = pts.first.clone(), mx = pts.first.clone();
  for (final p in pts) {
    Vector3.min(mn, p, mn);
    Vector3.max(mx, p, mx);
  }
  double minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
  for (int i = 0; i < 8; i++) {
    final c = Vector3((i & 1) != 0 ? mx.x : mn.x, (i & 2) != 0 ? mx.y : mn.y, (i & 4) != 0 ? mx.z : mn.z);
    final r = view.transformed3(c);
    minX = min(minX, r.x);
    maxX = max(maxX, r.x);
    minY = min(minY, r.y);
    maxY = max(maxY, r.y);
  }
  final availH = max(200.0, screenH - 120 - bottomUiPx * 1.6); // header + log + controls
  final zoom = min(screenW * 0.92 / max(1.0, maxX - minX), availH / max(1.0, maxY - minY)).clamp(0.05, 0.6);
  final center = (mn + mx) * 0.5;
  // Shift so the action sits above the bottom UI: move the view centre down
  // (screen +y) by half the reserved space, expressed in world units.
  final shiftPx = (bottomUiPx * 1.6 - 120) * 0.5;
  final inv = Matrix4.inverted(view);
  final worldShift = inv.rotated3(Vector3(0, shiftPx / zoom, 0));
  return (center + worldShift, zoom);
}
