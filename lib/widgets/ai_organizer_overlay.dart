import 'dart:math' show Random, sqrt, sin, cos, pi;
import 'dart:ui' as ui;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:vector_math/vector_math_64.dart' as v;
import '../engine/organizer_vfx/hover_motion.dart';
import '../engine/organizer_vfx/merge_choreography.dart';
import '../engine/organizer_vfx/merge_session.dart';
import '../engine/organizer_vfx/step_camera.dart';
import '../engine/organizer_vfx/vfx_painter.dart';
import '../engine/scene_builder.dart';
import '../models/tote.dart';
import '../services/smart_sort_planner.dart';
import '../services/sorting/sort_service.dart' show SortService;
import '../engine/projection_3d.dart';
import '../engine/instruction_execution_controller.dart';
import '../engine/topple_physics_controller.dart';
import '../models/instruction_step.dart';
import '../models/inventory_state.dart';
import '../services/sound_service.dart';
import '../l10n/l10n.dart';

/// AI ORGANIZER OVERLAY
/// 
/// Full cinematic execution mode with:
/// - Sequential step execution
/// - Saturn ring comet trails
/// - Planetary orbit swap animations
/// - Topple & dissolve removal physics
/// - Rolling log instruction list
/// - Camera auto-pilot centering
/// - PRIME DIRECTIVE: All animations interruptible
class AiOrganizerOverlay extends StatefulWidget {
  final List<InstructionStep> steps;
  final Function(List<InstructionStep> appliedSteps) onComplete;
  final VoidCallback onCancel;
  final Color accentColor;
  final Matrix4 viewMatrix;
  final double zoom;
  final Offset screenCenter;
  final Function(v.Vector3 center, double zoom)? onCameraUpdate;
  /// Applies a completed step; may return a Future (awaited before the 3D
  /// proxies hand over to the real totes).
  final Function(InstructionStep step, VisualMetadata meta)? onExecuteStep;

  /// Restores the data an applied step changed (real undo).
  final Future<void> Function(InstructionStep step)? onUndoStep;

  /// Tote ids the overlay is drawing as 3D proxies; the host hides them.
  final void Function(Set<String> ids)? onHiddenTotesChanged;
  
  final InventoryState? inventoryState;

  const AiOrganizerOverlay({
    super.key,
    required this.steps,
    required this.onComplete,
    required this.onCancel,
    this.accentColor = const Color(0xFF00FF41),
    required this.viewMatrix,
    required this.zoom,
    required this.screenCenter,
    this.onCameraUpdate,
    this.onExecuteStep,
    this.onUndoStep,
    this.onHiddenTotesChanged,
    this.inventoryState,
  });
  
  @override
  State<AiOrganizerOverlay> createState() => _AiOrganizerOverlayState();
}

class _AiOrganizerOverlayState extends State<AiOrganizerOverlay>
    with TickerProviderStateMixin {
  
  late InstructionExecutionController _execController;
  late TopplePhysicsController _toppleController;
  
  // Animation controllers for UI
  late AnimationController _pathController;
  late AnimationController _pulseController;
  late AnimationController _logSlideController;
  late ConfettiController _confettiController;
  
  // Trail history for Saturn rings
  List<v.Vector3> _boxTrailHistory = [];
  List<v.Vector3> _lidTrailHistory = [];
  
  // Current animation state
  double _swapProgress = 0.0;
  bool _showingTopple = false;
  
  // Completion state
  bool _allComplete = false;
  
  // Checkbox: checked steps will be applied when Apply is hit
  final Set<int> _checkedIndices = {};
  
  // Batch apply: queue of indices to execute in order
  List<int> _batchApplyQueue = [];
  int? _lastBatchExecutedIndex;

  // 3D VFX (merge vortex/hover/dock, swap/move flights)
  late final Ticker _vfxTicker;
  double _vfxNow = 0;
  MergeSession? _merge;
  _Exchange? _exchange;
  late ConfettiController _mergeConfetti;
  Offset? _mergeConfettiAt;
  List<Color> _mergeConfettiColors = const [];
  final Set<String> _hidden = {};
  bool _disposing = false;
  v.Vector3? _grabOffset;
  double _grabPlaneZ = 0;
  
  @override
  void initState() {
    super.initState();
    
    // Initialize execution controller
    _execController = InstructionExecutionController(vsync: this);
    _execController.loadSteps(widget.steps);
    
    // Wire up callbacks
    _execController.onCameraUpdate = (center, zoom) {
      widget.onCameraUpdate?.call(center, zoom);
    };
    _execController.onStepCamera = _frameStep;
    
    _execController.onAnimationProgress = (step, progress) {
      // No setState: the painters already repaint every frame via
      // _pathController, so rebuilding the whole overlay here only adds jank.
      _swapProgress = progress;
      _updateTrailHistory(step, progress);
      if ((step.actionType == ActionType.swap || step.actionType == ActionType.move) &&
          _exchange?.stepId != step.id) {
        _startExchange(step);
      }
    };
    
    _execController.onToppleStart = (step, meta) {
      setState(() => _showingTopple = true);
      _startToppleAnimation(step, meta);
    };
    
    _execController.onSwapStart = (step, meta) {
      _centerCameraBetweenTotes(step);
    };
    
    _execController.onStepComplete = (step) {
      setState(() {
        _showingTopple = false;
        _boxTrailHistory.clear();
        _lidTrailHistory.clear();
      });
      final isMerge = step.actionType == ActionType.merge;
      final session = isMerge ? _merge : null;
      final exchange = _exchange?.stepId == step.id ? _exchange : null;
      // Apply step immediately so tote disappears from rack
      dynamic applied;
      if (widget.onExecuteStep != null && step.visualMetadata != null) {
        applied = widget.onExecuteStep!(step, step.visualMetadata!);
      }
      // Keep drawing the proxies until the data has landed, then hand over.
      void handOver() {
        if (!mounted || _disposing) return;
        if (session != null) _endMerge(session);
        if (exchange != null) _endExchange(exchange);
      }
      if (applied is Future) {
        applied.whenComplete(handOver);
      } else {
        handOver();
      }
      // Reward: short confetti burst (merges burst at the debris instead)
      if (!isMerge) _confettiController.play();
      // Batch apply: execute next in queue
      if (_batchApplyQueue.isNotEmpty) {
        _lastBatchExecutedIndex = _batchApplyQueue.first;
        _batchApplyQueue.removeAt(0);
        if (_batchApplyQueue.isNotEmpty && mounted) {
          _execController.goToIndex(_batchApplyQueue.first);
          _execController.executeCurrentStep();
        } else {
          _execController.setSuppressAutoAdvance(false);
          if (_lastBatchExecutedIndex != null && mounted) {
            final nextIndex = _lastBatchExecutedIndex! + 1;
            if (nextIndex < widget.steps.length) {
              _execController.goToIndex(nextIndex);
            }
            _lastBatchExecutedIndex = null;
          }
          if (mounted) setState(() {});
        }
      }
    };
    
    _execController.addListener(() {
      if (mounted) setState(() {});
      
      // Check for all complete
      if (!_execController.hasMoreSteps && !_allComplete) {
        _allComplete = true;
        _showCompletionOverlay();
      }
    });
    
    _execController.onMergeStart = _startMerge;
    _execController.onMergeSnap = (step) => _merge?.snapTarget();
    _execController.onStepAborted = (step) {
      if (_disposing || !mounted) return;
      final m = _merge;
      if (m != null) _endMerge(m);
      final x = _exchange;
      if (x != null) _endExchange(x);
      setState(() => _showingTopple = false);
    };
    _execController.onStepUndone = (step) {
      widget.onUndoStep?.call(step);
    };

    _mergeConfetti = ConfettiController(duration: const Duration(milliseconds: 700));
    _vfxTicker = createTicker(_onVfxTick)..start();

    // Initialize topple controller
    _toppleController = TopplePhysicsController(vsync: this);
    final invState = widget.inventoryState;
    if (invState != null) {
      _toppleController.onGlassImpact = () {
        SoundService().playGlassImpact(invState);
      };
      _toppleController.onImpact = () {
        SoundService().triggerVibration(invState, type: HapticFeedbackType.heavy);
      };
    }
    _toppleController.onUpdate = (box, lid, phase) {
      setState(() {
        // Update trail history
        if (phase < 0.5) {
          _boxTrailHistory.add(box.position.clone());
          if (_boxTrailHistory.length > 20) _boxTrailHistory.removeAt(0);
          
          if (lid != null) {
            _lidTrailHistory.add(lid.position.clone());
            if (_lidTrailHistory.length > 20) _lidTrailHistory.removeAt(0);
          }
        }
      });
    };
    
    // UI animation controllers - smooth comet movement
    _pathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800), // one swap each way
    )..repeat(reverse: true); // ping-pong: no snap back to the start
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200), // Pulse
    )..repeat(reverse: true);
    
    _logSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    
    _confettiController = ConfettiController(duration: const Duration(milliseconds: 800));
    
    // Auto-focus first step
    if (widget.steps.isNotEmpty) {
      _centerCameraBetweenTotes(widget.steps.first);
    }
  }
  
  @override
  void dispose() {
    _disposing = true;
    _vfxTicker.dispose();
    _mergeConfetti.dispose();
    _execController.dispose();
    _toppleController.dispose();
    _pathController.dispose();
    _pulseController.dispose();
    _logSlideController.dispose();
    _confettiController.dispose();
    super.dispose();
  }
  
  void _updateTrailHistory(InstructionStep step, double progress) {
    // Generate trail points along the animation path
    // This would be called from the actual animation system
  }
  
  void _startToppleAnimation(InstructionStep step, VisualMetadata meta) {
    _toppleController.startTopple(
      startPosition: meta.launchPoint,
      meta: meta,
      toteSize: const Size(500, 450), // 20" x 18" in mm
    );
  }
  
  void _centerCameraBetweenTotes(InstructionStep step) => _frameStep(step);

  final GlobalKey _headerKey = GlobalKey();
  final GlobalKey _logKey = GlobalKey();

  /// Free screen band between the header and the rolling log, measured from
  /// the real widgets (fallbacks before the first layout).
  (double, double) _uiInsets(Size screen) {
    double top = MediaQuery.of(context).padding.top + 110;
    double bottom = MediaQuery.of(context).padding.bottom + 250;
    final hb = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (hb != null && hb.hasSize) top = hb.localToGlobal(Offset(0, hb.size.height)).dy + 8;
    final lb = _logKey.currentContext?.findRenderObject() as RenderBox?;
    if (lb != null && lb.hasSize) bottom = screen.height - lb.localToGlobal(Offset.zero).dy + 8;
    return (top, bottom);
  }

  /// Frames a step so its whole animation plays on screen with a margin:
  /// both bins, the flight path or swirl, and a slice of the neighbours.
  /// Close neighbours get a closer shot; far pairs pull back.
  bool _laidOut = false;

  void _frameStep(InstructionStep step) {
    if (!mounted) return;
    if (!_laidOut) {
      // Needs MediaQuery and the measured header/log: wait for first layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _laidOut = true;
        if (mounted) _frameStep(_execController.currentStep ?? step);
      });
      return;
    }
    final screen = MediaQuery.of(context).size;
    final inv = widget.inventoryState;
    final a = _toteById(step.sourceId);
    if (a == null || a.row < 0) {
      // Legacy step without a rack bin: old behaviour, but never too tight.
      final meta = step.visualMetadata;
      if (meta == null) return;
      widget.onCameraUpdate?.call((meta.launchPoint + meta.landingPoint) * 0.5, 0.2);
      return;
    }
    final from = (a.row, a.col);
    if (step.actionType == ActionType.merge) {
      final b = _toteById(step.targetId);
      if (b == null || b.row < 0) return;
      final dock = (step.dockRow ?? b.row, step.dockCol ?? b.col);
      final rows = inv?.gridRows ?? 5, cols = inv?.gridCols ?? 5;
      final (c, z) = mergeStepCameraFrame(from, (b.row, b.col), dock, widget.viewMatrix, screen.width, screen.height,
          floorY: RackDimensions(rows: rows, cols: cols).floorY);
      widget.onCameraUpdate?.call(c, z);
      return;
    }
    final tr = step.targetRow, tc = step.targetCol;
    if (tr == null || tc == null) return;
    final (top, bottom) = _uiInsets(screen);
    final (c, z) = exchangeCameraFrame(from, (tr, tc), widget.viewMatrix, screen.width, screen.height,
        swap: step.actionType == ActionType.swap, topUiPx: top, bottomUiPx: bottom);
    widget.onCameraUpdate?.call(c, z);
  }

  /// PRIME DIRECTIVE: Handle user input during animation
  /// Apply = apply current step, or all checked steps (batch)
  void _handleApply() {
    if (_execController.isExecuting) {
      _execController.cancelAndSnap();
      _toppleController.cancelAndSnap();
    }
    
    // Build list of steps to apply: all checked, or current if none checked
    final toApply = _checkedIndices.isNotEmpty
        ? (List<int>.from(_checkedIndices)..sort())
        : (_execController.currentStep != null ? [_execController.currentIndex] : []);
    
    if (toApply.isEmpty) return;
    
    // Clear checked for the ones we're applying
    for (final i in toApply) {
      _checkedIndices.remove(i);
    }
    
    if (toApply.length == 1) {
      // Single step: execute normally
      _execController.goToIndex(toApply.first);
      _execController.executeCurrentStep();
    } else {
      // Batch: execute in order with suppress auto-advance
      _batchApplyQueue = List.from(toApply);
      _execController.setSuppressAutoAdvance(true);
      _execController.goToIndex(_batchApplyQueue.first);
      _execController.executeCurrentStep();
    }
    
    _logSlideController.forward(from: 0);
  }
  
  void _handleSkip() {
    // Abort (nothing applied) and skip; a half-played step never lands.
    if (_execController.isExecuting) _toppleController.cancelAndSnap();
    _execController.skipCurrentStep();
    _logSlideController.forward(from: 0);
  }
  
  /// Next when checked: advance without applying, add current to checked
  void _handleNextChecked() {
    if (_execController.isExecuting) _toppleController.cancelAndSnap();
    
    _checkedIndices.add(_execController.currentIndex);
    _execController.advanceToNext();
    _logSlideController.forward(from: 0);
  }
  
  void _handleUndo() {
    // Abort anything running, then really revert the last applied step.
    if (_execController.isExecuting) _toppleController.cancelAndSnap();
    
    _execController.undoLastStep();
    _logSlideController.forward(from: 0);
  }
  
  void _handleNext() {
    // PRIME DIRECTIVE: If animation running, cancel and move to next
    if (_execController.isExecuting) {
      _execController.cancelAndSnap();
      _toppleController.cancelAndSnap();
    }
    
    _execController.nextStep();
    _logSlideController.forward(from: 0);
  }
  
  void _showCompletionOverlay() {
    final completedCount = _execController.results
        .where((r) => r.status == ExecutionStatus.completed)
        .length;
    
    // Show completion message
    if (completedCount == widget.steps.length) {
      // All applied - show success
    }
  }
  
  // ===================================================================
  // 3D VFX: merge (vortex -> smash -> collapse -> hover -> dock) and
  // swap/move flights. The real totes are hidden on the canvas while their
  // proxies fly, and handed back once the step's data has been applied.
  // ===================================================================

  Tote? _toteById(String? id) {
    if (id == null) return null;
    for (final t in widget.inventoryState?.allTotes ?? const <Tote>[]) {
      if (t.id == id) return t;
    }
    return null;
  }

  Tote? _toteAt(int r, int c) {
    for (final t in widget.inventoryState?.allTotes ?? const <Tote>[]) {
      if (t.row == r && t.col == c) return t;
    }
    return null;
  }

  (Color, Color) _colorsOf(Tote t) {
    final inv = widget.inventoryState;
    if (inv == null) return (t.bodyColor, t.lidColor);
    return (resolveBodyColor(t, inv.defaultBodyColor), resolveLidColor(t, inv.defaultLidColor));
  }

  void _pushHidden() => widget.onHiddenTotesChanged?.call(Set.of(_hidden));

  void _releaseHidden(Iterable<String?> ids) {
    final keep = <String?>{_merge?.donorId, _merge?.survivorId, _exchange?.aId, _exchange?.bId};
    for (final id in ids) {
      if (id != null && !keep.contains(id)) _hidden.remove(id);
    }
    _pushHidden();
  }

  void _startMerge(InstructionStep step) {
    final inv = widget.inventoryState;
    final donor = _toteById(step.sourceId);
    final survivor = _toteById(step.targetId);
    if (inv == null || donor == null || survivor == null || donor.row < 0 || survivor.row < 0) {
      // Nothing to animate (tote gone or on the floor): skip, never guess.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _execController.skipCurrentStep();
      });
      return;
    }
    final size = RackDimensions.toteSize();
    final setup = MergeSetup(
      donorStart: MergeSession.slotCenter(donor.row, donor.col),
      survivorStart: MergeSession.slotCenter(survivor.row, survivor.col),
      toteSize: size,
      seed: step.visualMetadata?.randomSeed ?? 0,
    );
    final recommended = (step.dockRow ?? survivor.row, step.dockCol ?? survivor.col);

    // Planner view for the drag tint ("heavy belongs low").
    final planner = SmartSortPlanner(rows: inv.gridRows, cols: inv.gridCols, labelFor: inv.formatSlotLabel);
    // Home edition: use each bin's saved category and its taxonomy weight.
    final all = [
      for (final t in inv.allTotes)
        PlannerTote.fromTote(t, inv.getDisplayName(t),
            category: t.category.isEmpty ? null : t.category,
            weight: t.category.isEmpty ? null : SortService.weightOf(t.category))
    ];
    PlannerTote viewOf(Tote t) => all.firstWhere((p) => p.id == t.id);
    var merged = planner.mergedView(viewOf(survivor), viewOf(donor));
    if (step.weightClass != null) {
      merged = PlannerTote(
          id: merged.id, label: merged.label, row: merged.row, col: merged.col,
          items: merged.items, weight: step.weightClass!, category: merged.category);
    }
    final rows = inv.gridRows;

    final chips = <String>[
      ...donor.emojis.characters.take(3),
      ...toteItemNames(donor).take(6),
    ];
    final (sb, sl) = _colorsOf(survivor);
    final (db, dl) = _colorsOf(donor);
    final batchMore = _batchApplyQueue.length > 1;

    setState(() {
      _merge = MergeSession(
        donorId: donor.id,
        survivorId: survivor.id,
        setup: setup,
        donorBody: db,
        donorLid: dl,
        survivorBody: sb,
        survivorLid: sl,
        chipTexts: chips.take(8).toList(),
        survivorItemsBefore: toteItemNames(survivor).length,
        rows: rows,
        cols: inv.gridCols,
        recommended: recommended,
        startTime: _vfxNow,
        countdownLen: batchMore ? 1.5 : 4.0,
        goodness: (r, c) => planner.slotGoodness(merged, r, c, all, ignoreIds: {donor.id}),
        hintFor: (r, c) {
          if (merged.weight == WeightClass.heavy && r < rows - 1) return context.l10n.organizerHeavyLow;
          if (merged.weight == WeightClass.light && r == rows - 1) return context.l10n.organizerLightHigh;
          return null;
        },
      );
      _mergeConfettiColors = [db, dl, widget.accentColor, Colors.amber, Colors.white];
      _mergeConfettiAt = null;
    });
    _hidden..add(donor.id)..add(survivor.id);
    _pushHidden();

    // Frame the whole act: both slots, the vortex, the floor and the dock.
    final screen = MediaQuery.of(context).size;
    final (center, zoom) = mergeCameraFrame(setup, recommended, widget.viewMatrix, screen.width, screen.height,
        floorY: RackDimensions(rows: rows, cols: inv.gridCols).floorY);
    widget.onCameraUpdate?.call(center, zoom);
  }

  void _onVfxTick(Duration elapsed) {
    _vfxNow = elapsed.inMicroseconds / 1e6;
    final m = _merge;
    if (m == null || !mounted) return;
    final inv = widget.inventoryState;
    for (final e in m.update(_vfxNow)) {
      switch (e.type) {
        case MergeEventType.impact:
          if (inv != null) {
            SoundService().playGlassImpact(inv);
            SoundService().triggerVibration(inv, type: HapticFeedbackType.heavy);
          }
        case MergeEventType.shatter:
          if (inv != null) SoundService().playImpact(inv);
        case MergeEventType.confetti:
          _mergeConfettiAt = Projection3D.project(e.at!, widget.viewMatrix, widget.zoom, widget.screenCenter);
          _mergeConfetti.play();
        case MergeEventType.autoPlace:
          if (inv != null) SoundService().triggerVibration(inv, type: HapticFeedbackType.selection);
        case MergeEventType.docked:
          if (inv != null) {
            SoundService().playImpact(inv);
            SoundService().triggerVibration(inv, type: HapticFeedbackType.medium);
          }
          final slot = e.slot!;
          _execController.completeMerge(slot.$1, slot.$2);
      }
    }
    if (mounted) setState(() {});
  }

  void _endMerge(MergeSession session) {
    if (_merge == session) _merge = null;
    _grabOffset = null;
    _releaseHidden([session.donorId, session.survivorId]);
    if (mounted) setState(() {});
  }

  void _startExchange(InstructionStep step) {
    final a = _toteById(step.sourceId);
    final tr = step.targetRow, tc = step.targetCol;
    if (a == null || a.row < 0 || tr == null || tc == null) return; // legacy step: comet preview only
    final b = step.actionType == ActionType.swap ? (_toteById(step.targetId) ?? _toteAt(tr, tc)) : null;
    final (ab, al) = _colorsOf(a);
    final bc = b == null ? null : _colorsOf(b);
    _exchange = _Exchange(
      stepId: step.id,
      aId: a.id,
      bId: b?.id,
      aFrom: MergeSession.slotCenter(a.row, a.col),
      aTo: MergeSession.slotCenter(tr, tc),
      aBody: ab,
      aLid: al,
      bBody: bc?.$1,
      bLid: bc?.$2,
    );
    _hidden.add(a.id);
    if (b != null) _hidden.add(b.id);
    _pushHidden();
  }

  VfxScene _exchangeScene(_Exchange x) {
    final s = VfxScene();
    final size = RackDimensions.toteSize();
    final (pa, qa) = exchangePoseAt(x.aFrom, x.aTo, size, _swapProgress, side: 1);
    x.trailA.add(pa.clone());
    if (x.trailA.length > 14) x.trailA.removeAt(0);
    s.boxes.add(VfxBox(center: pa, rotation: qa, size: size, body: x.aBody, lid: x.aLid, glow: widget.accentColor));
    s.trails.add(VfxTrail(List.of(x.trailA), widget.accentColor));
    if (x.bId != null) {
      final (pb, qb) = exchangePoseAt(x.aTo, x.aFrom, size, _swapProgress, side: -1);
      x.trailB.add(pb.clone());
      if (x.trailB.length > 14) x.trailB.removeAt(0);
      s.boxes.add(VfxBox(center: pb, rotation: qb, size: size, body: x.bBody!, lid: x.bLid, glow: Colors.orangeAccent));
      s.trails.add(VfxTrail(List.of(x.trailB), Colors.orangeAccent));
    }
    return s;
  }

  void _endExchange(_Exchange x) {
    if (_exchange == x) _exchange = null;
    _releaseHidden([x.aId, x.bId]);
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------- grab & dock
  Rect _projectedBox(v.Vector3 center, v.Quaternion rot, v.Vector3 size, {double lid = 0}) {
    final h = size * 0.5;
    Rect? r;
    for (int i = 0; i < 8; i++) {
      final local = v.Vector3((i & 1) != 0 ? h.x : -h.x, (i & 2) != 0 ? h.y : -h.y - lid, (i & 4) != 0 ? h.z : -h.z);
      final p = Projection3D.project(center + rot.rotated(local), widget.viewMatrix, widget.zoom, widget.screenCenter);
      final pr = Rect.fromPoints(p, p);
      r = r == null ? pr : r.expandToInclude(pr);
    }
    return r!;
  }

  (int, int)? _slotUnder(Offset p) {
    final inv = widget.inventoryState;
    if (inv == null) return null;
    (int, int)? best;
    double bestD = RackDimensions.slotPitch * widget.zoom * 0.75;
    for (int r = 0; r < inv.gridRows; r++) {
      for (int c = 0; c < inv.gridCols; c++) {
        final sp = Projection3D.project(MergeSession.slotCenter(r, c), widget.viewMatrix, widget.zoom, widget.screenCenter);
        final d = (sp - p).distance;
        if (d < bestD) {
          bestD = d;
          best = (r, c);
        }
      }
    }
    return best;
  }

  void _onGrabStart(DragStartDetails d) {
    final m = _merge;
    if (m == null || !m.isHovering) return;
    final hit = _projectedBox(m.survivorPos, m.survivorRot, m.toteSize, lid: m.toteSize.y * 0.2).inflate(28);
    if (!hit.contains(d.localPosition)) return;
    _grabPlaneZ = m.survivorPos.z;
    final world = Projection3D.unprojectToPlane(d.localPosition, widget.viewMatrix, widget.screenCenter, widget.zoom, _grabPlaneZ);
    _grabOffset = m.survivorPos - world;
    m.beginGrab();
    final inv = widget.inventoryState;
    if (inv != null) SoundService().triggerVibration(inv, type: HapticFeedbackType.selection);
    setState(() {});
  }

  void _onGrabUpdate(DragUpdateDetails d) {
    final m = _merge;
    if (m == null || !m.isGrabbing || _grabOffset == null) return;
    final world = Projection3D.unprojectToPlane(d.localPosition, widget.viewMatrix, widget.screenCenter, widget.zoom, _grabPlaneZ) + _grabOffset!;
    final slot = _slotUnder(d.localPosition);
    var pos = world;
    if (slot != null) {
      // Magnet: lean toward the slot's mooring point.
      final moor = mooringFor(MergeSession.slotCenter(slot.$1, slot.$2), m.toteSize);
      pos = world + (moor - world) * 0.35;
      if (slot != m.hoverSlot) {
        final inv = widget.inventoryState;
        if (inv != null) SoundService().triggerVibration(inv, type: HapticFeedbackType.selection);
      }
    }
    m.dragTo(pos, slot);
  }

  void _onGrabEnd(DragEndDetails d) {
    final m = _merge;
    if (m == null || !m.isGrabbing) return;
    m.endGrab(_vfxNow);
    _grabOffset = null;
    setState(() {});
  }

  void _onBackdropTapUp(TapUpDetails d) {
    final m = _merge;
    if (m == null || !m.isHovering) return;
    final rec = m.recommended;
    final ghost = _projectedBox(MergeSession.slotCenter(rec.$1, rec.$2), v.Quaternion.identity(), m.toteSize).inflate(16);
    if (ghost.contains(d.localPosition)) setState(() => m.letAiPlace(_vfxNow));
  }

  String _statusText() {
    final m = _merge;
    final l = context.l10n;
    if (m != null) {
      if (m.isGrabbing) return m.hoverSlot != null ? l.organizerReleaseDock : l.organizerDragAnySlot;
      if (m.isHovering) return l.organizerGrabOrAi(m.countdownRemaining.ceil());
      if (m.isFlying || m.isDocked) return l.organizerDocking;
      return l.organizerMerging;
    }
    return _execController.isExecuting ? l.organizerExecuting : l.organizerPreviewMode;
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = _execController.currentStep;
    final size = MediaQuery.of(context).size;
    
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Semi-transparent backdrop - light enough to see rack through.
          // Absorbs taps; while a merged tote hovers it handles grab/drag/dock.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _onBackdropTapUp,
            onPanStart: _onGrabStart,
            onPanUpdate: _onGrabUpdate,
            onPanEnd: _onGrabEnd,
            child: Container(
              color: Colors.black.withOpacity(0.45),
            ),
          ),

          // 3D VFX: merge vortex / collapse / hover / dock, swap & move flights
          if (_merge != null || _exchange != null)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _pathController,
                builder: (context, _) => CustomPaint(
                  painter: OrganizerVfxPainter(
                    scene: _merge != null ? _merge!.buildScene(accent: widget.accentColor) : _exchangeScene(_exchange!),
                    viewMatrix: widget.viewMatrix,
                    zoom: widget.zoom,
                    screenCenter: widget.screenCenter,
                    accent: widget.accentColor,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
          
          // Saturn ring path visualization (preview of the planned move)
          if (currentStep != null && !_showingTopple && _merge == null && _exchange == null)
            AnimatedBuilder(
              animation: _pathController,
              builder: (context, _) => CustomPaint(
                painter: OrganizationPathPainter(
                  step: currentStep,
                  progress: _execController.isExecuting ? _swapProgress : _pathController.value,
                  accentColor: widget.accentColor,
                  viewMatrix: widget.viewMatrix,
                  zoom: widget.zoom,
                  screenCenter: widget.screenCenter,
                  trailHistory: _boxTrailHistory,
                ),
                size: Size.infinite,
              ),
            ),
          
          // Topple animation
          if (_showingTopple && _toppleController.boxState != null)
            CustomPaint(
              painter: TopplePainter(
                boxState: _toppleController.boxState!,
                lidState: _toppleController.lidState,
                phase: _toppleController.progress,
                accentColor: widget.accentColor,
                viewMatrix: widget.viewMatrix,
                zoom: widget.zoom,
                screenCenter: widget.screenCenter,
                boxTrailHistory: _boxTrailHistory,
                lidTrailHistory: _lidTrailHistory,
              ),
              size: Size.infinite,
            ),
          
          // Header with close button
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            child: KeyedSubtree(key: _headerKey, child: _buildHeader()),
          ),
          
          // ROLLING LOG: Instruction list at bottom
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 100,
            left: 16,
            right: 16,
            child: KeyedSubtree(key: _logKey, child: _buildRollingLog()),
          ),
          
          // Merge: the destroyed tote dissolves into a confetti burst where
          // its debris came to rest.
          if (_mergeConfettiAt != null)
            Positioned(
              left: _mergeConfettiAt!.dx,
              top: _mergeConfettiAt!.dy,
              child: ConfettiWidget(
                confettiController: _mergeConfetti,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 36,
                maxBlastForce: 32,
                minBlastForce: 12,
                gravity: 0.3,
                emissionFrequency: 0.0,
                colors: _mergeConfettiColors,
              ),
            ),

          // Reward confetti (centered, bursts on step complete)
          Align(
            alignment: Alignment.center,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 12,
              colors: [
                widget.accentColor,
                widget.accentColor.withOpacity(0.8),
                Colors.amber,
                Colors.orange,
              ],
            ),
          ),
          // Bottom controls: Undo, Apply, Skip/Next
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 20,
            left: 16,
            right: 16,
            child: _buildBottomControls(),
          ),
          
          // Completion overlay
          if (_allComplete)
            _buildCompletionOverlay(),
        ],
      ),
    );
  }
  
  Widget _buildHeader() {
    return Row(
      children: [
        // Close button
        GestureDetector(
          onTap: widget.onCancel,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.close, color: Colors.white70, size: 24),
          ),
        ),
        const SizedBox(width: 16),
        
        // Title
        Expanded(
          child: Row(
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (_, __) => Icon(
                  Icons.auto_awesome,
                  color: widget.accentColor.withOpacity(0.7 + _pulseController.value * 0.3),
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.organizerTitle,
                    style: TextStyle(
                      color: widget.accentColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  Text(
                    _statusText(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 11,
                    ),
                  ),
                ],
                ),
              ),
            ],
          ),
        ),
        
        // Step counter
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: widget.accentColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: widget.accentColor.withOpacity(0.3)),
          ),
          child: Text(
            '${_execController.currentIndex + 1} / ${widget.steps.length}',
            style: TextStyle(
              color: widget.accentColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
  
  /// ROLLING LOG: Shows current step prominent, previous faded above
  Widget _buildRollingLog() {
    return AnimatedBuilder(
      animation: _logSlideController,
      builder: (context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Previous step (faded, smaller)
            if (_execController.currentIndex > 0)
              _buildLogItem(
                stepIndex: _execController.currentIndex - 1,
                step: widget.steps[_execController.currentIndex - 1],
                result: _execController.results[_execController.currentIndex - 1],
                isPrevious: true,
                slideProgress: _logSlideController.value,
              ),
            
            // Current step (full size, full opacity)
            if (_execController.currentStep != null)
              _buildLogItem(
                stepIndex: _execController.currentIndex,
                step: _execController.currentStep!,
                result: _execController.currentResult,
                isPrevious: false,
                slideProgress: _logSlideController.value,
              ),
          ],
        );
      },
    );
  }
  
  Widget _buildLogItem({
    required int stepIndex,
    required InstructionStep step,
    ExecutionResult? result,
    required bool isPrevious,
    required double slideProgress,
  }) {
    // Step change: the old card shrinks/fades into "previous" while the new
    // card rises in, both driven by _logSlideController (no lag/overlap).
    final e = Curves.easeOutCubic.transform(slideProgress);
    final opacity = isPrevious ? 1.0 - 0.6 * e : e;
    final scale = isPrevious ? 1.0 - 0.15 * e : 1.0;
    final rise = isPrevious ? 0.0 : (1.0 - e) * 16.0;
    
    // Status indicator: completed=check, skipped=skip icon, pending=radio or checkmark (toggle)
    final isPending = result?.status == ExecutionStatus.pending;
    final isChecked = _checkedIndices.contains(stepIndex);
    
    final statusColor = result?.status == ExecutionStatus.completed
        ? widget.accentColor
        : result?.status == ExecutionStatus.skipped
            ? Colors.orange
            : isChecked
                ? widget.accentColor.withOpacity(0.9)
                : Colors.white.withOpacity(0.5);
    
    final statusIcon = result?.status == ExecutionStatus.completed
        ? Icons.check_circle
        : result?.status == ExecutionStatus.skipped
            ? Icons.skip_next
            : isChecked
                ? Icons.check_circle_outline
                : Icons.radio_button_unchecked;
    
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, rise),
        child: Transform.scale(
        scale: scale,
        alignment: Alignment.bottomCenter,
        child: Container(
          margin: EdgeInsets.only(bottom: isPrevious ? 8 : 0),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isPrevious 
                  ? statusColor.withOpacity(0.3)
                  : widget.accentColor.withOpacity(0.5),
              width: isPrevious ? 1 : 2,
            ),
          ),
          child: Row(
            children: [
              // Status icon: tap to toggle checkbox when pending (radio ↔ checkmark)
              GestureDetector(
                onTap: () {
                  if (widget.inventoryState != null) {
                    SoundService().playImpact(widget.inventoryState!);
                    SoundService().triggerVibration(widget.inventoryState!, type: HapticFeedbackType.selection);
                  }
                  if (!isPrevious && isPending) {
                    setState(() {
                      if (_checkedIndices.contains(stepIndex)) {
                        _checkedIndices.remove(stepIndex);
                      } else {
                        _checkedIndices.add(stepIndex);
                      }
                    });
                  }
                },
                child: Icon(statusIcon, color: statusColor, size: isPrevious ? 20 : 24),
              ),
              const SizedBox(width: 12),
              
              // Step info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // From → To
                    Row(
                      children: [
                        _buildSlotChip(step.sourceLabel, isSource: true, small: isPrevious),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(
                            step.actionType == ActionType.remove
                                ? Icons.delete_outline
                                : step.actionType == ActionType.merge
                                    ? Icons.call_merge
                                    : Icons.arrow_forward,
                            color: widget.accentColor.withOpacity(opacity),
                            size: isPrevious ? 16 : 20,
                          ),
                        ),
                        if (step.actionType != ActionType.remove)
                          _buildSlotChip(step.targetLabel, isSource: false, small: isPrevious),
                        if (step.actionType == ActionType.remove)
                          Text(
                            context.l10n.organizerRemove,
                            style: TextStyle(
                              color: Colors.red.withOpacity(opacity),
                              fontWeight: FontWeight.bold,
                              fontSize: isPrevious ? 12 : 14,
                            ),
                          ),
                      ],
                    ),
                    
                    if (!isPrevious && step.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        step.description,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              
              // Action type badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getActionColor(step.actionType).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _actionLabel(step.actionType),
                  style: TextStyle(
                    color: _getActionColor(step.actionType),
                    fontSize: isPrevious ? 9 : 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
  
  Widget _buildSlotChip(String label, {required bool isSource, bool small = false}) {
    final color = isSource ? Colors.orange : widget.accentColor;
    
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: small ? 14 : 18,
        ),
      ),
    );
  }
  
  String _actionLabel(ActionType type) {
    final l = context.l10n;
    switch (type) {
      case ActionType.swap:
        return l.organizerActionSwap;
      case ActionType.remove:
        return l.organizerActionRemove;
      case ActionType.move:
        return l.organizerActionMove;
      case ActionType.merge:
        return l.organizerActionMerge;
    }
  }

  Color _getActionColor(ActionType type) {
    switch (type) {
      case ActionType.swap:
        return Colors.blue;
      case ActionType.remove:
        return Colors.red;
      case ActionType.move:
        return widget.accentColor;
      case ActionType.merge:
        return Colors.purpleAccent;
    }
  }
  
  Widget _buildBottomControls() {
    final hasMore = _execController.hasMoreSteps;
    final canUndo = _execController.canUndo;
    final currentChecked = _execController.currentStep != null &&
        _checkedIndices.contains(_execController.currentIndex);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: widget.accentColor.withOpacity(0.3)),
      ),
      // Wrap behaves like a spaceEvenly Row while the buttons fit, and drops
      // to a second line instead of overflowing (long Spanish labels).
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          // UNDO
          _buildControlButton(
            icon: Icons.undo,
            label: context.l10n.organizerUndo,
            onPressed: canUndo ? _handleUndo : null,
            color: Colors.orange,
          ),
          
          // APPLY (Primary) - only way to really apply.
          // During a merge: PLACE NOW (snap) -> LET AI PLACE (countdown) -> DOCKING.
          if (_merge != null)
            _buildControlButton(
              icon: _merge!.isHovering ? Icons.auto_fix_high : (_merge!.isFlying || _merge!.isDocked ? Icons.downloading : Icons.fast_forward),
              label: _merge!.isHovering ? context.l10n.organizerLetAiPlace : (_merge!.isFlying || _merge!.isDocked ? context.l10n.organizerDockingBtn : context.l10n.organizerPlaceNow),
              onPressed: _merge!.isHovering
                  ? () => setState(() => _merge!.letAiPlace(_vfxNow))
                  : (_merge!.isFlying || _merge!.isDocked ? null : () => _execController.cancelAndSnap()),
              color: widget.accentColor,
              isPrimary: true,
              ringProgress: _merge!.isHovering && !_merge!.isGrabbing ? _merge!.countdownFraction : null,
            )
          else
          _buildControlButton(
            icon: Icons.play_arrow,
            label: hasMore ? context.l10n.organizerApply : context.l10n.organizerDone,
            onPressed: hasMore ? _handleApply : () => widget.onComplete(_getAppliedSteps()),
            color: widget.accentColor,
            isPrimary: true,
          ),
          
          // SKIP (unchecked) or NEXT (checked) / EXIT
          _buildControlButton(
            icon: hasMore ? (currentChecked ? Icons.arrow_forward : Icons.skip_next) : Icons.check,
            label: hasMore ? (currentChecked ? context.l10n.organizerNext : context.l10n.organizerSkip) : context.l10n.organizerExit,
            onPressed: hasMore
                ? (currentChecked ? _handleNextChecked : _handleSkip)
                : widget.onCancel,
            color: Colors.blue,
          ),
        ],
      ),
    );
  }
  
  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required Color color,
    bool isPrimary = false,
    double? ringProgress, // countdown ring around the button (1 -> 0)
  }) {
    final enabled = onPressed != null;
    
    return GestureDetector(
      onTap: onPressed,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1.0 : 0.35,
        child: CustomPaint(
          foregroundPainter: ringProgress == null
              ? null
              : _CountdownRingPainter(progress: ringProgress, color: Colors.white, radius: isPrimary ? 20 : 12),
          child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isPrimary ? 24 : 16,
            vertical: isPrimary ? 12 : 8,
          ),
          decoration: BoxDecoration(
            color: isPrimary ? color : color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(isPrimary ? 20 : 12),
            border: isPrimary ? null : Border.all(color: color.withOpacity(0.5)),
            boxShadow: isPrimary ? [
              BoxShadow(
                color: color.withOpacity(0.4),
                blurRadius: 15,
                spreadRadius: 1,
              ),
            ] : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isPrimary ? Colors.black : color,
                size: isPrimary ? 24 : 18,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isPrimary ? Colors.black : color,
                    fontWeight: FontWeight.bold,
                    fontSize: isPrimary ? 14 : 11,
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
  
  List<InstructionStep> _getAppliedSteps() {
    return _execController.results
        .where((r) => r.status == ExecutionStatus.completed)
        .map((r) => r.step)
        .toList();
  }
  
  Widget _buildCompletionOverlay() {
    final completedCount = _execController.results
        .where((r) => r.status == ExecutionStatus.completed)
        .length;
    final skippedCount = _execController.results
        .where((r) => r.status == ExecutionStatus.skipped)
        .length;
    
    final allApplied = completedCount == widget.steps.length;
    
    return Container(
      color: Colors.black.withOpacity(0.9),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(32),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: allApplied ? widget.accentColor : Colors.orange,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: (allApplied ? widget.accentColor : Colors.orange).withOpacity(0.3),
                blurRadius: 30,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                allApplied ? Icons.check_circle : Icons.info_outline,
                color: allApplied ? widget.accentColor : Colors.orange,
                size: 64,
              ),
              const SizedBox(height: 20),
              Text(
                allApplied
                    ? context.l10n.organizerAllApplied
                    : context.l10n.organizerComplete,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: allApplied ? widget.accentColor : Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.organizerCounts(completedCount, skippedCount),
                style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Undo the last applied step (merges destroy a tote, so
                  // this must stay reachable after the final step).
                  if (_execController.canUndo) ...[
                    GestureDetector(
                      onTap: () {
                        setState(() => _allComplete = false);
                        _handleUndo();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.orange),
                        ),
                        child: Text(
                          context.l10n.organizerUndo,
                          style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  GestureDetector(
                    onTap: () => widget.onComplete(_getAppliedSteps()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                      decoration: BoxDecoration(
                        color: widget.accentColor,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        context.l10n.organizerClose,
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ORGANIZATION PATH PAINTER
/// 
/// Draws FIGURE-8 ORBITAL comet trails for swap/move animations
/// - Two boxes orbit simultaneously in opposite directions
/// - Heavier items swirl lower, lighter items higher
/// - Paths are randomized but predictable (seeded by step)
class OrganizationPathPainter extends CustomPainter {
  final InstructionStep step;
  final double progress;
  final Color accentColor;
  final Matrix4 viewMatrix;
  final double zoom;
  final Offset screenCenter;
  final List<v.Vector3> trailHistory;
  
  // Random seed for consistent but varied paths
  late final Random _rng;
  
  OrganizationPathPainter({
    required this.step,
    required this.progress,
    required this.accentColor,
    required this.viewMatrix,
    required this.zoom,
    required this.screenCenter,
    this.trailHistory = const [],
  }) {
    // Seed random with step ID for consistent animation per step
    _rng = Random(step.sourceId.hashCode ^ step.targetId.hashCode);
  }
  
  @override
  void paint(Canvas canvas, Size size) {
    if (step.visualMetadata == null) return;
    
    // ============================================================
    // FIGURE-8 ORBITAL ANIMATION
    // Two boxes dragged by invisible force, swirling in opposite orbits
    // ============================================================
    
    final meta = step.visualMetadata!;
    const inch = 25.4;
    const toteWidth = 20 * inch;
    const toteHeight = 15 * inch;
    
    // Front face centers
    final fromFrontCenter = meta.launchPoint + v.Vector3(toteWidth / 2, toteHeight / 2, 0);
    final toFrontCenter = meta.landingPoint + v.Vector3(toteWidth / 2, toteHeight / 2, 0);
    
    final fromScreen = _projectToScreen(fromFrontCenter);
    final toScreen = _projectToScreen(toFrontCenter);
    
    // Calculate world midpoint and distance
    final distance = (fromFrontCenter - toFrontCenter).length;
    final worldMid = (fromFrontCenter + toFrontCenter) * 0.5;
    
    // FIGURE-8 PARAMETERS with randomized deviation
    final tangentDeviation = 0.1 + _rng.nextDouble() * 0.15; // 10-25% deviation
    final heightVariance = 0.8 + _rng.nextDouble() * 0.4; // 80-120% height
    
    // Weight consideration: sourceWeight vs targetWeight affects arc heights
    // Heavier objects get lower arcs (closer to ground)
    // For now, use step index as proxy for weight (can be enhanced with real data)
    final sourceWeight = (step.sourceId.hashCode % 10) / 10.0; // 0.0-1.0
    final targetWeight = (step.targetId.hashCode % 10) / 10.0;
    
    // Arc heights - heavier = lower arc (but still above heaviest baseline)
    double baseArcHeight = 300.0 + (distance * 0.12);
    baseArcHeight = baseArcHeight.clamp(300.0, 600.0);
    
    final sourceArcHeight = baseArcHeight * (1.2 - sourceWeight * 0.4) * heightVariance;
    final targetArcHeight = baseArcHeight * (1.2 - targetWeight * 0.4) * heightVariance;
    
    // Draw the dual orbital paths and moving objects
    _drawFigure8Paths(canvas, fromScreen, toScreen, sourceArcHeight, targetArcHeight, tangentDeviation);
    _drawDualMovingObjects(canvas, fromScreen, toScreen, sourceArcHeight, targetArcHeight, tangentDeviation);
    _drawEndpoints(canvas, fromScreen, toScreen);
  }
  
  /// Draw FIGURE-8 orbital paths for both objects
  void _drawFigure8Paths(Canvas canvas, Offset from, Offset to, 
      double sourceArc, double targetArc, double deviation) {
    
    final midX = (from.dx + to.dx) / 2;
    final midY = (from.dy + to.dy) / 2;
    
    // Calculate perpendicular offset for figure-8 crossing
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    final len = sqrt(dx * dx + dy * dy);
    final perpX = -dy / len * deviation * len;
    final perpY = dx / len * deviation * len;
    
    // PATH A: From → To (upper arc, slight left deviation)
    final ctrlA1 = Offset(
      from.dx + dx * 0.25 + perpX,
      from.dy + dy * 0.25 - sourceArc * zoom,
    );
    final ctrlA2 = Offset(
      from.dx + dx * 0.75 - perpX * 0.5,
      from.dy + dy * 0.75 - sourceArc * zoom * 0.7,
    );
    
    // PATH B: To → From (lower arc, slight right deviation)
    final ctrlB1 = Offset(
      to.dx - dx * 0.25 - perpX,
      to.dy - dy * 0.25 - targetArc * zoom * 0.6,
    );
    final ctrlB2 = Offset(
      to.dx - dx * 0.75 + perpX * 0.5,
      to.dy - dy * 0.75 - targetArc * zoom * 0.4,
    );
    
    // Draw path A glow (source → target)
    _drawSinglePathGlow(canvas, from, to, ctrlA1, ctrlA2, Colors.orange);
    _drawSinglePathGlow(canvas, to, from, ctrlB1, ctrlB2, accentColor);
    
    // Draw animated dashes on both paths
    _drawAnimatedDashes(canvas, from, to, ctrlA1, ctrlA2, Colors.orange.withOpacity(0.6));
    _drawAnimatedDashes(canvas, to, from, ctrlB1, ctrlB2, accentColor.withOpacity(0.6));
  }
  
  void _drawSinglePathGlow(Canvas canvas, Offset from, Offset to, 
      Offset c1, Offset c2, Color color) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    
    final glowPaint = Paint()
      ..shader = ui.Gradient.linear(
        from, to,
        [color.withOpacity(0.0), color.withOpacity(0.25), 
         color.withOpacity(0.25), color.withOpacity(0.0)],
        [0.0, 0.2, 0.8, 1.0],
      )
      ..strokeWidth = 30
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    
    canvas.drawPath(path, glowPaint);
  }
  
  void _drawAnimatedDashes(Canvas canvas, Offset from, Offset to, 
      Offset c1, Offset c2, Color color) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    
    final metrics = path.computeMetrics().first;
    final totalLength = metrics.length;
    
    const dashLen = 25.0;
    const gapLen = 18.0;
    final offset = progress * (dashLen + gapLen);
    
    final dashPaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    
    double dist = offset % (dashLen + gapLen);
    while (dist < totalLength) {
      final start = dist;
      final end = (dist + dashLen).clamp(0.0, totalLength);
      canvas.drawPath(metrics.extractPath(start, end), dashPaint);
      dist += dashLen + gapLen;
    }
  }
  
  /// Draw TWO moving objects simultaneously in figure-8 orbit
  void _drawDualMovingObjects(Canvas canvas, Offset from, Offset to,
      double sourceArc, double targetArc, double deviation) {
    
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    final len = sqrt(dx * dx + dy * dy);
    final perpX = -dy / len * deviation * len;
    final perpY = dx / len * deviation * len;
    
    // Control points for path A (source box)
    final ctrlA1 = Offset(from.dx + dx * 0.25 + perpX, from.dy + dy * 0.25 - sourceArc * zoom);
    final ctrlA2 = Offset(from.dx + dx * 0.75 - perpX * 0.5, from.dy + dy * 0.75 - sourceArc * zoom * 0.7);
    
    // Control points for path B (target box - moving in reverse)
    final ctrlB1 = Offset(to.dx - dx * 0.25 - perpX, to.dy - dy * 0.25 - targetArc * zoom * 0.6);
    final ctrlB2 = Offset(to.dx - dx * 0.75 + perpX * 0.5, to.dy - dy * 0.75 - targetArc * zoom * 0.4);
    
    // Eased progress for smooth animation
    final easedProgress = Curves.easeInOutCubic.transform(progress);
    
    // Object A: Source box moving FROM → TO
    final posA = _cubicBezier(from, ctrlA1, ctrlA2, to, easedProgress);
    _drawBoxWithTrail(canvas, posA, Colors.orange, easedProgress, from, ctrlA1, ctrlA2, to);
    
    // Object B: Target box moving TO → FROM (same progress, opposite direction)
    final posB = _cubicBezier(to, ctrlB1, ctrlB2, from, easedProgress);
    _drawBoxWithTrail(canvas, posB, accentColor, easedProgress, to, ctrlB1, ctrlB2, from);
  }
  
  void _drawBoxWithTrail(Canvas canvas, Offset pos, Color color, double easedProgress,
      Offset p0, Offset p1, Offset p2, Offset p3) {
    
    // Generate comet trail
    final trail = <Offset>[];
    for (int i = 0; i < 12; i++) {
      final trailT = (easedProgress - i * 0.04).clamp(0.0, 1.0);
      trail.add(_cubicBezier(p0, p1, p2, p3, trailT));
    }
    
    // Draw trail segments
    for (int i = 0; i < trail.length - 1; i++) {
      final t = i / (trail.length - 1);
      final taper = 1.0 - t * 0.85;
      final opacity = (1.0 - t).clamp(0.0, 1.0);
      
      canvas.drawLine(trail[i], trail[i + 1], Paint()
        ..color = color.withOpacity(opacity * 0.7)
        ..strokeWidth = 10 * taper
        ..strokeCap = StrokeCap.round);
    }
    
    // Draw glow
    canvas.drawCircle(pos, 24, Paint()
      ..color = color.withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    
    // Draw core
    canvas.drawCircle(pos, 12, Paint()..color = Colors.white);
    
    // Draw box icon
    final boxRect = Rect.fromCenter(center: pos, width: 18, height: 16);
    canvas.drawRect(boxRect, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2);
  }
  
  Offset _cubicBezier(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final mt = 1.0 - t;
    return Offset(
      mt * mt * mt * p0.dx + 3 * mt * mt * t * p1.dx + 3 * mt * t * t * p2.dx + t * t * t * p3.dx,
      mt * mt * mt * p0.dy + 3 * mt * mt * t * p1.dy + 3 * mt * t * t * p2.dy + t * t * t * p3.dy,
    );
  }
  
  void _drawEndpoints(Canvas canvas, Offset from, Offset to) {
    // Source (orange)
    canvas.drawCircle(from, 22, Paint()
      ..color = Colors.orange.withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15));
    canvas.drawCircle(from, 15, Paint()
      ..color = Colors.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    
    // Target (accent)
    canvas.drawCircle(to, 22, Paint()
      ..color = accentColor.withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15));
    canvas.drawCircle(to, 15, Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
  }
  
  Offset _projectToScreen(v.Vector3 worldPos) {
    final transformed = viewMatrix.transformed3(worldPos);
    return Offset(
      screenCenter.dx + transformed.x * zoom,
      screenCenter.dy + transformed.y * zoom,
    );
  }
  
  @override
  bool shouldRepaint(OrganizationPathPainter old) => true;
}


/// Swap/move flight of one or two totes as 3D proxies.
class _Exchange {
  final String stepId;
  final String aId;
  final String? bId;
  final v.Vector3 aFrom, aTo;
  final Color aBody, aLid;
  final Color? bBody, bLid;
  final List<v.Vector3> trailA = [], trailB = [];

  _Exchange({
    required this.stepId,
    required this.aId,
    required this.bId,
    required this.aFrom,
    required this.aTo,
    required this.aBody,
    required this.aLid,
    required this.bBody,
    required this.bLid,
  });
}

/// Countdown ring traced around a pill-shaped button (1 = full, 0 = empty).
class _CountdownRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double radius;
  _CountdownRingPainter({required this.progress, required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(3);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius + 3)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color.withOpacity(0.9);
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * progress.clamp(0.0, 1.0)), paint);
    }
  }

  @override
  bool shouldRepaint(_CountdownRingPainter old) => old.progress != progress;
}
