import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:free_inventory_management_system/compat/io.dart';
import 'package:path/path.dart' as p;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:free_inventory_management_system/compat/local_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import 'package:vector_math/vector_math_64.dart' hide Colors;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../engine/projection_3d.dart';
import '../engine/scene_renderer.dart';
import '../engine/scene_builder.dart'; // Pure Dart scene building (C++ port seam)
import '../engine/labels_overlay_painter.dart';
import '../engine/photon_particle_controller.dart'; // MACROMEDIA FLASH VFX
import '../engine/comet_trail_painter.dart'; // SATURN RINGS TRAIL
import '../models/inventory_state.dart';
import '../models/instruction_step.dart'; // AI ORGANIZER DATA MODEL
import 'ai_organizer_overlay.dart'; // AI ORGANIZER PREVIEW
import '../models/emoji_particle.dart'; // BETA LAUNCH: Persistent emoji physics
import '../services/gemini_service.dart';
import '../services/sorting/sort_service.dart';
import '../screens/settings_screen.dart';
import '../services/sound_service.dart';
import '../services/debug_logger.dart';
import '../services/ad_service.dart'; // ADMOB RESTORE
import '../services/auth_service.dart';
import '../services/project_manager.dart';
import '../config/guest_demo.dart';
import '../config/build_flags.dart';
import '../services/test_rack.dart';
import '../engine/organizer_vfx/step_camera.dart';
import '../services/ai/ai_service.dart';
import '../services/ai/bin_analysis.dart';
import '../services/ai/claude_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tote.dart';
import 'inventory_sheet.dart';
import 'tote_color_flyout.dart';
import 'floating_input_widget.dart'; // FLOATING INPUT & SCROLL PREVIEW
import 'cylindrical_album_wheel.dart'; // CYLINDRICAL PHOTO WHEEL
import 'first_run_tutorial_overlay.dart';
import 'guest_mode_tip.dart';
import 'move_history_dialog.dart';
import 'qr_generator_widget.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../l10n/l10n.dart';

class DigitalTwinCanvas extends StatefulWidget {
  const DigitalTwinCanvas({super.key});

  @override
  State<DigitalTwinCanvas> createState() => _DigitalTwinCanvasState();
}

class _DigitalTwinCanvasState extends State<DigitalTwinCanvas> with TickerProviderStateMixin {
  bool isIso = true;
  double zoom = 0.45; // ORGANIC VIEWPORT: Even more zoomed out for "Nats Behind" fix
  Offset pan = Offset.zero;
  double _baseZoom = 0.45; // For pinch gesture dampening

  List<Box3D> lumber = [];
  List<Box3D> totes = [];

  // AI ORGANIZER: totes the overlay is animating as 3D proxies (hidden from
  // SceneRenderer/labels so they never double-draw), and per-step undo
  // snapshots (tote data + slot identity) taken right before each apply.
  Set<String> _organizerHiddenIds = {};
  final Map<String, List<Tote>> _organizerUndo = {};
  final Map<String, Map<String, SlotState?>> _organizerSlotUndo = {};
  List<Box3D> get _visibleTotes => _organizerHiddenIds.isEmpty
      ? totes
      : totes.where((b) => !_organizerHiddenIds.contains(b.id)).toList();
  
  Box3D? activeTote;
  Box3D? ghostBox;
  v.Vector3? activeToteOrigin; 
  Offset dragStartScreen = Offset.zero;
  v.Vector3 dragStartWorld = v.Vector3.zero();
  
  // FLOOR ORPHAN FIX: Track original row/col at drag start
  int _dragOriginalRow = -1;
  int _dragOriginalCol = -1;
  
  int dragStage = 0; 
  static const double undockZThreshold = 32 * 25.4;
  static const double liftHeight = 1.5 * 25.4;
  
  double swingX = 0.0;
  double swingY = 0.0; 
  Offset lastFocalPoint = Offset.zero;

  bool isLockedToRail = true;
  late Ticker _ticker;
  
  bool _isDragging = false;
  
  // Grid change detection
  int _lastRows = 5;
  int _lastCols = 5;

  // NEW: Camera Animation Controllers
  late AnimationController _cameraController;
  Animation<double>? _zoomAnim;
  Animation<Offset>? _panAnim;
  
  // NEW: Comet Effect Controllers
  late AnimationController _cometController;
  String? _cometLetter;
  Color? _cometContrastColor;
  
  // NEW: Swap Feedback Toast
  late AnimationController _swapController;
  String? _swapMessage;
  bool _swapIsSwap = false; // True if this was a swap (not just dock)
  bool _isDbOpen = false; // Track if DB sheet is open for smart panning
  bool _dbPersistent = false; // DATABASE STABILITY: Lock DB open during camera moves
  
  // CONTEXTUAL WANDER: Offset shift for world space visibility on right side
  static const double wanderOffsetX = -3.0 * 25.4; // 3" left shift for better context
  
  // EVOLVING SLOT-IDENTITY: Full slot state tracking for Composite ID system
  Map<String, SlotState> _slotStates = {};
  Map<String, int> _slotHistory = {}; // Legacy compatibility
  
  // Track box movement history for evolved tags
  Map<String, List<int>> _boxMovementHistory = {};
  
  // COMBINE: Merge flow state. 0=off, 1=first tote parked (waiting for second)
  int _mergeMode = 0;
  String? _mergeToteId; // ID of first tote parked for merge
  
  // FOCAL PINCH ZOOM: Store pinch origin point
  Offset _pinchFocalPoint = Offset.zero;
  
  // PHOTON VFX: Spark particle controller
  late PhotonParticleController _photonController;
  
  // SWAP VISUALIZATION: Animation for tote swap
  late AnimationController _swapAnimController;
  late AnimationController _textScrollController; // Scrolling text on tote faces (TEXT/TOTE modes)
  Box3D? _swapToteA; // First tote being swapped (the one being dragged)
  Box3D? _swapToteB; // Second tote being swapped (the one at target slot)
  v.Vector3? _swapStartA; // START position for A (where dragged tote was)
  v.Vector3? _swapStartB; // START position for B (where target tote was)
  v.Vector3? _swapTargetA; // TARGET position for A (where dragged tote goes = target slot)
  v.Vector3? _swapTargetB; // TARGET position for B (where target tote goes = original slot)
  bool _isSwapAnimating = false;
  bool _lastSelectToteMode = false;
  
  // COMET TRAILS: Position history for moving totes
  Map<String, List<Offset>> _toteTrailHistory = {};
  
  // AI ORGANIZER: Preview overlay state
  bool _showAiOrganizer = false;

  // PER-TOTE COLOR FLYOUT: When tote selected on canvas, color icon opens flyout
  Tote? _canvasColorFlyoutTote;

  // VOICE INPUT: For Edit Tote add-item and description
  final stt.SpeechToText _editSpeech = stt.SpeechToText();

  // FIRST-RUN TUTORIAL
  bool _showFirstRunTutorial = false;
  OverlayEntry? _tutorialOverlay;

  static const _kGuestTipDismissed = 'guest_mode_tip_dismissed';
  int _guestTipClicks = 0;
  bool _showGuestTipBulb = false;
  bool _guestTipExpanded = false;
  bool _guestTipMore = false;
  bool _guestTipDismissed = false;

  // QR MULTI-SELECT: Placed rack totes (distinct from empty-slot selection)
  Set<String> _selectedRackToteIds = {};
  // Debounce: avoid repetitive "X totes selected" / "Selection cleared" until current snackbar dismisses
  bool _selectionSnackbarActive = false;

  @override
  void initState() {
    super.initState();
    
    // ADMOB RESTORE: Initialize AdService early
    try {
      if (!kHomeBuild) AdService.instance.initialize();
    } catch (e) {
      DebugLogger().log("AdMob Init Error: $e");
    }

    // FIRST-RUN TUTORIAL: Check if we should show onboarding
    FirstRunTutorialOverlay.isFirstRun().then((v) {
      if (mounted) setState(() => _showFirstRunTutorial = v);
    });
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      _guestTipDismissed = prefs.getBool(_kGuestTipDismissed) ?? false;
    });

    // Initialize animation controllers
    _cameraController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _cometController = AnimationController(vsync: this, duration: const Duration(milliseconds: 3700));
    _swapController = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
    _swapAnimController = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _textScrollController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _textScrollController.addListener(() {
      if (!mounted) return;
      final inv = Provider.of<InventoryState>(context, listen: false);
      final mode = isIso ? inv.faceDisplayModeIso : inv.faceDisplayModeFront;
      if (mode == 'text' || mode == 'tote') setState(() {});
    });
    
    // SWAP ANIMATION: Animate tote positions during swap
    _swapAnimController.addListener(_updateSwapAnimation);
    
    // PHOTON VFX: Initialize spark controller
    _photonController = PhotonParticleController();
    
    _cameraController.addListener(() {
      if (_panAnim != null && _zoomAnim != null) {
        setState(() {
          pan = _panAnim!.value;
          zoom = _zoomAnim!.value;
        });
      }
    });
    
    _buildRackGeometry();
    _ticker = createTicker(_gameLoop)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = Provider.of<InventoryState>(context, listen: false);
      state.addListener(_onStateChanged);
      _listenedState = state;
      
      // STARTUP: Fill all empty slots (skip on first run so tutorial demo can add at A1)
      final isFirstRun = await FirstRunTutorialOverlay.isFirstRun();
      if (!isFirstRun) {
        await state.fillAllEmptySlots();
      }
      if (mounted) {
        _buildRackGeometry();
        
        // Auto-select first tote on startup
        if (totes.isNotEmpty && activeTote == null) {
          final firstTote = totes.first;
          firstTote.isSelected = true;
          activeTote = firstTote;
          
          // Turn on labels by default
          if (!state.showLabels) state.toggleLabels();
          
          // Setup comet letter
          final toteData = state.allTotes.firstWhere(
            (t) => t.id == firstTote.id, 
            orElse: () => state.allTotes.first
          );
          _cometLetter = state.getDisplayName(toteData);
          
          setState(() {});
        }
      }
    });
  }

  void _onStateChanged() {
    if (!mounted) return;
    
    final state = Provider.of<InventoryState>(context, listen: false);
    
    // SELECT TOTE MODE: Auto-fit to extents when entering mode
    if (state.isSelectToteMode && !_lastSelectToteMode) {
      _fitToExtents();
    }
    _lastSelectToteMode = state.isSelectToteMode;

    final floorCount = state.allTotes.where((t) => t.row < 0).length;
    final rackCount = state.allTotes.where((t) => t.row >= 0).length;
    DebugLogger().log("STATE_CHANGED: Total=${state.allTotes.length} (Rack=$rackCount, Floor=$floorCount)");
    
    // ATOMIC FIX: Clear visual cache to force full style update
    _imageBuffer.clear(); 
    
    _buildRackGeometry();
    setState(() {}); // Force repaint
  }

  @override
  void didUpdateWidget(DigitalTwinCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    // FIX: Grid Resize - check if settings changed
    final state = Provider.of<InventoryState>(context, listen: false);
    if (state.gridRows != _lastRows || state.gridCols != _lastCols) {
      _buildRackGeometry();
      _fitToExtents();
      setState(() {});
    }
  }

  /// The state [_onStateChanged] listens to, kept for dispose().
  InventoryState? _listenedState;

  @override
  void dispose() {
    _tutorialOverlay?.remove();
    _tutorialOverlay = null;
    // No Provider lookup here: the element is already deactivated, and a
    // throw at this point left every controller below running.
    _listenedState?.removeListener(_onStateChanged);
    _ticker.dispose();
    _cameraController.dispose();
    _cometController.dispose();
    _swapController.dispose();
    _swapAnimController.dispose();
    _textScrollController.dispose();
    _photonController.dispose(); // PHOTON VFX: Cleanup
    super.dispose();
  }

  void _syncTutorialOverlay(InventoryState state) {
    final show = _showFirstRunTutorial || state.showFirstRunTutorialRequested;
    if (!show) {
      _tutorialOverlay?.remove();
      _tutorialOverlay = null;
      return;
    }
    if (_tutorialOverlay != null) {
      _tutorialOverlay!.markNeedsBuild();
      return;
    }
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (overlayState == null) return;
    _tutorialOverlay = OverlayEntry(
      builder: (_) {
        final inv = Provider.of<InventoryState>(context, listen: false);
        return FirstRunTutorialOverlay(
          state: inv,
          hasToteSelected: activeTote != null && activeTote!.isSelected,
          hasAnyTotes: inv.allTotes.isNotEmpty,
          isDbOpen: _isDbOpen,
          onClosed: _endFirstRunTutorial,
          onStep0Demo: () => _runAddInventoryDemo(inv),
          onStepChanged: (step) {
            if (step == 4 && activeTote != null) {
              for (var t in totes) {
                t.isSelected = false;
              }
              activeTote = null;
              if (mounted) setState(() {});
            } else if (step == 3 && !_isDbOpen) {
              _showInventorySheet();
            }
          },
          child: const SizedBox.shrink(),
        );
      },
    );
    overlayState.insert(_tutorialOverlay!);
  }

  void _endFirstRunTutorial() {
    if (_isDbOpen && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    _tutorialOverlay?.remove();
    _tutorialOverlay = null;
    if (!mounted) return;
    Provider.of<InventoryState>(context, listen: false).clearFirstRunTutorialRequested();
    setState(() => _showFirstRunTutorial = false);
  }
  
  /// SWAP ANIMATION: Update tote positions during animated swap
  void _updateSwapAnimation() {
    if (!_isSwapAnimating || _swapToteA == null || _swapToteB == null) return;
    if (_swapStartA == null || _swapStartB == null || _swapTargetA == null || _swapTargetB == null) return;
    
    final t = Curves.easeInOutCubic.transform(_swapAnimController.value);
    
    // Parabolic arc (lift in middle of animation)
    final arcHeight = 40.0 * sin(t * 3.14159);
    
    // PROPER INTERPOLATION: Lerp from start to target based on t
    // A (dragged tote) goes from its start to target (the destination slot)
    _swapToteA!.position = v.Vector3(
      _swapStartA!.x + (_swapTargetA!.x - _swapStartA!.x) * t,
      _swapStartA!.y + (_swapTargetA!.y - _swapStartA!.y) * t,
      arcHeight, // Arc above slots during swap
    );
    
    // B (existing tote) goes from its start to target (the original slot)
    _swapToteB!.position = v.Vector3(
      _swapStartB!.x + (_swapTargetB!.x - _swapStartB!.x) * t,
      _swapStartB!.y + (_swapTargetB!.y - _swapStartB!.y) * t,
      arcHeight, // Arc above slots during swap
    );
    
    // Record trail history for Saturn rings effect
    _recordTrailPosition(_swapToteA!);
    _recordTrailPosition(_swapToteB!);
    
    if (_swapAnimController.value >= 1.0) {
      _isSwapAnimating = false;
      // Snap to EXACT final target positions (Z back to 0)
      _swapToteA!.position = _swapTargetA!.clone();
      _swapToteA!.position.z = 0;
      _swapToteB!.position = _swapTargetB!.clone();
      _swapToteB!.position.z = 0;
      
      // Clear swap state
      _swapToteA = null;
      _swapToteB = null;
      _swapStartA = null;
      _swapStartB = null;
      _swapTargetA = null;
      _swapTargetB = null;
      _toteTrailHistory.clear();
      
      // Rebuild geometry to sync with database
      _buildRackGeometry();
    }
    
    setState(() {});
  }
  
  /// Record position for comet trail
  void _recordTrailPosition(Box3D tote) {
    if (tote.id == null) return;
    
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    Offset screenPos = Projection3D.project(tote.position, viewMat, zoom, center);
    
    _toteTrailHistory.putIfAbsent(tote.id!, () => []);
    _toteTrailHistory[tote.id!]!.insert(0, screenPos);
    if (_toteTrailHistory[tote.id!]!.length > 15) {
      _toteTrailHistory[tote.id!]!.removeLast();
    }
  }
  
  /// Start animated swap between two totes
  /// toteA = the tote being dragged
  /// toteB = the tote already at the target slot
  /// toteA goes TO where toteB was (the target slot)
  /// toteB goes TO where toteA was (the original slot)
  void _animateSwap(Box3D toteA, Box3D toteB, v.Vector3 originalPosA, v.Vector3 originalPosB, v.Vector3 targetSlotPos) {
    _swapToteA = toteA;
    _swapToteB = toteB;
    
    // Store START positions (where each tote ACTUALLY is right now)
    _swapStartA = originalPosA.clone();  // Where dragged tote started (from activeToteOrigin)
    _swapStartB = originalPosB.clone();  // Where existing tote actually is (its current position)
    
    // Store TARGET positions (where each tote ends up after swap)
    _swapTargetA = targetSlotPos.clone(); // Dragged tote goes TO target slot
    _swapTargetB = originalPosA.clone();  // Existing tote goes TO dragged tote's original slot
    
    _isSwapAnimating = true;
    _toteTrailHistory.clear();
    _swapAnimController.forward(from: 0);
  }

  void _buildRackGeometry() {
    // Track grid dimensions for change detection
    final state = Provider.of<InventoryState>(context, listen: false);
    _lastRows = state.gridRows;
    _lastCols = state.gridCols;
    
    // ============================================================
    // ANIMATION FIX: Preserve existing Box3D instances during swap
    // This prevents "dead object" references breaking animations
    // ============================================================
    Map<String, Box3D> existingVisuals = {};
    for (var b in totes) {
      if (b.id != null) existingVisuals[b.id!] = b;
    }
    
    lumber.clear();
    totes.clear();
    
    // FIX: DYNAMIC RACK GEOMETRY - Use state dimensions, not hardcoded 5x6
    // Geometry lives in engine/scene_builder.dart (pure Dart, C++ port seam).
    final dims = RackDimensions(rows: state.gridRows, cols: state.gridCols);
    
    // MATERIAL SYSTEM: Posts use frameSecondary color, beams use frameColor
    lumber.addAll(buildRackLumber(dims, frameColor: state.frameColor, postColor: state.frameSecondary));
    
    // EVOLVING SLOT-IDENTITY: Initialize or update SlotStates for each tote
    String? currentActiveId = activeTote?.id;
    activeTote = null;
    int boxIndex = 0;

    // DEBUG: Count floor totes BEFORE rendering loop
    final floorTotesInState = state.allTotes.where((t) => t.row < 0).toList();
    if (floorTotesInState.isNotEmpty) {
      DebugLogger().log("BUILD_GEOM: Found ${floorTotesInState.length} floor totes in state: ${floorTotesInState.map((t) => '${t.displayAlias}@(${t.orphanX?.toStringAsFixed(0)},${t.orphanZ?.toStringAsFixed(0)})').join(', ')}");
    }

    for (var tote in state.allTotes) {
      // Calculate target position based on tote location (rack slot or floor)
      final targetPos = toteTargetPosition(tote, dims);
      if (tote.row < 0 && (tote.orphanX == null || tote.orphanZ == null)) {
        DebugLogger().log("FLOOR RENDER WARNING: ${tote.displayAlias} missing coordinates, using fallbacks");
      }
      
      bool isSelected = currentActiveId == tote.id;
      boxIndex++;
      
      // Initialize SlotState if not exists
      if (!_slotStates.containsKey(tote.id)) {
        _slotStates[tote.id] = SlotState(
          row: tote.row,
          col: tote.col,
          initialBoxIds: [boxIndex],
          containedBoxIds: [boxIndex],
        );
      } else {
        // Update slot position if tote moved
        SlotState existingState = _slotStates[tote.id]!;
        if (existingState.row != tote.row || existingState.col != tote.col) {
          // Box moved to new slot - mark dirty and update
          existingState.markDirty();
          _slotStates[tote.id] = SlotState(
            row: tote.row,
            col: tote.col,
            initialBoxIds: existingState.initialBoxIds,
            containedBoxIds: existingState.containedBoxIds,
          )..markDirty();
        }
      }
      
      // Generate evolved display alias — slot letter from convention (not hardcoded row=letter)
      SlotState slotState = _slotStates[tote.id]!;
      final slotLetter = tote.row >= 0 ? state.getSlotLetterFromConvention(slotState.row, slotState.col) : "F";
      String evolvedAlias = generateEvolvedTag(
        slotLetter,
        slotState.containedBoxIds,
        slotState.initialBoxIds,
        evolutionHistory: slotState.evolutionHistory,
      );
      
      // LIVING INVENTORY: Convert Tote particles to Box3D particle data (null-safe)
      final particleData = particleDataFor(tote);
      // GOLD BETA: X-ray mode respects tote.isXrayMode (applied by the builder).

      // CYAN PHANTOM FIX: Avoid debug/default cyan; use theme default for rack totes
      final bodyColor = resolveBodyColor(tote, state.defaultBodyColor);
      final lidColor = resolveLidColor(tote, state.defaultLidColor);
      
      // ============================================================
      // ANIMATION FIX: Reuse existing Box3D if available & animating
      // ============================================================
      Box3D box;
      final isBeingAnimated = _isSwapAnimating && 
          (_swapToteA?.id == tote.id || _swapToteB?.id == tote.id);
      
      if (existingVisuals.containsKey(tote.id)) {
        // REUSE existing instance to preserve animation state
        box = existingVisuals[tote.id]!;
        
        // Only update position if NOT currently animating this tote
        if (!isBeingAnimated) {
          box.position = targetPos;
        }
        
        // Always update non-position properties
        applyToteAppearance(box, tote,
            bodyColor: bodyColor,
            lidColor: lidColor,
            displayAlias: evolvedAlias,
            isSelected: isSelected,
            particles: particleData);
      } else {
        // CREATE new Box3D (first time or after deletion)
        box = buildToteBox(tote, targetPos,
            bodyColor: bodyColor,
            lidColor: lidColor,
            displayAlias: evolvedAlias,
            isSelected: isSelected,
            particles: particleData);
        if (tote.photoPath != null) _loadToteImage(box, tote.photoPath!);
      }
      
      if (isSelected) activeTote = box;
      totes.add(box);
    }

    // ============================================================
    // EMPTY SLOT GHOST BOXES: Create royal blue ghost boxes for selected empty slots
    // ============================================================
    for (var slot in state.selectedEmptySlots) {
      final emptyRow = slot['row']!;
      final emptyCol = slot['col']!;

      // Create ghost box for empty slot (deep complementary color - cannot be dragged)
      // CRITICAL: No id = not draggable (hit testing requires id)
      totes.add(buildEmptySlotGhost(emptyRow, emptyCol,
          bodyColor: state.emptySlotColor.withOpacity(0.7), // Deep complementary color body
          lidColor: state.emptySlotLidColor, // Lighter complementary lid
          style: state.defaultStyle, // FIX: Use global style setting
          displayAlias: state.formatSlotLabel(emptyRow, emptyCol)));
    }

    // Floor parking is now handled by direct clicking on the 3D runway volume
    // No static ghost box needed - runway itself shows parking area
    
    // DEBUG: Final count - log floor totes
    final floorBoxes = totes.where((b) => b.isOrphaned && !b.isGhost).length;
    final ghostBoxes = totes.where((b) => b.isGhost).length;
    DebugLogger().log("BUILD_GEOM DONE: ${totes.length} total, $floorBoxes floor, $ghostBoxes ghost (state has ${state.allTotes.where((t) => t.row < 0).length} floor totes)");

    setState(() {});
  }

  Map<String, ui.Image> _imageBuffer = {};
  Future<void> _loadToteImage(Box3D box, String path) async {
    if (_imageBuffer.containsKey(path)) { box.textureImage = _imageBuffer[path]; return; }
    try {
      ui.Image image;
      if (kIsWeb) {
        final completer = Completer<ui.Image>();
        final img = NetworkImage(path);
        final stream = img.resolve(ImageConfiguration.empty);
        stream.addListener(ImageStreamListener((info, _) => completer.complete(info.image), onError: (e, s) => completer.completeError(e, s)));
        image = await completer.future;
      } else {
        final bytes = await File(path).readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        image = frame.image;
      }
      _imageBuffer[path] = image; box.textureImage = image;
      if (mounted) setState(() {});
    } catch (e) { print("Error loading image: $e"); }
  }

  // BETA LAUNCH: Track previous pan/zoom for impulse calculation
  Offset _prevPan = Offset.zero;
  double _prevZoom = 0.45;
  
  void _gameLoop(Duration elapsed) {
    if (activeTote != null) { swingX *= 0.9; swingY *= 0.9; }
    
    // LIVING INVENTORY: Update emoji physics
    final state = Provider.of<InventoryState>(context, listen: false);
    if (state.showInteractiveEmojis) {
      // Pass the ID of the tote being dragged to activate its physics
      String? movingId = (_isDragging && activeTote != null) ? activeTote!.id : null;
      state.updateEmojiPhysics(movingToteId: movingId);
      // Sync particle positions from model to Box3D
      _syncParticlePositions();
      
      // BETA LAUNCH: Update persistent physics and apply camera impulse
      _updatePersistentPhysics();
    }
    
    // PHOTON VFX: Update spark particles (1.667s lifecycle)
    _photonController.update(0.016);
    
    setState(() {});
  }
  
  /// BETA LAUNCH: Update persistent emoji physics with camera impulse
  void _updatePersistentPhysics() {
    // Calculate delta time (approx 16ms for 60fps)
    const double dt = 0.016;
    
    // Calculate camera movement delta
    final panDelta = pan - _prevPan;
    final zoomDelta = zoom - _prevZoom;
    
    // Get visible tote IDs
    final visibleToteIds = totes.where((t) => t.id != null).map((t) => t.id!).toList();
    
    // Apply camera impulse to all visible totes if camera moved significantly
    if (panDelta.distance > 2.0 || zoomDelta.abs() > 0.01) {
      PersistentEmojiPhysics.applyCameraImpulse(pan, zoom, visibleToteIds);
    }
    
    // Update all physics simulations
    PersistentEmojiPhysics.updateAll(dt);
    
    // Store current values for next frame
    _prevPan = pan;
    _prevZoom = zoom;
  }
  
  /// LIVING INVENTORY: Sync particle positions from Tote model to Box3D visual
  void _syncParticlePositions() {
    final state = Provider.of<InventoryState>(context, listen: false);
    if (state.allTotes.isEmpty) return;
    
    for (int i = 0; i < totes.length; i++) {
      final box = totes[i];
      if (box.id == null) continue;
      
      // Find matching tote model by ID (safe lookup)
      final toteModel = state.allTotes.firstWhere(
        (t) => t.id == box.id, 
        orElse: () => state.allTotes.first,
      );
      
      // Only sync if we found the correct model
      if (toteModel.id == box.id && toteModel.particles.isNotEmpty) {
        // Rebuild particle list each frame
        box.particles = toteModel.particles.map((p) => 
          EmojiParticleData(char: p.char, pos: p.pos.clone())
        ).toList();
      }
    }
  }

  void _updateDrag(Offset screenPos) {
    if (activeTote == null) { dragStage = 0; return; }
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    double inch = 25.4;
    double dragDist = (screenPos - dragStartScreen).distance;
    if (dragStage == 0 && dragDist > 10) dragStage = 1; 
    if (dragStage == 1) {
      double liftProgress = (dragDist / 50.0).clamp(0.0, 1.0);
      double liftAmount = liftProgress * (1.5 * inch);
      activeTote!.position.y = activeToteOrigin!.y - liftAmount;
      if (liftProgress >= 1.0) { if (!isIso) { dragStage = 3; activeTote!.position.z = 0; } else dragStage = 2; }
    }
    if (dragStage == 2) {
      // UX OVERHAUL: VECTOR-BASED PHYSICS
      // Calculate the visual direction of "pulling out" on screen
      
      // 1. Project two points: Origin, and a point at Z = -100 (out towards camera)
      v.Vector3 origin3D = activeToteOrigin!;
      v.Vector3 out3D = origin3D + v.Vector3(0, 0, -100); // "Out" is Negative Z in our coord system
      
      Offset p1 = Projection3D.project(origin3D, viewMat, zoom, center);
      Offset p2 = Projection3D.project(out3D, viewMat, zoom, center);
      
      // 2. This is the visual direction of the rail on screen
      Offset railVector = p2 - p1;
      Offset dragVector = screenPos - dragStartScreen;
      
      // 3. Project drag onto rail vector using dot product
      // Formula: projection = (Drag . Rail) / |Rail|^2
      double dotProduct = dragVector.dx * railVector.dx + dragVector.dy * railVector.dy;
      double railLengthSq = railVector.distanceSquared;
      double projection = railLengthSq > 0 ? dotProduct / railLengthSq : 0;
      
      // 4. Apply to Z (Negative Z = pulled out)
      // projection of 1.0 means we're at Z = -100 relative to origin
      double newZ = (projection * -100.0).clamp(-800.0, 0.0);
      
      DebugLogger().log("RAIL: z=${newZ.toStringAsFixed(1)} proj=${projection.toStringAsFixed(2)}");

      activeTote!.position.z = newZ;
      
      // Lock X/Y to rail
      activeTote!.position.y = activeToteOrigin!.y - (1.5 * inch); 
      activeTote!.position.x = activeToteOrigin!.x;

      // Unlock Threshold: If pulled out past -500 units -> Release to Ragdoll
      if (activeTote!.position.z <= -500) {
        dragStage = 3; 
        DebugLogger().log("RAIL UNLOCKED -> RAGDOLL");
        final invState = Provider.of<InventoryState>(context, listen: false);
        SoundService().playImpact(invState);
        SoundService().triggerVibration(invState, type: HapticFeedbackType.medium);
      }
    }
    if (dragStage == 3) {
      v.Vector3 worldPos = Projection3D.unprojectToPlane(screenPos, viewMat, center, zoom, Projection3D.virtualPlaneZ);
      activeTote!.position.x = worldPos.x - (activeTote!.size.x / 2);
      activeTote!.position.y = worldPos.y; activeTote!.position.z = Projection3D.virtualPlaneZ;
      Offset velocity = screenPos - lastFocalPoint;
      swingX += velocity.dy * 0.02; swingY -= velocity.dx * 0.02;
      _checkDockingAlignment();
    }
    lastFocalPoint = screenPos;
  }

  void _checkDockingAlignment() {
    final state = Provider.of<InventoryState>(context, listen: false);
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    double inch = 25.4;
    double slotWidth = 20 * inch + 1.5 * inch; 
    double shelfHeight = 18.0 * inch;
    double baseOffset = 100.0;

    // 1. Project Active Tote center to Screen
    v.Vector3 toteCenterWorld = activeTote!.position + (activeTote!.size / 2);
    Offset toteScreenPos = Projection3D.project(toteCenterWorld, viewMat, zoom, center);

    Box3D? bestSnap;
    double minScreenDist = 80.0; // SNAP THRESHOLD: 80 pixels
    bool isFloorSnap = false;
    
    // Calculate rack bottom Y (matches orphan positioning)
    double rackBottomY = (state.gridRows * 18.0 * inch) + (10 * inch) + 200.0;
    
    // DECISION POINT: Is tote in FLOOR zone or RACK zone?
    // If clearly below rack, ONLY check floor snaps (no yellow rack ghosts)
    bool isInFloorZone = toteCenterWorld.y > rackBottomY - (activeTote!.size.y * 0.5);

    // ============================================================
    // 2. FLOOR DOCK: Multi-column floor snapping (5 slots for 5 columns)
    // PRIORITY: If in floor zone, ONLY show floor snaps
    // ============================================================
    if (isInFloorZone) {
      final toteW = activeTote!.size.x;
      final toteH = activeTote!.size.y;
      final toteD = activeTote!.size.z;
      
      // Floor Y position (top of box so bottom sits on runway)
      double floorY = rackBottomY - toteH;
      double floorZ = -1000.0; // Fixed Z position for all floor totes
      
      // Find all occupied floor slots (excluding the tote being dragged)
      final movingId = activeTote?.id;
      final occupiedFloorSlots = <int>{};
      for (var t in state.allTotes) {
        if (t.row == -1 && t.orphanX != null && t.id != movingId) {
          // Calculate which column this floor tote occupies
          int col = ((t.orphanX! - (1.5 * inch)) / slotWidth).round();
          if (col >= 0 && col < state.gridCols) {
            occupiedFloorSlots.add(col);
          }
        }
      }
      
      // Find CLOSEST available floor column to current drag position (with SCREEN DISTANCE check)
      double dragCenterX = toteCenterWorld.x;
      int closestAvailableCol = -1;
      double closestScreenDist = double.infinity;
      double floorSnapThreshold = 150.0; // Screen pixels threshold for floor snap
      
      for (int col = 0; col < state.gridCols; col++) {
        if (!occupiedFloorSlots.contains(col)) {
          double snapX = col * slotWidth + (1.5 * inch);
          v.Vector3 floorSnapCenter = v.Vector3(snapX + toteW/2, floorY + toteH/2, floorZ + toteD/2);
          Offset floorScreenPos = Projection3D.project(floorSnapCenter, viewMat, zoom, center);
          double screenDist = (toteScreenPos - floorScreenPos).distance;
          
          if (screenDist < floorSnapThreshold && screenDist < closestScreenDist) {
            closestScreenDist = screenDist;
            closestAvailableCol = col;
          }
        }
      }
      
      // Create cyan ghost ONLY if within snap threshold (otherwise off-snap dialog shows)
      if (closestAvailableCol >= 0) {
        double snapX = closestAvailableCol * slotWidth + (1.5 * inch);
        v.Vector3 floorSnapPos = v.Vector3(snapX, floorY, floorZ);
        
        bestSnap = Box3D(
          id: "ghost_floor_col$closestAvailableCol",
          position: floorSnapPos,
          size: activeTote!.size,
          color: Colors.cyan.withOpacity(0.7),
          lidColor: Colors.cyan.shade300,
          style: activeTote!.style,
          isGhost: true,
          isOrphaned: true,
        );
        isFloorSnap = true;
        DebugLogger().log("FLOOR SNAP: Slot ${(closestAvailableCol + 1).toString().padLeft(2, '0')} at X=${snapX.toStringAsFixed(0)} dist=${closestScreenDist.toStringAsFixed(0)}px");
      } else {
        // No floor slot close enough OR all full - off-snap dialog will show
        DebugLogger().log("FLOOR ZONE: No snap (slots full or not close enough, threshold=${floorSnapThreshold}px)");
      }
    } else {
      // ============================================================
      // 3. RACK DOCK: Check rack slots (yellow ghost)
      // ============================================================
      for (int r = 0; r < state.gridRows; r++) {
        for (int c = 0; c < state.gridCols; c++) {
          double targetX = c * slotWidth + (1.5 * inch);
          double targetY = r * shelfHeight + baseOffset + (3.5 * inch);
          v.Vector3 slotPosWorld = v.Vector3(targetX, targetY, 0);
          v.Vector3 slotCenterWorld = slotPosWorld + (activeTote!.size / 2);
          
          Offset slotScreenPos = Projection3D.project(slotCenterWorld, viewMat, zoom, center);
          double dist = (toteScreenPos - slotScreenPos).distance;

          if (dist < minScreenDist) {
            minScreenDist = dist;
            bestSnap = Box3D(
              position: slotPosWorld,
              size: activeTote!.size,
              color: Colors.yellow.withOpacity(0.5),
              lidColor: Colors.yellow,
              style: activeTote!.style,
              isGhost: true,
            );
            isFloorSnap = false;
          }
        }
      }
    }

    // 4. Apply SNAP if found (rack OR floor)
    if (bestSnap != null) {
      if (ghostBox == null || (ghostBox!.position - bestSnap.position).length > 1.0) {
        ghostBox = bestSnap;
        if (isFloorSnap) {
          DebugLogger().log("FLOOR SNAP: Single ghost at (${bestSnap.position.x.toStringAsFixed(0)}, ${bestSnap.position.z.toStringAsFixed(0)})");
        } else {
          DebugLogger().log("RACK SNAP: Ghost at rack slot");
        }
        HapticFeedback.selectionClick();
      }
    } else {
      // No snap found - clear ghost
      if (ghostBox != null) {
        DebugLogger().log("SNAP CLEARED: No valid snap target");
      }
      ghostBox = null;
    }
  }

  /// Merge zone rect (left side of screen). Used for drop detection.
  Rect _mergeZoneRect(BuildContext ctx) {
    final size = MediaQuery.of(ctx).size;
    const w = 64.0;
    const h = 80.0;
    return Rect.fromLTWH(16, (size.height / 2) - (h / 2), w, h);
  }

  /// ATOMIC MOVE HANDLER: Sticky Floor + AdMob Safe
  /// Forces floor drops to stick to the nearest available column.
  Future<void> _handleSnap({Offset? dropScreenPos}) async {
    if (activeTote == null) {
      _resetDrag();
      return;
    }

    final Box3D currentTote = activeTote!;
    final String? movingId = currentTote.id;

    if (movingId == null) {
      DebugLogger().log("SNAP ERROR: Tote ID is null");
      _resetDrag();
      return;
    }

    final state = Provider.of<InventoryState>(context, listen: false);
    final pos = dropScreenPos ?? lastFocalPoint;

    // ============================================================
    // CASE 0: COMBINE - Drop on merge icon
    // ============================================================
    if (dragStage >= 2 && _mergeZoneRect(context).contains(pos)) {
      if (_mergeMode == 0) {
        // First tote: park it, enter merge mode
        setState(() {
          _mergeMode = 1;
          _mergeToteId = movingId;
        });
        _resetDrag();
        _buildRackGeometry();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10nNow.canvasMergePrompt),
              backgroundColor: Colors.orange.shade700,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return;
      }
      if (_mergeMode == 1 && _mergeToteId != null && _mergeToteId != movingId) {
        // Second tote: merge into first
        final toteA = state.allTotes.firstWhere((t) => t.id == _mergeToteId, orElse: () => state.allTotes.first);
        final toteB = state.allTotes.firstWhere((t) => t.id == movingId, orElse: () => state.allTotes.first);
        if (toteA.id != toteB.id && toteA.row >= 0 && toteB.row >= 0) {
          await state.mergeTotes(toteA, toteB);
          _mergeSlotStatesForMerge(toteA.id, toteB.id);
          setState(() {
            _mergeMode = 0;
            _mergeToteId = null;
          });
          _resetDrag();
          _buildRackGeometry();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(l10nNow.canvasMerged(toteB.displayAlias, toteA.displayAlias)),
                backgroundColor: Colors.green.shade700,
              ),
            );
          }
          return;
        }
      }
      // Same tote or invalid: just reset merge mode and fall through
      setState(() { _mergeMode = 0; _mergeToteId = null; });
    }
    final inch = 25.4;
    // Calculate rack bottom visual boundary. Anything below this Y value is the "Floor Zone".
    final rackBottomY = (state.gridRows * 18.0 * inch) + (10 * inch) + 100.0;
    
    // Get authoritative tote from state
    final authToteIndex = state.allTotes.indexWhere((t) => t.id == movingId);
    final authTote = authToteIndex != -1 ? state.allTotes[authToteIndex] : null;
    final isAlreadyOnFloor = authTote != null && authTote.row == -1;
    
    DebugLogger().log("SNAP: stage=$dragStage ghost=${ghostBox != null} id=${movingId.substring(0, 8)}");

    // EARLY EXIT: If tote wasn't moved enough, just deselect
    if (dragStage < 2 && ghostBox == null) {
      _resetDrag();
      return;
    }

    // ============================================================
    // CASE 1: GHOST SNAP (Perfect alignment with yellow/cyan ghost)
    // ============================================================
    if (ghostBox != null && ghostBox!.isOrphaned) {
      final floorX = ghostBox!.position.x;
      final floorZ = ghostBox!.position.z;
      
      final slotWidth = 20 * inch + 1.5 * inch;
      final margin = 1.5 * inch;
      int floorSlot = ((floorX - margin) / slotWidth).round().clamp(0, state.gridCols - 1);
      String slotLabel = (floorSlot + 1).toString().padLeft(2, '0');

      if (authTote == null) { _resetDrag(); return; }
      
      setState(() { _mergeMode = 0; _mergeToteId = null; });
      if (isAlreadyOnFloor) {
        await state.updateFloorTotePosition(authTote.id, floorX, floorZ, logicalCol: floorSlot);
      } else {
        // TASK 3: Call updated orphan logic and await DB
        await state.orphanToteWithPosition(authTote, orphanX: floorX, orphanZ: floorZ);
      }
      
      if (!mounted) return;
      _buildRackGeometry();
      setState(() {
        _swapMessage = l10nNow.canvasMsgFloorCol(slotLabel);
        _swapIsSwap = false;
      });
      _swapController.forward(from: 0);
      SoundService().playImpact(state, isFloor: true);
      SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
      // DELAY RESET: Keep highlight
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _resetDrag();
      });
      return;
    }

    // ============================================================
    // CASE 2: SMART FLOOR SLOTTING (Spatial Domination + Atomic Swapping)
    // ============================================================
    if (ghostBox == null) {
      // Check if we are physically below the rack shelf area
      // We use a lenient threshold so anything "low enough" sticks to the floor
      final floorZoneThreshold = rackBottomY - (15.0 * inch * 2.0); // More lenient threshold
      bool isInFloorZone = currentTote.position.y > floorZoneThreshold;
      
      DebugLogger().log("SNAP_CHECK: y=${currentTote.position.y.toStringAsFixed(0)} threshold=${floorZoneThreshold.toStringAsFixed(0)} inZone=$isInFloorZone");

      if (isInFloorZone) {
        // SMART SLOTTING: Calculate target column from drop X position
        final slotWidth = 20 * inch + 1.5 * inch;
        final margin = 1.5 * inch;
        int targetCol = ((currentTote.position.x - margin) / slotWidth).round().clamp(0, state.gridCols - 1);
        
        // Get exact visual position for floor slot center
        final floorX = targetCol * slotWidth + margin;
        final floorZ = -1000.0; // Fixed Z for all floor totes
        
        // Check if target floor slot is occupied
        final occupant = state.getToteAtFloorSlot(targetCol, excludeToteId: movingId);
        
        if (authTote == null) {
          DebugLogger().log("FLOOR_DROP ERROR: authTote is null");
          _resetDrag();
          return;
        }

        setState(() { _mergeMode = 0; _mergeToteId = null; });
        if (occupant != null) {
          DebugLogger().log("FLOOR_DROP: Atomic swap with ${occupant.displayAlias}");
          // ATOMIC SWAP: Displace occupant to dragging tote's original position
          await state.swapFloorToteWithOccupant(
            draggingTote: authTote,
            targetFloorCol: targetCol,
            floorX: floorX,
            floorZ: floorZ,
            originalRow: _dragOriginalRow,
            originalCol: _dragOriginalCol,
          );
          
          final slotLabel = (targetCol + 1).toString().padLeft(2, '0');
          setState(() {
            _swapMessage = l10nNow.canvasMsgSwap(state.getDisplayName(authTote), state.getDisplayName(occupant));
            _swapIsSwap = true;
          });
        } else {
          // EMPTY SLOT: Place dragging tote
          if (isAlreadyOnFloor) {
            DebugLogger().log("FLOOR_DROP: Updating existing floor tote ${authTote.displayAlias}");
            await state.updateFloorTotePosition(authTote.id, floorX, floorZ, logicalCol: targetCol);
          } else {
            DebugLogger().log("FLOOR_DROP: Orphaning rack tote ${authTote.displayAlias}");
            await state.orphanToteWithPosition(authTote, orphanX: floorX, orphanZ: floorZ);
          }
          
          final slotLabel = (targetCol + 1).toString().padLeft(2, '0');
          setState(() {
            _swapMessage = l10nNow.canvasMsgFloorParkedAt(state.getDisplayName(authTote), slotLabel);
            _swapIsSwap = false;
          });
        }
        
        // CRITICAL: Force rebuild BEFORE resetting drag
        _buildRackGeometry();
        _swapController.forward(from: 0);
        SoundService().playImpact(state, isFloor: true);
        SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
        // DELAY RESET: Keep highlight visible
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _resetDrag();
            // Re-fetch state one more time to be absolutely sure
            _buildRackGeometry();
          }
        });
        DebugLogger().log("FLOOR DROP COMPLETE: ${authTote.displayAlias} at col $targetCol");
        return;
      }

      // If NOT in floor zone -> Show Dialog
      _showOffSnapDialog();
      return;
    }
    
    // ============================================================
    // CASE 3: RACK DOCK (Standard Logic)
    // ============================================================
    v.Vector3 snapPos = ghostBox!.position.clone();
    double slotWidth = 20 * inch + 1.5 * inch;
    double shelfHeight = 18.0 * inch;
    
    // Use CENTER of tote for strict column bucketing
    double toteCenterX = snapPos.x + ((20 * inch) / 2);
    double toteCenterY = snapPos.y - 100 - (3.5 * inch) + ((18 * inch) / 2);
    
    int targetCol = (toteCenterX / slotWidth).floor().clamp(0, state.gridCols - 1);
    int targetRow = (toteCenterY / shelfHeight).floor().clamp(0, state.gridRows - 1);
    
    final occupantIndex = state.allTotes.indexWhere(
      (t) => t.row == targetRow && t.col == targetCol && t.id != movingId
    );
    bool isSwap = occupantIndex != -1;
    
    setState(() { _mergeMode = 0; _mergeToteId = null; });
    // SWAP LOGIC
    if (isSwap) {
      final occupant = state.allTotes[occupantIndex];
      Box3D? existingBox3D;
      for (final box in totes) { if (box.id == occupant.id) { existingBox3D = box; break; } }
      
      if (existingBox3D != null) {
        v.Vector3 draggedToteOriginalPos = activeToteOrigin ?? currentTote.position.clone();
        v.Vector3 existingToteOriginalPos = v.Vector3(
          occupant.col * slotWidth + (1.5 * inch),
          occupant.row * shelfHeight + 100 + (3.5 * inch),
          0,
        );
        _animateSwap(currentTote, existingBox3D, draggedToteOriginalPos, existingToteOriginalPos, snapPos);
        setState(() { 
          _swapMessage = l10nNow.canvasMsgSwap(state.getDisplayName(authTote!), state.getDisplayName(occupant)); 
          _swapIsSwap = true; 
        });
      }
      state.performAtomicMove(toteId: movingId, targetRow: targetRow, targetCol: targetCol, originRow: _dragOriginalRow, originCol: _dragOriginalCol);
    } else {
      // NORMAL DOCK
      currentTote.position = snapPos;
      setState(() { _swapMessage = l10nNow.canvasMsgDocked(state.getDisplayName(authTote!)); _swapIsSwap = false; });
      state.performAtomicMove(toteId: movingId, targetRow: targetRow, targetCol: targetCol, originRow: _dragOriginalRow, originCol: _dragOriginalCol);
      _buildRackGeometry();
    }
    
    _swapController.forward(from: 0);
    SoundService().playImpact(state, material: state.materialSystem);
    SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
    // DELAY RESET: Keep highlight during animation
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _resetDrag();
    });
  }
  
  /// Reset drag state cleanly
  void _resetDrag() {
    setState(() {
      if (activeTote != null) {
        activeTote!.isSelected = false;
      }
      activeTote = null;
      ghostBox = null;
      dragStage = 0;
      // Don't clear _mergeMode here - only clear when user does a normal dock/floor
    });
  }
  
  /// FLOOR ORPHAN: Snap tote to floor grid when no rack slot is found
  /// Creates a "parking spot" for manual swaps
  void _snapToFloorOrphan(Box3D tote) {
    final state = Provider.of<InventoryState>(context, listen: false);
    final inch = 25.4;
    final footWidth = 12 * inch;
    
    // Calculate floor grid snap position
    double snapX = (tote.position.x / footWidth).round() * footWidth;
    double snapZ = tote.position.z.clamp(-60 * inch, -20 * inch); // Keep in front of rack (NEGATIVE Z)
    
    // Update visual position
    tote.position.x = snapX;
    tote.position.y = 0; // Floor level
    tote.position.z = snapZ;
    
    // Find authoritative tote data by ID
    final toteIndex = state.allTotes.indexWhere((t) => t.id == tote.id);
    if (toteIndex == -1) {
      DebugLogger().log("FLOOR ORPHAN ERROR: Tote ${tote.id} not found in state");
      return;
    }
    
    state.moveTote(state.allTotes[toteIndex], -1, -1, floorX: snapX, floorZ: snapZ);

    // Show notification
    setState(() {
      _swapMessage = l10nNow.canvasMsgFloorParked(state.getDisplayName(state.allTotes[toteIndex]));
      _swapIsSwap = false;
    });
    _swapController.forward(from: 0);
    SoundService().playImpact(state, isFloor: true);
    SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
    // Apply physics impulse
    if (tote.id != null) {
      PersistentEmojiPhysics.applyToteMovementImpulse(
        tote.id!,
        v.Vector3(0, -100, snapZ),
      );
    }
    DebugLogger().log("FLOOR ORPHAN: ${tote.id?.substring(0, 8)} at x=${snapX.toStringAsFixed(0)} z=${snapZ.toStringAsFixed(0)}");
    
    // Rebuild to show floor tote (no need - state listener handles it)
  }

  void _handleTapDown(TapDownDetails d) {
    _noteGuestTipClick();
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    Box3D? hit; double minDepth = -double.infinity;
    for (var tote in totes) {
      // Skip ghost boxes (floor parking indicators) from hit detection
      if (tote.isGhost == true) continue;

      v.Vector3 frontCenter = tote.getFrontCenter();
      Offset pos2d = Projection3D.project(frontCenter, viewMat, zoom, center);
      double hitRadius = (tote.size.x / 2) * zoom;
      if ((d.localPosition - pos2d).distance < hitRadius) {
        v.Vector3 rotated = viewMat.transformed3(frontCenter);
        if (rotated.z > minDepth) { minDepth = rotated.z; hit = tote; }
      }
    }
    if (hit != null) DebugLogger().log("HIT: " + (hit.id?.substring(0,8) ?? "NONE") + " stage=$dragStage");
    else DebugLogger().log("MISS at " + d.localPosition.toString());
    setState(() {
      if (hit == null) { _mergeMode = 0; _mergeToteId = null; } // Cancel merge mode on tap-away
      for (var t in totes) t.isSelected = false;
      if (hit != null) {
        final hitTote = hit!; // Promote to non-null for closure
        final hitId = hitTote.id; // Capture id for closure
        
        if (activeTote?.id == hitId && hitTote.photoPath != null) _viewFullPhoto();
        _selectedRackToteIds.clear(); // Clear multi-select when user taps a tote
        hitTote.isSelected = true; activeTote = hitTote; activeToteOrigin = hitTote.position.clone();
        dragStartScreen = d.localPosition; dragStartWorld = hitTote.position.clone();
        isLockedToRail = isIso;

        final invState = Provider.of<InventoryState>(context, listen: false);
        // Sync color flyout to new selection when user taps a different tote
        if (_canvasColorFlyoutTote != null && hitId != null) {
          final match = invState.allTotes.where((t) => t.id == hitId).toList();
          if (match.isNotEmpty) _canvasColorFlyoutTote = match.first;
        }

        // Trigger Haptics/Sound on selection
        SoundService().playImpact(invState);
        SoundService().triggerVibration(invState, type: HapticFeedbackType.selection);
        
        // EYEBALL FIX: Turn on labels when selecting a tote (unless explicitly toggled off)
        if (!invState.showLabels) {
          invState.toggleLabels();
        }

        // SELECT TOTE MODE: Return to database view after selection
        if (invState.isSelectToteMode) {
          invState.toggleSelectToteMode(false);
          _focusTote(hitId!); // Pan and focus
          _showInventorySheet(); // Open DB mode
          return; // Stop further tap handling
        }
        
        // ATOMIC FIX: Store original row/col from AUTHORITATIVE source at drag start
        if (hitId != null) {
          final invState = Provider.of<InventoryState>(context, listen: false);
          final toteIndex = invState.allTotes.indexWhere((t) => t.id == hitId);
          
          if (toteIndex != -1) {
            // Found the authoritative tote - use its position
            final authTote = invState.allTotes[toteIndex];
            _dragOriginalRow = authTote.row;
            _dragOriginalCol = authTote.col;
            DebugLogger().log("DRAG START: id=$hitId origin=($_dragOriginalRow, $_dragOriginalCol)");
            // Only clear empty slot selection when selecting a RACK tote (keeps [+] after tapping floor totes)
            if (authTote.row >= 0 && authTote.col >= 0) {
              invState.clearEmptySlotSelection();
            }
          } else {
            // SAFETY: Tote not found in state - use visual position as fallback
            DebugLogger().log("DRAG WARNING: Tote $hitId not in InventoryState, using visual pos");
            final inch = 25.4;
            final slotWidth = 20 * inch + 1.5 * inch;
            final shelfHeight = 18.0 * inch;
            _dragOriginalCol = (hitTote.position.x / slotWidth).round().clamp(0, invState.gridCols - 1);
            _dragOriginalRow = ((hitTote.position.y - 100 - 3.5 * inch) / shelfHeight).round().clamp(0, invState.gridRows - 1);
            // Don't clear empty slot selection for floor totes
            if (hitTote.isOrphaned == false) {
              invState.clearEmptySlotSelection();
            }
          }
        }
      } else {
        // NO TOTE HIT: Check floor parking area or empty grid slots
        activeTote = null;
        if (!_checkFloorParkingSelection(d.localPosition)) {
          _checkEmptySlotSelection(d.localPosition);
        }
      }
    });
  }
  
  /// FLOOR PARKING SELECTION: Check if user clicked on the runway area
  bool _checkFloorParkingSelection(Offset screenPos) {
    final state = Provider.of<InventoryState>(context, listen: false);
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);

    // Calculate runway bounds
    final inch = 25.4;
    double rackBottomY = (state.gridRows * 18.0 * inch) + (10 * inch) + 200.0; // Add padding
    final toteHeight = 15 * inch;

    final runwayBackZ = -500.0;
    final runwayFrontZ = -1500.0;
    final runwayMinX = -500.0;
    final runwayMaxX = (state.gridCols * (20 * inch + 1.5 * inch)) + 500.0;

    // Check if click is within runway volume by projecting to floor plane
    try {
      // Project to floor plane (Y = rackBottomY)
      v.Vector3 worldPos = Projection3D.unprojectToPlane(screenPos, viewMat, center, zoom, rackBottomY);

      // Check if within runway bounds (X and Z)
      if (worldPos.x >= runwayMinX && worldPos.x <= runwayMaxX &&
          worldPos.z >= runwayFrontZ && worldPos.z <= runwayBackZ) {

        // Found floor parking spot - create orphan tote here
        final orphanX = worldPos.x;
        final orphanZ = -1000.0; // Fixed Z position for parking (in blueish area)

        // Create a new tote at this floor position
        _createFloorToteAt(orphanX, orphanZ);
        DebugLogger().log("FLOOR PARKING: Created tote at X=$orphanX, Z=$orphanZ");
        return true;
      }
    } catch (e) {
      // Projection failed - not a valid position
      DebugLogger().log("FLOOR PARKING: Projection failed for ${screenPos}");
    }

    return false;
  }

  /// Create a new tote parked on the floor at specified coordinates
  Future<void> _createFloorToteAt(double orphanX, double orphanZ) async {
    final state = Provider.of<InventoryState>(context, listen: false);

    // Generate new tote
    String newId = "T_${DateTime.now().millisecondsSinceEpoch}";
    String alias = Tote.generateAlias(state.operationCount); // Use operation count as index

    Tote newTote = Tote(
      id: newId,
      row: -1, // Floor sentinel
      col: -1, // Floor sentinel
      orphanX: orphanX,
      orphanZ: orphanZ,
      contents: "Floor Parked Item",
      emojis: "📦",
      displayAlias: alias,
    );

    // Add to state and save
    state.allTotes.add(newTote);
    await state.saveToteChanges(newTote); // This handles DB insertion

    // Rebuild geometry to show the new tote
    _buildRackGeometry();

    // Notify UI
    state.notifyListeners();

    DebugLogger().log("CREATED FLOOR TOTE: $alias at ($orphanX, $orphanZ)");
  }

  /// EMPTY SLOT SELECTION: Check if user clicked on an empty grid slot
  void _checkEmptySlotSelection(Offset screenPos) {
    final state = Provider.of<InventoryState>(context, listen: false);
    final inch = 25.4;
    
    // Convert screen position to world coordinates
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    
    // Unproject: Find which grid slot the click is over
    // This is an approximation - we iterate through all slots and find closest
    double slotWidth = 20 * inch + 1.5 * inch;
    double shelfHeight = 18.0 * inch;
    
    int? clickedRow;
    int? clickedCol;
    double minDist = double.infinity;
    
    for (int row = 0; row < state.gridRows; row++) {
      for (int col = 0; col < state.gridCols; col++) {
        // Check if slot is empty
        bool isEmpty = !state.allTotes.any((t) => t.row == row && t.col == col);
        if (!isEmpty) continue;
        
        // Calculate slot center in world space
        double x = col * slotWidth + (1.5 * inch) + (10 * inch); // slot center
        double y = row * shelfHeight + 100 + (3.5 * inch) + (7.5 * inch); // slot center
        v.Vector3 slotCenter = v.Vector3(x, y, 0);
        
        // Project to screen
        Offset slotScreen = Projection3D.project(slotCenter, viewMat, zoom, center);
        
        double dist = (screenPos - slotScreen).distance;
        double hitRadius = (10 * inch) * zoom; // Slot half-width
        
        if (dist < hitRadius && dist < minDist) {
          minDist = dist;
          clickedRow = row;
          clickedCol = col;
        }
      }
    }
    
    if (clickedRow != null && clickedCol != null) {
      // Check if already selected - if so, deselect it
      if (state.isEmptySlotSelected(clickedRow, clickedCol)) {
        state.deselectEmptySlot(clickedRow, clickedCol);
        DebugLogger().log("EMPTY SLOT DESELECTED: row=$clickedRow col=$clickedCol");
      } else {
        state.selectEmptySlot(clickedRow, clickedCol);
        DebugLogger().log("EMPTY SLOT SELECTED: row=$clickedRow col=$clickedCol");
      }
    } else {
      // Clicked outside any slot - clear all selections
      state.clearEmptySlotSelection();
    }
  }
  
  /// Calculate screen X position for a grid column
  double _calculateScreenX(int col) {
    final inch = 25.4;
    double slotWidth = 20 * inch + 1.5 * inch;
    double x = col * slotWidth + (1.5 * inch) + (10 * inch);
    
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    
    Offset screenPos = Projection3D.project(v.Vector3(x, 0, 0), viewMat, zoom, center);
    return screenPos.dx - 28; // Offset for FAB centering
  }
  
  /// Calculate screen Y position for a grid row
  double _calculateScreenY(int row) {
    final inch = 25.4;
    double shelfHeight = 18.0 * inch;
    double y = row * shelfHeight + 100 + (3.5 * inch) + (7.5 * inch);
    
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
    
    Offset screenPos = Projection3D.project(v.Vector3(0, y, 0), viewMat, zoom, center);
    return screenPos.dy - 28; // Offset for FAB centering
  }

  void _toggleView() {
    setState(() {
      isIso = !isIso;
      activeTote = null;
      
      // CONTEXTUAL WANDER: Both views now use _fitToExtents for proper framing
      // "The Nats Behind Fix" - Increase default camera distance, no tight zoom
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitToExtents());
    });
  }

  /// EYEBALL: Smooth animated zoom to geometric center of shelf totes.
  /// Zooms in slightly out from fit so labels are readable. Uses same easing as database pan.
  void _animateZoomToLabels() {
    final shelfBoxes = totes.where((b) => !b.isOrphaned && !b.isGhost).toList();
    final boxes = shelfBoxes.isNotEmpty ? shelfBoxes : totes;
    if (boxes.isEmpty && lumber.isEmpty) return;

    final size = MediaQuery.of(context).size;
    final viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (var box in boxes) {
      for (var corner in box.getCorners()) {
        v.Vector3 r = viewMat.transformed3(corner);
        minX = min(minX, r.x); maxX = max(maxX, r.x);
        minY = min(minY, r.y); maxY = max(maxY, r.y);
      }
    }
    double contentW = maxX - minX;
    double contentH = maxY - minY;
    if (contentW == 0 || contentH == 0) return;

    double centerX = (minX + maxX) / 2;
    double centerY = (minY + maxY) / 2;
    double marginFactor = isIso ? 0.65 : 0.55;
    double availableW = size.width * marginFactor;
    double availableH = size.height * marginFactor;
    double zoomFactor = isIso ? 0.6 : 0.5;
    double targetZoom = (min(availableW / contentW, availableH / contentH) * zoomFactor).clamp(0.15, 2.5);
    targetZoom = (targetZoom * 1.75).clamp(0.15, 2.5); // Label readability - zoom a bit more than "all numbers visible"
    Offset targetPan = Offset(-centerX * targetZoom + (wanderOffsetX * targetZoom * 0.3), -centerY * targetZoom);

    _cameraController.stop();
    if (_panAnim != null) { pan = _panAnim!.value; _panAnim = null; }
    if (_zoomAnim != null) { zoom = _zoomAnim!.value; _zoomAnim = null; }
    _zoomAnim = Tween<double>(begin: zoom, end: targetZoom).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic),
    );
    _panAnim = Tween<Offset>(begin: pan, end: targetPan).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic),
    );
    // The persistent listener from initState applies _zoomAnim/_panAnim.
    _cameraController.duration = const Duration(milliseconds: 800);
    _cameraController.forward(from: 0);
  }

  void _fitToExtents() {
    if (lumber.isEmpty && totes.isEmpty) return;

    final state = Provider.of<InventoryState>(context, listen: false);
    final size = MediaQuery.of(context).size;
    final viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    
    double minX = double.infinity;
    double maxX = -double.infinity;
    double minY = double.infinity;
    double maxY = -double.infinity;

    for (var box in [...lumber, ...totes]) {
      for (var corner in box.getCorners()) {
        v.Vector3 rotated = viewMat.transformed3(corner);
        minX = min(minX, rotated.x);
        maxX = max(maxX, rotated.x);
        minY = min(minY, rotated.y);
        maxY = max(maxY, rotated.y);
      }
    }

    double contentW = maxX - minX;
    double contentH = maxY - minY;
    
    if (contentW == 0 || contentH == 0) return;

    // CONTEXTUAL WANDER: Increased margins for better context visibility
    // "The Nats Behind Fix" - Do NOT default to tight zoom
    double marginFactor = isIso ? 0.75 : 0.65; // Even more margin for Front 2D
    double availableW = size.width * marginFactor;
    double availableH = size.height * marginFactor;

    double zoomX = availableW / contentW;
    double zoomY = availableH / contentH;
    
    setState(() {
      // CONTEXTUAL WANDER: More gentle zoom (0.6x factor for ISO, 0.5x for Front 2D)
      // This ensures user sees contextual environment (racks/adjacent slots)
      double zoomFactor = isIso ? 0.6 : 0.5;
      zoom = (min(zoomX, zoomY) * zoomFactor).clamp(0.15, 2.5);
      // EYEBALL ZOOM: When labels are on, zoom in 1.75x so all tote numbers clearly visible (a bit more than minimum)
      if (state.showLabels) {
        zoom = (zoom * 1.75).clamp(0.15, 2.5);
      }
      
      // Center the bounding box with WANDER OFFSET
      // Shift slightly left so viewport "wanders" into world space on right
      double centerX = (minX + maxX) / 2;
      double centerY = (minY + maxY) / 2;
      
      // Apply contextual wander offset (shifted left by wanderOffsetX)
      pan = Offset(-centerX * zoom + (wanderOffsetX * zoom * 0.3), -centerY * zoom);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<InventoryState>(context);
    if (state.isLoading) return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))));
    // Clear Samsung/Android nav bar - move bottom icons up
    final bottomPad = MediaQuery.of(context).padding.bottom + 24;
    Widget body = Stack(
        children: [
          GestureDetector(
            onScaleStart: (details) {
              dragStartScreen = details.localFocalPoint; 
              lastFocalPoint = details.localFocalPoint;
              _pinchFocalPoint = details.localFocalPoint; // FOCAL PINCH: Store pinch origin
              
              // ORGANIC DRAG: Only start dragging if touch is physically ON the active tote
              _isDragging = false;
              if (activeTote != null) {
                final state = Provider.of<InventoryState>(context, listen: false);
                Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
                Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
                
                v.Vector3 frontCenter = activeTote!.getFrontCenter();
                Offset pos2d = Projection3D.project(frontCenter, viewMat, zoom, center);
                double hitRadius = (activeTote!.size.x / 2) * zoom * 1.5; // Slightly lenient hit area
                
                if ((details.localFocalPoint - pos2d).distance < hitRadius) {
                  _isDragging = true;
                  activeToteOrigin = activeTote!.position.clone();
                  dragStartWorld = activeTote!.position.clone();
                  
                  // UNPARK EMOJIS: Activate physics when drag starts
                  // Get actual Tote model from state to access real EmojiParticle objects
                  final toteModel = state.allTotes.firstWhere(
                    (t) => t.id == activeTote!.id,
                    orElse: () => state.allTotes.first,
                  );
                  for (var p in toteModel.particles) {
                    p.unpark();
                  }
                }
              }
              
              _baseZoom = zoom; // Capture base zoom for dampening
            },
            onScaleUpdate: (details) {
              if (details.pointerCount == 1 && _isDragging && activeTote != null) {
                setState(() => _updateDrag(details.localFocalPoint));
              } else {
                setState(() { 
                  _isDragging = false; // Switch to pan/zoom mode
                  // ORIGIN-BASED PINCH ZOOM: Zoom toward touch centroid
                  // PRIME DIRECTIVE: Heavy damping - multiple pinches required to go macro→micro
                  if (details.scale != 1.0) {
                    // Calculate new zoom with HEAVY dampening (0.15 = requires ~6 pinches for full range)
                    double targetZoom = (_baseZoom * details.scale).clamp(0.2, 2.5);
                    double delta = targetZoom - zoom;
                    // Heavy friction: 0.15 factor makes zooming feel precise, not slippery
                    double newZoom = zoom + delta * 0.15;
                    
                    // FOCAL POINT MATH: T' = T * S_focal
                    // Adjust pan so pinch point stays under fingers
                    Offset focalScreenPoint = details.localFocalPoint;
                    Offset screenCenter = Offset(
                      MediaQuery.of(context).size.width / 2,
                      MediaQuery.of(context).size.height / 2,
                    );
                    
                    // Vector from screen center to focal point
                    Offset focalOffset = focalScreenPoint - screenCenter - pan;
                    
                    // Scale factor
                    double scaleFactor = newZoom / zoom;
                    
                    // Adjust pan to keep focal point stationary
                    pan = pan - focalOffset * (scaleFactor - 1);
                    zoom = newZoom;
                  } else {
                    // Pure pan (no zoom)
                    pan += details.focalPointDelta;
                  }
                });
              }
            },
            onScaleEnd: (_) {
              if (_isDragging && activeTote != null) {
                // SLIPPERY HALT: Start deceleration on all particles when drag ends
                // Get actual Tote model from state to access real EmojiParticle objects
                final state = Provider.of<InventoryState>(context, listen: false);
                final toteModel = state.allTotes.firstWhere(
                  (t) => t.id == activeTote!.id,
                  orElse: () => state.allTotes.first,
                );
                for (var p in toteModel.particles) {
                  p.startSlipperyHalt();
                }
                
                _handleSnap(dropScreenPos: lastFocalPoint).then((_) {
                  if (mounted) {
                    // CRITICAL: Always clear ghost and active state after snap completes
                    setState(() {
                      _isDragging = false;
                      ghostBox = null; // Clear ghost artifact (yellow highlight)
                      // Note: activeTote may already be null from _handleSnap, but re-clear for safety
                      if (activeTote != null) {
                        activeTote = null;
                      }
                      dragStage = 0; // Reset drag stage
                    });
                    // Rebuild geometry to ensure clean visual state
                    _buildRackGeometry();
                  }
                });
              } else {
                setState(() { 
                  _isDragging = false;
                  dragStage = 0; 
                  ghostBox = null; 
                });
                _buildRackGeometry();
              }
            },
            onTapDown: _handleTapDown,
            child: CustomPaint(
              size: Size.infinite,
              painter: SceneRenderer(
                lumber: lumber,
                totes: _visibleTotes,
                activeTote: activeTote,
                ghostBox: ghostBox,
                rotateX: swingX,
                rotateY: swingY,
                isIso: isIso,
                zoom: zoom,
                pan: pan,
                floorTexture: state.floorTexture,
                showInteractiveEmojis: state.showInteractiveEmojis,
                gridRows: state.gridRows,
                gridCols: state.gridCols,
                showRunway: activeTote != null, // Only show runway when dragging a tote
                materialSystem: state.materialSystem,
                faceDisplayMode: isIso ? state.faceDisplayModeIso : state.faceDisplayModeFront,
                getQrDataForTote: (id) {
                  if (id == null) return null;
                  try {
                    final t = state.allTotes.firstWhere((x) => x.id == id);
                    return QRGeneratorWidget.buildQrDataForTote(t, state);
                  } catch (_) { return null; }
                },
                getContentsForTote: (id) {
                  if (id == null) return null;
                  try {
                    final t = state.allTotes.firstWhere((x) => x.id == id);
                    if (t.bullets.isNotEmpty) return t.bullets.join('\n');
                    if (t.contents.isNotEmpty) return t.contents;
                    return null;
                  } catch (_) { return null; }
                },
                textScrollOffset: _textScrollController.value,
              ),
              // EVOLVING COMPOSITE ID: Labels with visual hierarchy (A large, 3-4 suffix)
              // Labels are ACTIVE/VISIBLE when eye toggle is ON, or during camera transitions
              // RESTORED: Always create painter - it internally handles visibility via globalShow
              foregroundPainter: LabelsOverlayPainter(
                    totes: _visibleTotes,
                    activeTote: activeTote,
                    animValue: _cometController.isAnimating ? _cometController.value : (_cameraController.isAnimating ? _cameraController.value : 0),
                    globalShow: state.showLabels || state.isSelectToteMode || _cometController.isAnimating || _cameraController.isAnimating,
                    viewMat: isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix(),
                    zoom: zoom,
                    center: Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy),
                    themeColor: state.accentColor,
                    slotStates: _slotStates,
                    slotHistory: _slotHistory,
                    inventoryState: state,
                    isIso: isIso,
                  ),
            ),
          ),
          
          // PHOTON VFX: Spark overlay (above 3D, below UI)
          PhotonOverlay(
            controller: _photonController,
            sparkColor: state.sparkColor,
            glowColor: state.glowColor,
          ),
          
          // COMBINE: Merge icon on left when dragging or waiting for second tote
          if ((dragStage >= 2 && activeTote != null) || _mergeMode == 1)
            Positioned(
              left: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 64,
                    height: 80,
                    decoration: BoxDecoration(
                      color: (_mergeMode == 1 ? Colors.orange : Colors.grey).withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _mergeMode == 1 ? Colors.orange : state.accentColor,
                        width: _mergeMode == 1 ? 3 : 1,
                      ),
                    ),
                    child: Icon(
                      Icons.merge,
                      size: 40,
                      color: _mergeMode == 1 ? Colors.orange : state.accentColor,
                    ),
                  ),
                ),
              ),
            ),
          
          Positioned(
            top: 50, left: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildModernButton(icon: isIso ? Icons.view_in_ar : Icons.grid_view, label: isIso ? context.l10n.canvasView3dIso : context.l10n.canvasViewFront2d, onPressed: _toggleView),
                const SizedBox(height: 10),
                _buildModernButton(
                  icon: _iconForFaceMode(isIso ? state.faceDisplayModeIso : state.faceDisplayModeFront),
                  label: _faceModeLabel(isIso ? state.faceDisplayModeIso : state.faceDisplayModeFront),
                  onPressed: () {
                    if (isIso) state.cycleFaceDisplayModeIso();
                    else state.cycleFaceDisplayModeFront();
                  },
                ),
                const SizedBox(height: 10),
                _buildModernButton(icon: Icons.inventory, label: context.l10n.canvasDatabaseBtn, onPressed: _showInventorySheet),
                const SizedBox(height: 10),
                _buildModernButton(icon: Icons.settings, label: context.l10n.canvasSettingsBtn, onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                  if (mounted) _buildRackGeometry(); // Refresh labels when returning from settings
                }),
                const SizedBox(height: 10),
                _buildQRButton(state),
              ],
            ),
          ),
          
          // NAV UPDATE: CYCLE SELECTORS (Left/Right/Up/Down) — browse totes only
          // HIDDEN during AI Organizer mode to prevent conflicting navigation
          // Shows when a tote is selected
          if (!_showAiOrganizer && activeTote != null)
            Positioned(
              top: 50, left: 0, right: 0,
              child: Column(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_circle_up_outlined, color: state.accentColor, size: 44),
                    onPressed: () => _instantNavTote(0, -1),
                    tooltip: context.l10n.canvasPrevRow,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_circle_left_outlined, color: state.accentColor, size: 44),
                        onPressed: () => _instantNavTote(-1, 0),
                        tooltip: context.l10n.canvasPrevCol,
                      ),
                      const SizedBox(width: 60),
                      IconButton(
                        icon: Icon(Icons.arrow_circle_right_outlined, color: state.accentColor, size: 44),
                        onPressed: () => _instantNavTote(1, 0),
                        tooltip: context.l10n.canvasNextCol,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  IconButton(
                    icon: Icon(Icons.arrow_circle_down_outlined, color: state.accentColor, size: 44),
                    onPressed: () => _instantNavTote(0, 1),
                    tooltip: context.l10n.canvasNextRow,
                  ),
                ],
              ),
            ),
          // SELECT-ALL: Single icon to select all totes for QR/color en masse. Tap = select, long-press = deselect.
          // Positioned 1.5× diameter (84px) above eye to avoid collision with unfold_more (ScrollPreview) icon.
          if (totes.any((b) => !b.isOrphaned && !b.isGhost && b.id != null))
            Positioned(
              bottom: 249 + bottomPad, right: 20,
              child: Material(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedRackToteIds = totes.where((b) => !b.isOrphaned && !b.isGhost && b.id != null).map((b) => b.id!).toSet();
                    });
                    _showSelectionSnackbarOnce(state, context.l10n.canvasSelectedForQr(_selectedRackToteIds.length));
                  },
                  onLongPress: () {
                    setState(() => _selectedRackToteIds = {});
                    _showSelectionSnackbarOnce(state, context.l10n.canvasSelectionCleared, backgroundColor: Colors.grey[700]);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    child: Icon(Icons.select_all, color: state.accentColor, size: 32),
                  ),
                ),
              ),
            ),
          // HISTORY: Moved into ScrollPreview (unfold_more) frame — only visible when that menu is open
          // POLISH V2: Eye Button (Label Toggle) - Above Camera FAB
          Positioned(
            bottom: 120 + bottomPad, right: 20,
            child: FloatingActionButton(
              backgroundColor: state.showLabels ? state.accentColor : Colors.grey[800],
              onPressed: () {
                state.toggleLabels();
                if (state.showLabels) {
                  if (activeTote != null) _cometController.forward(from: 0); // Trigger visual animation
                  // ZOOM-TO-LABELS: Smooth animate to shelf center, zoom for readable labels
                  WidgetsBinding.instance.addPostFrameCallback((_) => _animateZoomToLabels());
                }
              },
              child: Icon(
                state.showLabels ? Icons.visibility : Icons.visibility_off,
                color: Colors.white,
              ),
            ),
          ),
          
          // GEMINI FLASH PREVIEW: Scroll icon button for AI preview peek
          Positioned(
            bottom: 190 + bottomPad, right: 20,
            child: ScrollPreviewButton(
              accentColor: state.accentColor,
              size: 52,
              previewContent: _buildGeminiPreviewContent(state),
            ),
          ),
          
          // SATURN RINGS: Comet trail overlay during swap animation
          if (_isSwapAnimating && _toteTrailHistory.isNotEmpty)
            CustomPaint(
              painter: MultiCometTrailPainter(
                histories: _toteTrailHistory,
                colors: {
                  for (var id in _toteTrailHistory.keys)
                    id: state.accentColor,
                },
                maxWidth: 10,
              ),
              size: Size.infinite,
            ),
          
          // AI ORGANIZER: Star icon button (moved up to avoid overlap with 4 contextual icons)
          Positioned(
            bottom: 100 + bottomPad,
            left: 20,
            child: FloatingActionButton(
              heroTag: 'ai_organizer',
              backgroundColor: const Color(0xFFFFD700), // Gold star
              onPressed: _showAiOrganizerMenu,
              child: const Icon(Icons.auto_awesome, color: Colors.black, size: 28),
            ),
          ),
          
          // ============================================================
          // EMPTY SLOT SELECTION UI: Plus button + Control panel
          // Plus button follows latest selection, controls appear when active
          // ============================================================
          if (state.selectedEmptySlots.isNotEmpty)
            Builder(builder: (context) {
              // Use the LAST selected empty slot for [+] button placement
              final lastSlot = state.getLastSelectedEmptySlot()!;
              final selectedRow = lastSlot['row']!;
              final selectedCol = lastSlot['col']!;

              // 1. Calculate the exact 3D center of the selected slot
              double inch = 25.4;
              double slotWidth = 20 * inch + 1.5 * inch; // Width + Strut
              double shelfHeight = 18.0 * inch;

              // X = Col * Width + Half Width (to center it)
              // Y = Row * Height + Half Height + Base Offset (100)
              v.Vector3 slotCenter3D = v.Vector3(
                (selectedCol * slotWidth) + (slotWidth / 2),
                (selectedRow * shelfHeight) + 100 + (shelfHeight / 2),
                0 // Z = 0 (Rack Face)
              );

              // 2. Project 3D -> 2D Screen Coordinates
              Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
              Offset center = Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy);
              Offset screenPos = Projection3D.project(slotCenter3D, viewMat, zoom, center);

              // 3. Render Plus Button (follows latest selection)
              return Stack(
                children: [
                  // Plus button at latest selection
                  Positioned(
                    left: screenPos.dx - 28, // Center 56px FAB
                    top: screenPos.dy - 28,
                    child: FloatingActionButton(
                      heroTag: 'add_tote_single',
                      mini: true,
                      backgroundColor: Colors.cyanAccent,
                      onPressed: () async {
                        final lastSlot = state.getLastSelectedEmptySlot()!;
                        final r = lastSlot['row']!;
                        final c = lastSlot['col']!;
                        
                        // MASTER PROMPT: Interaction Reset
                        state.clearSelection(); 
                        
                        await state.addNewToteAt(r, c);
                        _buildRackGeometry();
                        
                        // Focus on the new tote
                        final newTote = state.allTotes.lastOrNull;
                        if (newTote != null) {
                          _focusTote(newTote.id, isDbOpen: false);
                        }
                      },
                      child: const Icon(Icons.add, color: Colors.black),
                    ),
                  ),
                  
                  // Control Panel (appears when multiple slots selected OR single slot active)
                  Positioned(
                    bottom: 20 + bottomPad,
                    right: 20,
                    child: Card(
                      color: Colors.black87,
                      elevation: 8,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Selection count
                            Text(
                              context.l10n.canvasSlotsSelected(state.selectedEmptySlots.length),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            
                            // Action buttons
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Add to all selected
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    // MASTER PROMPT: Interaction Reset
                                    // Note: addNewTotesToAllSelected() already handles clearing selection internally
                                    await state.addNewTotesToAllSelected();
                                    _buildRackGeometry();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.add_circle_outline, size: 18),
                                  label: Text(context.l10n.canvasAddAll(state.selectedEmptySlots.length)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: state.accentColor,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                
                                // Deselect all
                                OutlinedButton.icon(
                                  onPressed: () {
                                    state.clearEmptySlotSelection();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.clear, size: 18),
                                  label: Text(context.l10n.canvasDeselect),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white70,
                                    side: const BorderSide(color: Colors.white54),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          
          // ============================================================
          // PATCH 5: CLOSE-UP MENU - Tote-specific album & manual edit
          // Only shows when a specific tote is selected
          // ============================================================
          if (activeTote != null && activeTote!.isSelected)
            Positioned(
              bottom: 20 + bottomPad,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // 1. PHOTO ALBUM (Tote Specific)
                  FloatingActionButton(
                    heroTag: 'canister',
                    backgroundColor: const Color(0xFF111111),
                    onPressed: _showFilmCanisterWheel,
                    child: const Icon(Icons.collections, color: Colors.cyanAccent),
                  ),
                  
                  // 2. CAMERA (New Picture). Long-press: import from gallery.
                  GestureDetector(
                    onLongPress: _importFromGallery,
                    child: FloatingActionButton(
                      heroTag: 'cam',
                      tooltip: context.l10n.canvasPhotoFabTooltip,
                      backgroundColor: const Color(0xFF111111),
                      onPressed: _handleCameraAction,
                      child: Icon(Icons.camera_alt, color: state.accentColor),
                    ),
                  ),
                  
                  // 3. MANUAL EMOJI / EDIT (Offline Feature)
                  FloatingActionButton(
                    heroTag: 'edit',
                    backgroundColor: const Color(0xFF111111),
                    onPressed: () => _showManualEditDialog(activeTote!),
                    child: const Icon(Icons.edit, color: Colors.amber),
                  ),
                  // 4. COLOR (Per-tote or batch when select-all active)
                  FloatingActionButton(
                    heroTag: 'color',
                    backgroundColor: _selectedRackToteIds.isNotEmpty ? state.accentColor.withOpacity(0.3) : const Color(0xFF111111),
                    onPressed: () {
                      if (_selectedRackToteIds.isNotEmpty) {
                        final first = state.allTotes.cast<Tote?>().firstWhere((t) => t?.id == _selectedRackToteIds.first, orElse: () => null);
                        if (first != null) setState(() => _canvasColorFlyoutTote = first);
                      } else {
                        final match = state.allTotes.where((t) => t.id == activeTote!.id).toList();
                        if (match.isNotEmpty) setState(() => _canvasColorFlyoutTote = match.first);
                      }
                    },
                    child: const Icon(Icons.format_paint, color: Colors.deepPurpleAccent),
                  ),
                  // 5. EXPORT MULTI-PAGE QR BOOK (when totes selected)
                  if (_selectedRackToteIds.isNotEmpty)
                    FloatingActionButton(
                      heroTag: 'qr_book',
                      backgroundColor: const Color(0xFF111111),
                      onPressed: () => _showExportMultiPageQrBookDialog(state),
                      tooltip: context.l10n.canvasQrBookTooltip,
                      child: const Icon(Icons.layers, color: Color(0xFF00FF41)),
                    ),
                ],
              ),
            ),
          
          // Camera FAB: DISABLED when no tote selected (selection guard)
          if (activeTote == null || !activeTote!.isSelected)
            Positioned(
              bottom: 30 + bottomPad,
              right: 20,
              child: GestureDetector(
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.l10n.canvasSelectToteCamera), backgroundColor: Colors.orange),
                ),
                child: FloatingActionButton.large(
                  heroTag: 'camera_solo',
                  onPressed: null, // Disabled when no tote selected
                  backgroundColor: Colors.grey[800]!,
                  child: Icon(Icons.camera_alt, color: Colors.grey[600], size: 40),
                ),
              ),
            ),
          
          if (activeTote != null && activeTote!.isSelected && activeTote!.photoPath != null) _buildMagnifyingLens(),
          
          // EXECUTIVE: Swap Toast (Top-Right)
          if (_swapController.isAnimating && _swapMessage != null)
            AnimatedBuilder(
              animation: _swapController,
              builder: (ctx, _) {
                // Different styling for SWAP vs DOCK
                final isSwap = _swapIsSwap;
                final borderColor = isSwap ? const Color(0xFFFFD700) : state.accentColor; // Gold for swap
                final iconColor = isSwap ? const Color(0xFFFFD700) : state.accentColor;
                final icon = isSwap ? Icons.swap_horiz : Icons.login;
                
                return Positioned(
                  top: 60, right: 20,
                  child: FadeTransition(
                    opacity: Tween(begin: 1.0, end: 0.0).animate(
                      CurvedAnimation(parent: _swapController, curve: const Interval(0.6, 1.0))
                    ),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1.0, 0), // Slide in from right
                        end: Offset.zero,
                      ).animate(CurvedAnimation(parent: _swapController, curve: const Interval(0.0, 0.2, curve: Curves.easeOut))),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.95),
                          border: Border.all(color: borderColor, width: isSwap ? 2 : 1),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: borderColor.withOpacity(0.3),
                              blurRadius: isSwap ? 12 : 6,
                              spreadRadius: isSwap ? 2 : 0,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: iconColor, size: isSwap ? 20 : 16),
                            const SizedBox(width: 10),
                            Text(
                              _swapMessage!, 
                              style: TextStyle(
                                color: Colors.white, 
                                fontWeight: FontWeight.bold, 
                                fontSize: isSwap ? 14 : 12,
                              ),
                            ),
                            if (isSwap) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD700).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  l10nNow.canvasSwapBadge,
                                  style: const TextStyle(
                                    color: Color(0xFFFFD700),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          
          // PER-TOTE COLOR FLYOUT (when tote selected on canvas; batch when multi-select)
          if (_canvasColorFlyoutTote != null)
            ToteColorFlyout(
              tote: state.allTotes.firstWhere((x) => x.id == _canvasColorFlyoutTote!.id, orElse: () => _canvasColorFlyoutTote!),
              state: state,
              batchToteIds: _selectedRackToteIds.isNotEmpty ? _selectedRackToteIds.toList() : null,
              onColorsChanged: (body, lid) async {
                final idsToUpdate = _selectedRackToteIds.isNotEmpty
                    ? _selectedRackToteIds.toList()
                    : (_canvasColorFlyoutTote != null ? [_canvasColorFlyoutTote!.id] : <String>[]);
                if (idsToUpdate.isEmpty) return;
                for (final id in idsToUpdate) {
                  final match = state.allTotes.where((x) => x.id == id).toList();
                  if (match.isEmpty) continue;
                  final updated = match.first.copyWith(bodyColor: body, lidColor: lid);
                  await state.updateTote(updated);
                }
                setState(() {
                  _canvasColorFlyoutTote = _canvasColorFlyoutTote!.copyWith(bodyColor: body, lidColor: lid);
                });
                _buildRackGeometry();
              },
              onDismiss: () => setState(() => _canvasColorFlyoutTote = null),
            ),
          
          // THE COMET OVERLAY (Screenspace Centered)
          if (_cometController.isAnimating && activeTote != null && _cometLetter != null && _cometContrastColor != null)
            AnimatedBuilder(
              animation: _cometController,
              builder: (ctx, _) => CustomPaint(
                size: Size.infinite,
                painter: CometOverlayPainter(
                  tote: activeTote!,
                  animValue: _cometController.value,
                  viewMat: isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix(),
                  center: Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy),
                  zoom: zoom,
                  letter: _cometLetter!,
                  contrastColor: _cometContrastColor!,
                  isDbOpen: _isDbOpen,
                ),
              ),
            ),
          
          // AI ORGANIZER OVERLAY (Full screen cinematic preview mode)
          if (_showAiOrganizer)
            AiOrganizerOverlay(
              steps: _aiSteps,
              inventoryState: state,
              viewMatrix: isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix(),
              zoom: zoom,
              screenCenter: Offset(MediaQuery.of(context).size.width / 2 + pan.dx, MediaQuery.of(context).size.height / 2 + pan.dy),
              accentColor: state.accentColor,
              onCameraUpdate: (center, targetZoom) {
                // CAMERA AUTO-PILOT: Animate to center between totes
                _animateCameraTo(center, targetZoom);
              },
              onExecuteStep: (step, meta) {
                // Apply single step to database (awaited by the overlay so
                // the 3D proxies hand over to the real totes seamlessly)
                return _applyOrganizationSteps([step], showToast: true);
              },
              onUndoStep: _undoOrganizationStep,
              onHiddenTotesChanged: (ids) => setState(() => _organizerHiddenIds = ids),
              onComplete: (appliedSteps) {
                setState(() {
                  _showAiOrganizer = false;
                  _organizerHiddenIds = {};
                });
                _organizerUndo.clear();
                _organizerSlotUndo.clear();
                // Steps already applied per-step via onExecuteStep
                _buildRackGeometry();
              },
              onCancel: () {
                setState(() {
                  _showAiOrganizer = false;
                  _organizerHiddenIds = {};
                });
                _organizerUndo.clear();
                _organizerSlotUndo.clear();
                _buildRackGeometry();
              },
            ),

          if (_showGuestTipBulb && !_showFirstRunTutorial)
            GuestModeTip(
              expanded: _guestTipExpanded,
              showMore: _guestTipMore,
              onBulbTap: () => setState(() => _guestTipExpanded = true),
              onFillTestData: _fillGuestTestData,
              onMore: () => setState(() => _guestTipMore = !_guestTipMore),
              onDismiss: _dismissGuestTip,
            ),
        ],
      );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTutorialOverlay(state);
    });
    return Scaffold(
      backgroundColor: Colors.black,
      body: body,
    );
  }
  
  bool _guestAiBlocked() {
    return GuestDemo.aiBlockedFor(Provider.of<AuthService>(context, listen: false));
  }

  void _noteGuestTipClick() {
    if (kHomeBuild) return; // no "guest demo" nagging in the personal build
    if (_guestTipDismissed || _showFirstRunTutorial || _showGuestTipBulb) return;
    final auth = Provider.of<AuthService>(context, listen: false);
    if (!auth.isGuestSession) return;
    _guestTipClicks++;
    if (_guestTipClicks >= 3) {
      setState(() => _showGuestTipBulb = true);
    }
  }

  void _showGuestAiBlockedDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF121A24),
        title: Text(context.l10n.canvasGuestWandTitle, style: const TextStyle(color: Color(0xFFFFD700))),
        content: Text(GuestDemo.aiBlocked, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.commonOk)),
        ],
      ),
    );
  }

  Future<void> _dismissGuestTip() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kGuestTipDismissed, true);
    if (!mounted) return;
    setState(() {
      _guestTipDismissed = true;
      _showGuestTipBulb = false;
      _guestTipExpanded = false;
    });
  }

  Future<void> _fillGuestTestData() async {
    final state = Provider.of<InventoryState>(context, listen: false);
    // Fake bins go in the separate Test Rack project, never the real rack.
    final count = await TestRack.openAndFill(Provider.of<ProjectManager>(context, listen: false), state);
    if (!mounted) return;
    _buildRackGeometry();
    if (!mounted) return;
    setState(() {
      _guestTipExpanded = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? l10nNow.canvasTestDataAdded(count)
              : l10nNow.canvasTestDataNone,
          style: const TextStyle(color: Colors.black),
        ),
        backgroundColor: const Color(0xFFFFD54F),
      ),
    );
  }

  /// AI ORGANIZER: Show menu to start organization preview
  void _showAiOrganizerMenu() {
    // Home edition: sorting runs offline, so it is never gated.
    if (!kHomeBuild && _guestAiBlocked()) {
      _showGuestAiBlockedDialog();
      return;
    }
    final state = Provider.of<InventoryState>(context, listen: false);
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: state.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: const Color(0xFFFFD700).withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            
            // Title
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFFFD700), size: 32),
                const SizedBox(width: 12),
                Text(
                  context.l10n.canvasOrganizerTitle,
                  style: TextStyle(
                    color: state.accentColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.canvasOrganizerSubtitle,
              style: TextStyle(color: state.textColor.withOpacity(0.6)),
            ),
            const SizedBox(height: 24),
            
            // Options
            _buildOrganizerOption(
              icon: Icons.play_arrow,
              label: context.l10n.canvasPreviewSort,
              description: context.l10n.canvasPreviewSortDesc,
              color: state.accentColor,
              onTap: () {
                Navigator.pop(ctx);
                _runAiOrganizer(preview: true);
              },
            ),
            const SizedBox(height: 12),
            _buildOrganizerOption(
              icon: Icons.flash_on,
              label: context.l10n.canvasSortAllNow,
              description: context.l10n.canvasSortAllNowDesc,
              color: Colors.orange,
              onTap: () {
                Navigator.pop(ctx);
                _runAiOrganizer(preview: false);
              },
            ),
            const SizedBox(height: 12),
            _buildOrganizerOption(
              icon: Icons.category,
              label: context.l10n.canvasRereadCategories,
              description: AiService.instance.isReady
                  ? context.l10n.canvasRereadDescAi(AiService.instance.providerLabel)
                  : context.l10n.canvasRereadDescOffline,
              color: const Color(0xFFFFD700),
              onTap: () {
                Navigator.pop(ctx);
                _runAiOrganizer(preview: true, refreshCategories: true);
              },
            ),
            const SizedBox(height: 12),
            _buildOrganizerOption(
              icon: Icons.info_outline,
              label: context.l10n.canvasExplainLogic,
              description: context.l10n.canvasExplainLogicDesc,
              color: Colors.blue,
              onTap: () {
                Navigator.pop(ctx);
                _showOrganizationExplanation();
              },
            ),
            
            SizedBox(height: MediaQuery.of(ctx).padding.bottom + 10),
          ],
        ),
      ),
    );
  }

  /// Item names already used in other bins, so the AI reuses them and search
  /// and sorting stay consistent across the whole rack.
  List<String> _inventoryVocabulary(InventoryState state, {String? excludeId}) {
    final names = <String>{};
    for (final t in state.allTotes) {
      if (t.id == excludeId) continue;
      names.addAll(t.itemQuantities.keys);
      if (names.length > 300) break;
    }
    return names.toList();
  }

  List<InstructionStep> _aiSteps = [];
  bool _isAiThinking = false;

  /// Steps shown per preview run; run again for the next batch.
  static const int _sortPreviewBatch = 6;

  Future<void> _runAiOrganizer({required bool preview, bool refreshCategories = false}) async {
    // Sorting works offline: categories come from saved values, Claude when
    // connected, or the built-in keyword list. The planner is plain code.
    final state = Provider.of<InventoryState>(context, listen: false);
    setState(() { _isAiThinking = true; });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)),
            const SizedBox(width: 15),
            Expanded(
              child: Text(
                refreshCategories && AiService.instance.isReady
                    ? l10nNow.canvasRereadingBusy(AiService.instance.providerLabel)
                    : l10nNow.canvasGroupingBusy,
                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFFFD700),
        duration: const Duration(seconds: 30),
      ),
    );

    try {
      // Merges only in the animated preview (confirm per step, undo);
      // SORT ALL NOW stays move/swap only and never removes a bin.
      final suggestion = await SortService().suggest(state, refreshCategories: refreshCategories, includeMerges: preview);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() { _isAiThinking = false; });

      if (suggestion.steps.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(suggestion.summary), duration: const Duration(seconds: 5)),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(preview && suggestion.steps.length > _sortPreviewBatch
              ? l10nNow.canvasPreviewBatchNote(suggestion.summary, _sortPreviewBatch)
              : suggestion.summary),
          duration: const Duration(seconds: 6),
        ),
      );

      if (preview) {
        _aiSteps = suggestion.steps.take(_sortPreviewBatch).toList();
        setState(() { _showAiOrganizer = true; });
      } else {
        _aiSteps = suggestion.steps;
        _applyOrganizationSteps(suggestion.steps, showToast: true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() { _isAiThinking = false; });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10nNow.canvasSortFailed('$e')), backgroundColor: Colors.red, duration: const Duration(seconds: 6)),
      );
    }
  }
  
  Widget _buildOrganizerOption({
    required IconData icon,
    required String label,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color.withOpacity(0.5), size: 16),
          ],
        ),
      ),
    );
  }
  
  /// Generate sample organization steps (in production, call Gemini API)
  List<InstructionStep> _generateSampleInstructionSteps() {
    final state = Provider.of<InventoryState>(context, listen: false);
    final steps = <InstructionStep>[];
    final inch = 25.4;
    
    // Generate sample steps based on current totes
    if (totes.length >= 2) {
      final tote1 = totes[0];
      final tote2 = totes.length > 4 ? totes[4] : totes[1];
      
      // Step 1: Swap two totes
      steps.add(InstructionStep(
        id: 'step_1_${DateTime.now().millisecondsSinceEpoch}',
        actionType: ActionType.swap,
        sourceId: tote1.id ?? '',
        targetId: tote2.id,
        sourceLabel: 'A1',
        targetLabel: 'B2',
        description: 'Swap similar items to group by category',
        visualMetadata: VisualMetadata(
          launchPoint: tote1.position.clone(),
          landingPoint: tote2.position.clone(),
          landingAngle: 45.0,
          lidOffsetX: inch * 2,
          lidOffsetZ: inch * 3,
          lidFaceUp: true,
          randomSeed: DateTime.now().millisecondsSinceEpoch,
          bezierControlPoints: [
            v.Vector3(0, inch * 30, 0),
            v.Vector3(inch * 10, inch * 25, inch * 5),
          ],
        ),
      ));
      
      // Step 2: Move a tote
      if (totes.length > 2) {
        steps.add(InstructionStep(
          id: 'step_2_${DateTime.now().millisecondsSinceEpoch}',
          actionType: ActionType.move,
          sourceId: totes[2].id ?? '',
          targetId: null,
          sourceLabel: 'A3',
          targetLabel: 'C1',
          description: 'Move frequently accessed items to front row',
          visualMetadata: VisualMetadata(
            launchPoint: totes[2].position.clone(),
            landingPoint: totes.length > 10 ? totes[10].position.clone() : totes[0].position.clone(),
            landingAngle: 35.0,
            lidOffsetX: inch * 1.5,
            lidOffsetZ: inch * 2.5,
            lidFaceUp: true,
            randomSeed: DateTime.now().millisecondsSinceEpoch + 1,
          ),
        ));
      }
      
      // Step 3: Remove a tote (demonstrates topple)
      if (totes.length > 5) {
        steps.add(InstructionStep(
          id: 'step_3_${DateTime.now().millisecondsSinceEpoch}',
          actionType: ActionType.remove,
          sourceId: totes[5].id ?? '',
          sourceLabel: 'B3',
          targetLabel: '',
          description: 'Remove empty tote to consolidate space',
          visualMetadata: VisualMetadata(
            launchPoint: totes[5].position.clone(),
            landingPoint: v.Vector3(totes[5].position.x, 0, inch * 20), // Floor in front
            landingAngle: 55.0, // 20-80 degrees
            lidOffsetX: inch * 3,
            lidOffsetZ: inch * 4,
            lidFaceUp: false,
            randomSeed: DateTime.now().millisecondsSinceEpoch + 2,
          ),
        ));
      }
    }
    
    return steps;
  }
  
  /// Target slot of a step: explicit row/col, then the slot label, then the
  /// legacy landingPoint (older saved steps).
  (int, int)? _organizerTargetSlot(InstructionStep step) {
    if (step.targetRow != null && step.targetCol != null) return (step.targetRow!, step.targetCol!);
    final state = Provider.of<InventoryState>(context, listen: false);
    if (step.targetLabel.isNotEmpty) {
      final parsed = state.parseSlotLabel(step.targetLabel);
      if (parsed != null) return parsed;
    }
    final meta = step.visualMetadata;
    if (meta == null) return null;
    const double inch = 25.4;
    final pos = meta.landingPoint;
    final col = ((pos.x - (1.5 * inch)) / (20 * inch + 1.5 * inch)).round().clamp(0, 10);
    final row = ((pos.y - 100 - 3.5 * inch) / (18.0 * inch)).round().clamp(0, 10);
    return (row, col);
  }

  /// Snapshot every tote (and slot identity) a step can touch, for undo.
  void _snapshotForUndo(InstructionStep step, InventoryState state) {
    final ids = <String>{step.sourceId, if (step.targetId != null) step.targetId!};
    void addAt((int, int)? slot) {
      if (slot == null) return;
      for (final t in state.allTotes) {
        if (t.row == slot.$1 && t.col == slot.$2) ids.add(t.id);
      }
    }
    if (step.actionType != ActionType.remove) addAt(_organizerTargetSlot(step));
    if (step.hasDock) addAt((step.dockRow!, step.dockCol!));
    _organizerUndo[step.id] = [
      for (final t in state.allTotes)
        if (ids.contains(t.id)) InventoryState.snapshotTote(t)
    ];
    _organizerSlotUndo[step.id] = {
      for (final id in ids)
        id: _slotStates[id] == null
            ? null
            : SlotState(
                row: _slotStates[id]!.row,
                col: _slotStates[id]!.col,
                initialBoxIds: List.of(_slotStates[id]!.initialBoxIds),
                containedBoxIds: List.of(_slotStates[id]!.containedBoxIds),
              ),
    };
  }

  /// Apply organization steps to actual inventory. Never deletes a bin
  /// except the emptied donor of a merge (its contents move to the survivor).
  Future<void> _applyOrganizationSteps(List<InstructionStep> steps, {bool showToast = false}) async {
    final state = Provider.of<InventoryState>(context, listen: false);
    Tote? find(String? id) {
      if (id == null) return null;
      for (final t in state.allTotes) {
        if (t.id == id) return t;
      }
      return null;
    }

    for (final step in steps) {
      final tote = find(step.sourceId);
      if (tote == null) {
        DebugLogger().log("SORT: skipping step for missing bin ${step.sourceId}");
        continue;
      }
      _snapshotForUndo(step, state);
      if (step.actionType == ActionType.remove) {
        // Older plans could say "remove": park the bin on the floor instead.
        await state.moveToteToFloor(tote.id);
        continue;
      }
      if (step.actionType == ActionType.merge) {
        // Pour the donor (source) into the survivor (target), then dock.
        final survivor = find(step.targetId);
        if (survivor == null) continue;
        final merged = await state.mergeTotes(survivor, tote);
        if (merged == null) continue;
        _mergeSlotStatesForMerge(survivor.id, tote.id);
        if (step.hasDock && (step.dockRow != merged.row || step.dockCol != merged.col)) {
          await state.moveTote(merged, step.dockRow!, step.dockCol!);
        }
        continue;
      }
      // Swap or Move
      final slot = _organizerTargetSlot(step);
      if (slot == null) {
        DebugLogger().log("SORT: step ${step.id} has no valid target, skipped");
        continue;
      }
      final (row, col) = slot;
      await state.moveTote(tote, row, col);
    }
    
    _buildRackGeometry();
    if (mounted) setState(() {});
    
    // Top-right toast (like swap/dock) when showToast is true
    if (showToast && steps.isNotEmpty && mounted) {
      final step = steps.first;
      final msg = step.actionType == ActionType.remove
          ? l10nNow.canvasMsgRemoved
          : step.actionType == ActionType.merge
              ? l10nNow.canvasMsgMerged
              : step.actionType == ActionType.swap
                  ? l10nNow.canvasMsgSwapped
                  : l10nNow.canvasMsgMoved;
      setState(() {
        _swapMessage = msg;
        _swapIsSwap = step.actionType == ActionType.swap;
      });
      _swapController.forward(from: 0);
      SoundService().playImpact(state);
      SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
    }
  }

  /// UNDO an applied organizer step: restore the snapshot taken before it.
  Future<void> _undoOrganizationStep(InstructionStep step) async {
    final snap = _organizerUndo.remove(step.id);
    final slots = _organizerSlotUndo.remove(step.id);
    if (snap == null || !mounted) return;
    final state = Provider.of<InventoryState>(context, listen: false);
    await state.restoreTotes(snap);
    slots?.forEach((id, slotState) {
      if (slotState != null) _slotStates[id] = slotState;
    });
    _buildRackGeometry();
    if (!mounted) return;
    setState(() {
      _swapMessage = l10nNow.canvasMsgUndone;
      _swapIsSwap = false;
    });
    _swapController.forward(from: 0);
  }
  
  /// Show explanation dialog
  void _showOrganizationExplanation() {
    final state = Provider.of<InventoryState>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: state.cardColor,
        title: Row(
          children: [
            Icon(Icons.lightbulb, color: state.accentColor),
            const SizedBox(width: 12),
            Text(context.l10n.canvasHowAiTitle, style: TextStyle(color: state.textColor)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildExplanationPoint(ctx.l10n.canvasHowAi1Title, ctx.l10n.canvasHowAi1),
            _buildExplanationPoint(ctx.l10n.canvasHowAi2Title, ctx.l10n.canvasHowAi2),
            _buildExplanationPoint(ctx.l10n.canvasHowAi3Title, ctx.l10n.canvasHowAi3),
            _buildExplanationPoint(ctx.l10n.canvasHowAi4Title, ctx.l10n.canvasHowAi4),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.canvasGotItCaps, style: TextStyle(color: state.accentColor)),
          ),
        ],
      ),
    );
  }
  
  Widget _buildExplanationPoint(String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 2),
          Text(description, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
        ],
      ),
    );
  }
  
  /// CAMERA AUTO-PILOT: Animate camera to center between two points
  /// Used by AI Organizer to frame steps perfectly
  /// Smooth zoom-pan to centre [worldCenter] at [targetZoom]: zoom moves in
  /// log space, the centre glides with the same easing, and long moves pull
  /// back a little mid-way (see CameraGlide). Driven by the one persistent
  /// camera listener set up in initState.
  void _animateCameraTo(v.Vector3 worldCenter, double targetZoom) {
    final viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    final q = viewMat.transformed3(worldCenter.clone());
    final screenSize = MediaQuery.of(context).size;
    _cameraController.stop();
    // Start from where the camera is right now (mid-move included).
    if (_panAnim != null) { pan = _panAnim!.value; _panAnim = null; }
    if (_zoomAnim != null) { zoom = _zoomAnim!.value; _zoomAnim = null; }
    final glide = CameraGlide.fromPan(pan, zoom, Offset(q.x, q.y), targetZoom, screenSize.width);
    _zoomAnim = _cameraController.drive(_FnTween<double>(glide.zoomAt));
    _panAnim = _cameraController.drive(_FnTween<Offset>(glide.panAt));
    _cameraController.duration = Duration(milliseconds: glide.durationMs);
    _cameraController.forward(from: 0);
  }
  
  Widget _buildMagnifyingLens() {
    final bottomPad = MediaQuery.of(context).padding.bottom + 24;
    return Positioned(
      bottom: 150 + bottomPad, right: 20,
      child: Hero(
        tag: "lens",
        child: Container(
          width: 150, height: 150,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF00FF41), width: 4)),
          child: ClipOval(
            child: Stack(
              children: [
                Transform.scale(scale: 2.0, child: activeTote?.photoPath != null ? localFileImage(activeTote!.photoPath!, fit: BoxFit.cover, width: 150, height: 150) : const SizedBox()),
                Container(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.transparent, Colors.black.withOpacity(0.3)], stops: const [0.7, 1.0]))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Show options dialog when tote is dropped off-snap
  void _showOffSnapDialog() {
    final state = Provider.of<InventoryState>(context, listen: false);
    // CRITICAL: Capture tote ID and origin BEFORE showing dialog (activeTote may be cleared)
    final movingId = activeTote?.id;
    final savedOrigin = activeToteOrigin?.clone();
    final savedOriginalRow = _dragOriginalRow;
    final savedOriginalCol = _dragOriginalCol;
    
    if (movingId == null) {
      DebugLogger().log("OFF-SNAP DIALOG: No tote ID captured - aborting");
      ghostBox = null;
      activeTote = null;
      dragStage = 0;
      _buildRackGeometry();
      return;
    }
    
    DebugLogger().log("OFF-SNAP DIALOG: Showing for tote $movingId from ($savedOriginalRow, $savedOriginalCol)");
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(ctx.l10n.canvasOffSnapTitle, style: const TextStyle(color: Color(0xFFFFEB3B))),
        content: Text(
          ctx.l10n.canvasOffSnapBody,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          // DELETE: Remove tote permanently
          TextButton(
            onPressed: () async {
              DebugLogger().log("OFF-SNAP: DELETE button pressed for tote $movingId");
              Navigator.pop(ctx); // Close dialog first
              
              final toteIndex = state.allTotes.indexWhere((t) => t.id == movingId);
              if (toteIndex != -1) {
                await state.deleteTote(movingId!);
                DebugLogger().log("OFF-SNAP: DELETED tote $movingId successfully");
              } else {
                DebugLogger().log("OFF-SNAP: DELETE ERROR - tote $movingId not found");
              }
              
              if (!mounted) return;
              setState(() {
                ghostBox = null;
                activeTote = null;
                dragStage = 0;
                _swapMessage = l10nNow.canvasMsgDeleted;
                _swapIsSwap = false;
              });
              _swapController.forward(from: 0);
              SoundService().playImpact(state);
              SoundService().triggerVibration(state, type: HapticFeedbackType.heavy);
              _buildRackGeometry();
            },
            child: Text(ctx.l10n.canvasDeleteCaps, style: const TextStyle(color: Colors.redAccent)),
          ),
          // UNDO: Return to original position
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              // Use saved origin position for undo
              DebugLogger().log("OFF-SNAP: UNDO to origin ($savedOriginalRow, $savedOriginalCol)");
              setState(() {
                ghostBox = null;
                activeTote = null;
                dragStage = 0;
                _swapMessage = l10nNow.canvasMsgUndoShort;
                _swapIsSwap = false;
              });
              _swapController.forward(from: 0);
              _buildRackGeometry(); // Rebuilds from authoritative state (tote never moved)
            },
            child: Text(ctx.l10n.commonUndoCaps, style: const TextStyle(color: Colors.white)),
          ),
          // FLOOR: Find next available floor slot (starting from column 0)
          TextButton(
            onPressed: () async {
              const double inch = 25.4; // mm per inch
              DebugLogger().log("OFF-SNAP: FLOOR button pressed for tote $movingId");
              
              // Close dialog first to prevent UI issues
              Navigator.pop(ctx);
              
              final toteIndex = state.allTotes.indexWhere((t) => t.id == movingId);
              if (toteIndex == -1) {
                DebugLogger().log("OFF-SNAP: FLOOR ERROR - tote $movingId not found in state");
                if (!mounted) return;
                setState(() {
                  ghostBox = null;
                  activeTote = null;
                  dragStage = 0;
                  _swapMessage = l10nNow.canvasMsgToteNotFound;
                  _swapIsSwap = false;
                });
                _swapController.forward(from: 0);
                _buildRackGeometry();
                return;
              }
              
              final tote = state.allTotes[toteIndex];
              
              // Find next available floor column (start from 0)
              final slotWidth = 20 * inch + 1.5 * inch;
              final occupiedFloorSlots = <int>{};
              for (var t in state.allTotes) {
                if (t.row == -1 && t.orphanX != null && t.id != movingId) {
                  int col = ((t.orphanX! - (1.5 * inch)) / slotWidth).round();
                  if (col >= 0 && col < state.gridCols) {
                    occupiedFloorSlots.add(col);
                  }
                }
              }
              
              DebugLogger().log("OFF-SNAP: FLOOR occupied columns: $occupiedFloorSlots (tote already on floor: ${tote.row == -1})");
              
              // Find first available column starting from 0
              int? nextAvailableCol;
              for (int col = 0; col < state.gridCols; col++) {
                if (!occupiedFloorSlots.contains(col)) {
                  nextAvailableCol = col;
                  break;
                }
              }
              
              if (nextAvailableCol != null) {
                final floorX = nextAvailableCol * slotWidth + (1.5 * inch);
                final floorZ = -1000.0;
                String slotLabel = (nextAvailableCol + 1).toString().padLeft(2, '0');
                
                DebugLogger().log("OFF-SNAP: FLOOR assigning to slot $slotLabel at X=$floorX");
                
                // Check if tote is ALREADY on floor - just move, don't re-orphan
                if (tote.row == -1) {
                  await state.updateFloorTotePosition(tote.id, floorX, floorZ);
                } else {
                  await state.orphanToteWithPosition(tote, orphanX: floorX, orphanZ: floorZ);
                }
                
                if (!mounted) return;
                
                setState(() {
                  ghostBox = null;
                  activeTote = null;
                  dragStage = 0;
                  _swapMessage = l10nNow.canvasMsgFloorSlot(slotLabel);
                  _swapIsSwap = false;
                });
                _swapController.forward(from: 0);
                SoundService().playImpact(state, isFloor: true);
                SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
                _buildRackGeometry();
              } else {
                // No available floor slots - return to rack
                DebugLogger().log("OFF-SNAP: FLOOR FULL - all ${state.gridCols} columns occupied");
                if (!mounted) return;
                setState(() {
                  ghostBox = null;
                  activeTote = null;
                  dragStage = 0;
                  _swapMessage = l10nNow.canvasMsgFloorFull;
                  _swapIsSwap = false;
                });
                _swapController.forward(from: 0);
                _buildRackGeometry();
              }
            },
            child: Text(ctx.l10n.canvasFloorCaps, style: const TextStyle(color: Color(0xFF00FFFF))),
          ),
        ],
      ),
    );
  }

  void _viewFullPhoto() {
    if (activeTote?.photoPath == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(20), child: localFileImage(activeTote!.photoPath!, fit: BoxFit.contain)),
            Positioned(top: 10, right: 10, child: IconButton(icon: const Icon(Icons.close, color: Colors.white, size: 30), onPressed: () => Navigator.pop(ctx))),
          ],
        ),
      ),
    );
  }

  void _showAddBulletDialog(BuildContext context, Tote tote, VoidCallback onSave) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(ctx.l10n.canvasAddTagTitle, style: const TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: TextField(controller: controller, autofocus: true, style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: ctx.l10n.canvasAddTagHint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.canvasCancelCaps, style: const TextStyle(color: Colors.white24))),
          TextButton(onPressed: () { if (controller.text.isNotEmpty) { tote.bullets.add(controller.text); onSave(); } Navigator.pop(ctx); }, child: Text(ctx.l10n.canvasAddCaps, style: const TextStyle(color: Color(0xFF00FF41)))),
        ],
      ),
    );
  }

  /// Export selected totes as multi-page PDF (each page = QR + storage location label)
  Future<void> _showExportMultiPageQrBookDialog(InventoryState state) async {
    final toteIds = _selectedRackToteIds.toList();
    if (toteIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasSelectTotesCaret)));
      return;
    }
    final totesToExport = state.allTotes.where((t) => toteIds.contains(t.id)).toList()
      ..sort((a, b) {
        if (a.row < 0 && b.row >= 0) return 1;
        if (a.row >= 0 && b.row < 0) return -1;
        if (a.row != b.row) return a.row.compareTo(b.row);
        return a.col.compareTo(b.col);
      });
    if (totesToExport.isEmpty) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasGeneratingPdf)));
    try {
      final pdf = pw.Document();
      int pageCount = 0;
      for (final t in totesToExport) {
        final qrData = QRGeneratorWidget.buildQrDataForTote(t, state);
        final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
        if (qrValidationResult.status != QrValidationStatus.valid) continue;
        final qrCode = qrValidationResult.qrCode!;
        final painter = QrPainter.withQr(qr: qrCode, gapless: true);
        final picData = await painter.toImageData(200);
        if (picData == null) continue;
        final bytes = picData.buffer.asUint8List();
        final locationLabel = t.row < 0
            ? l10nNow.canvasFloorCoords(t.orphanX?.toStringAsFixed(0) ?? '?', t.orphanZ?.toStringAsFixed(0) ?? '?')
            : state.formatLocationDisplay(t.row, t.col);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (pw.Context ctx) {
              return pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text("${state.getDisplayName(t)} — $locationLabel", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 20),
                  pw.Center(child: pw.Image(pw.MemoryImage(bytes), width: 180, height: 180)),
                ],
              );
            },
          ),
        );
        pageCount++;
      }
      if (pageCount == 0) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasNoValidQrExport)));
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/DigitalTwin_QR_Book.pdf');
      await file.writeAsBytes(await pdf.save());
      if (mounted) {
        await Share.shareXFiles([XFile(file.path)], text: l10nNow.canvasShareQrBook);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportedPages(pageCount))));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportError('$e'))));
    }
  }

  /// PATCH 5: TOTE-SPECIFIC Film Canister - Only shows images for selected tote
  void _showFilmCanisterWheel() {
    if (activeTote == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10nNow.canvasSelectToteFirstBang), backgroundColor: Colors.redAccent),
      );
      return;
    }
    
    final state = Provider.of<InventoryState>(context, listen: false);
    
    // Gather photos from all boxes combined with this one (same slot or chain)
    List<String> photoPaths = state.getCombinedPhotos(activeTote!.id!);
    
    // Check if tote has no photos
    final idx = state.allTotes.indexWhere((t) => t.id == activeTote!.id);
    final toteData = idx >= 0 ? state.allTotes[idx] : null;
    final labelForTote = toteData != null ? state.getDisplayName(toteData) : activeTote!.displayAlias;
    if (photoPaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10nNow.canvasCanisterEmpty(labelForTote)),
          backgroundColor: Colors.orange,
          action: SnackBarAction(
            label: l10nNow.canvasCameraCaps,
            textColor: Colors.white,
            onPressed: () => _handleCameraAction(addToGalleryOnly: false),
          ),
        ),
      );
      return;
    }
    
    showCylindricalAlbumWheel(
      context,
      imagePaths: photoPaths,
      onImageSelected: (path) async {
        // Update this tote's main image (Set as front)
        await state.addTotePhoto(activeTote!.id!, path, setAsPrimary: true);
        
        setState(() {
          activeTote!.photoPath = path;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10nNow.canvasFrontPhotoUpdated(labelForTote))),
        );
      },
      onAddPhoto: () {
        if (photoPaths.length >= kMaxPhotosPerTote) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10nNow.canvasPhotoLimit(kMaxPhotosPerTote)),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }
        _handleCameraAction(addToGalleryOnly: true);
      },
      accentColor: state.accentColor,
    );
  }
  
  /// Contents field with mic suffix (like database description edit)
  Widget _buildContentsFieldWithMic(TextEditingController controller, InventoryState state, void Function(void Function()) setDialogState) {
    bool contentsMicListening = false;
    return StatefulBuilder(
      builder: (context, setFieldState) => TextField(
        controller: controller,
        style: TextStyle(color: state.textColor),
        maxLines: 2,
        decoration: InputDecoration(
          labelText: context.l10n.canvasContentsLabel,
          labelStyle: TextStyle(color: state.textColor.withOpacity(0.7)),
          prefixIcon: Icon(Icons.inventory_2, color: state.accentColor),
          suffixIcon: IconButton(
            icon: Icon(contentsMicListening ? Icons.mic : Icons.mic_none, color: contentsMicListening ? state.accentColor : Colors.white54),
            onPressed: contentsMicListening ? null : () async {
              final available = await _editSpeech.initialize(onError: (e) => DebugLogger().log("VOICE: $e"), onStatus: (s) { if (s == 'done' || s == 'notListening') setFieldState(() => contentsMicListening = false); });
              if (!available) return;
              setFieldState(() => contentsMicListening = true);
              await _editSpeech.listen(
                onResult: (r) {
                  if (r.finalResult && r.recognizedWords.isNotEmpty) {
                    controller.text = controller.text.isEmpty ? r.recognizedWords : '${controller.text} ${r.recognizedWords}';
                    setFieldState(() {});
                  }
                },
                listenFor: const Duration(seconds: 10),
              );
            },
            tooltip: context.l10n.canvasVoiceInput,
          ),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor.withOpacity(0.3))),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor)),
        ),
      ),
    );
  }

  /// Add-item sub-dialog for Edit Tote, with optional voice input
  void _showEditToteAddItemDialog(BuildContext ctx, InventoryState state, Tote toteData, void Function(void Function()) setDialogState) {
    final itemController = TextEditingController();
    bool micListening = false;
    showDialog(
      context: ctx,
      builder: (c) => StatefulBuilder(
        builder: (context, setAddState) => AlertDialog(
          backgroundColor: state.cardColor,
          title: Text(context.l10n.canvasNewItem),
          content: TextField(
            controller: itemController,
            autofocus: true,
            style: TextStyle(color: state.textColor),
            decoration: InputDecoration(
              hintText: context.l10n.canvasNameHint,
              hintStyle: TextStyle(color: state.textColor.withOpacity(0.5)),
              suffixIcon: IconButton(
                icon: Icon(micListening ? Icons.mic : Icons.mic_none, color: micListening ? state.accentColor : Colors.white54),
                onPressed: micListening ? null : () async {
                  final available = await _editSpeech.initialize(onError: (e) => DebugLogger().log("VOICE: $e"), onStatus: (s) { if (s == 'done' || s == 'notListening') setAddState(() => micListening = false); });
                  if (!available) return;
                  setAddState(() => micListening = true);
                  await _editSpeech.listen(
                    onResult: (r) {
                      if (r.finalResult && r.recognizedWords.isNotEmpty) {
                        itemController.text = itemController.text.isEmpty ? r.recognizedWords : '${itemController.text} ${r.recognizedWords}';
                        setAddState(() {});
                      }
                    },
                    listenFor: const Duration(seconds: 10),
                  );
                },
                tooltip: context.l10n.canvasVoiceInput,
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () { _editSpeech.stop(); Navigator.pop(c); }, child: Text(context.l10n.commonCancel, style: TextStyle(color: state.textColor.withOpacity(0.5)))),
            TextButton(
              onPressed: () {
                _editSpeech.stop();
                if (itemController.text.isNotEmpty) {
                  String input = itemController.text.trim();
                  String name = input;
                  String qty = "1";
                  final match = RegExp(r'^([~]?\d+)\s+(.+)$').firstMatch(input);
                  if (match != null) { qty = match.group(1)!; name = match.group(2)!; }
                  setDialogState(() { toteData.itemQuantities[name] = qty; });
                }
                Navigator.pop(c);
              },
              child: Text(context.l10n.commonAdd, style: TextStyle(color: state.accentColor)),
            ),
          ],
        ),
      ),
    ).then((_) => _editSpeech.stop());
  }

  /// MANUAL EDIT DIALOG: Edit tote contents, emojis, and alias manually
  void _showManualEditDialog(Box3D tote) {
    final state = Provider.of<InventoryState>(context, listen: false);
    final toteData = state.allTotes.firstWhere(
      (t) => t.id == tote.id,
      orElse: () => state.allTotes.first,
    );
    
    final contentsController = TextEditingController(text: toteData.contents);
    final emojisController = TextEditingController(text: toteData.emojis);
    final aliasController = TextEditingController(text: toteData.displayAlias);
    
    // QUICK EMOJI OPTIONS
    final List<String> quickEmojis = ["📦", "👕", "👟", "🛠️", "⚡", "🔋", "🧂", "🔨", "🔩", "✂️"];
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: state.cardColor,
          title: Row(
            children: [
              const Icon(Icons.edit, color: Colors.amber),
              const SizedBox(width: 12),
              Text(context.l10n.canvasEditTote, style: TextStyle(color: state.textColor)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Alias field
                TextField(
                  controller: aliasController,
                  style: TextStyle(color: state.textColor),
                  decoration: InputDecoration(
                    labelText: context.l10n.canvasLabelAlias,
                    labelStyle: TextStyle(color: state.textColor.withOpacity(0.7)),
                    prefixIcon: Icon(Icons.label, color: state.accentColor),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor.withOpacity(0.3))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor)),
                  ),
                ),
                const SizedBox(height: 16),
                
                // Contents field with mic on the right (like database description)
                _buildContentsFieldWithMic(contentsController, state, setDialogState),
                const SizedBox(height: 16),
                
                // Emojis field with Quick Picker
                Text(context.l10n.canvasEmojisHeader, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: emojisController,
                  style: const TextStyle(fontSize: 24),
                  decoration: InputDecoration(
                    hintText: '📦👕🧥',
                    prefixIcon: const Icon(Icons.emoji_emotions, color: Colors.amber),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor.withOpacity(0.3))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: state.accentColor)),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: quickEmojis.map((e) => GestureDetector(
                    onTap: () {
                      emojisController.text += e;
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
                      child: Text(e, style: const TextStyle(fontSize: 20)),
                    ),
                  )).toList(),
                ),
                const SizedBox(height: 16),

                // INVENTORY QUANTITIES
                Text(context.l10n.canvasInventoryQuantities, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...toteData.itemQuantities.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      // Approximate (~) yellow on the left - tap to toggle exact/approx (like database)
                      GestureDetector(
                        onTap: () {
                          String v = toteData.itemQuantities[entry.key] ?? entry.value;
                          toteData.itemQuantities[entry.key] = v.startsWith('~') ? v.substring(1) : '~$v';
                          setDialogState(() {});
                        },
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: entry.value.startsWith('~') ? Colors.amber : Colors.white12,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text('~', style: TextStyle(color: entry.value.startsWith('~') ? Colors.black87 : Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(entry.key, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 60,
                        child: TextField(
                          controller: TextEditingController(text: entry.value),
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(4)),
                          onChanged: (val) {
                            toteData.itemQuantities[entry.key] = val;
                            setDialogState(() {});
                          },
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 18),
                        onPressed: () {
                          setDialogState(() {
                            toteData.itemQuantities.remove(entry.key);
                          });
                        },
                      ),
                    ],
                  ),
                )).toList(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _showEditToteAddItemDialog(context, state, toteData, setDialogState),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(context.l10n.canvasAddItemCaps, style: const TextStyle(fontSize: 10)),
                    ),
                    IconButton(
                      icon: Icon(Icons.mic, size: 20, color: state.accentColor),
                      onPressed: () => _showEditToteAddItemDialog(context, state, toteData, setDialogState),
                      tooltip: context.l10n.canvasVoiceAddItem,
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () { _editSpeech.stop(); Navigator.pop(ctx); },
              child: Text(context.l10n.canvasCancelCaps, style: TextStyle(color: state.textColor.withOpacity(0.5))),
            ),
            TextButton(
              onPressed: () async {
                _editSpeech.stop();
                // Update tote data
                toteData.displayAlias = aliasController.text;
                toteData.contents = contentsController.text;
                toteData.emojis = emojisController.text;
                
                // Re-init particles if emojis changed
                if (emojisController.text.isNotEmpty) {
                  toteData.initParticles(emojisController.text);
                }
                
                await state.saveToteChanges(toteData);
                _buildRackGeometry();
                
                Navigator.pop(ctx);
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l10nNow.canvasToteUpdated(aliasController.text)),
                    backgroundColor: state.accentColor,
                  ),
                );
              },
              child: Text(context.l10n.canvasApplyChangesCaps, style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  /// OPERATION SAFETY NET: Crash-proof camera handling with state backup & restore
  /// Long-press on the camera button: pick up to 5 existing photos of the
  /// selected bin from the phone gallery; they are copied into the project and
  /// read together as one bin.
  Future<void> _importFromGallery() async {
    final picks = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400, maxHeight: 2400, limit: 5);
    if (picks.isEmpty) return;
    await _handleCameraAction(addToGalleryOnly: false, presetPaths: picks.map((x) => x.path).toList());
  }

  Future<void> _handleCameraAction({bool addToGalleryOnly = false, List<String>? presetPaths}) async {
    final state = Provider.of<InventoryState>(context, listen: false);

    // ============================================================
    // MASTER PROMPT: Smart Spawn Logic
    // If no tote is selected, spawn a new one before capturing
    // ============================================================
    if (activeTote == null) { 
      DebugLogger().log("CAMERA_SOLO: No tote selected, spawning new Smart Tote.");
      await state.addNewTote();
      _buildRackGeometry(); // Rebuild to get the new Box3D
      
      // The new tote is selected by addNewTote(), but we need to update our local activeTote
      // _buildRackGeometry sets activeTote if a tote is selected.
    }
    
    // Promote to local non-null reference for safety
    if (activeTote == null) {
      DebugLogger().log("CAMERA ERROR: Failed to spawn/select tote for camera action");
      return;
    }
    
    final Box3D currentTote = activeTote!;
    final String? toteId = currentTote.id;
    
    if (toteId == null) {
      DebugLogger().log("SAFETY NET: Tote ID is null, aborting camera action");
      return;
    }
    
    if (addToGalleryOnly) {
      final existingPhotos = state.getCombinedPhotos(toteId);
      if (existingPhotos.length >= kMaxPhotosPerTote) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10nNow.canvasPhotoLimit(kMaxPhotosPerTote)),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
    }
    
    // ============================================================
    // SAFETY NET STEP 2: STATE BACKUP (Before any modifications)
    // Look up Tote from state (Box3D doesn't have contents/emojis)
    // ============================================================
    final toteDataIndex = state.allTotes.indexWhere((t) => t.id == toteId);
    
    // Backup from Tote model (not Box3D)
    String backupContents = '';
    String backupEmojis = '📦';
    if (toteDataIndex != -1) {
      backupContents = state.allTotes[toteDataIndex].contents;
      backupEmojis = state.allTotes[toteDataIndex].emojis;
    }
    
    // Backup from Box3D (visual state)
    final String? backupPhoto = currentTote.photoPath;
    final List<double>? backupTapeAngles = currentTote.tapeAngles != null 
        ? List<double>.from(currentTote.tapeAngles!) 
        : null;
    
    DebugLogger().log("SAFETY NET: Backup created for tote $toteId");
    
    try {
      // ============================================================
      // SAFETY NET STEP 3: SAFE CAMERA CALL (No bang on result)
      // ============================================================
      DebugLogger().log("Attempting camera capture for $toteId...");
      
      final ImagePicker picker = ImagePicker();
      // Higher quality than the store build (was 60): small print on labels and
      // parts matters for recognition. 2400 px keeps files around 0.5-1 MB.
      final XFile? photo = presetPaths != null && presetPaths.isNotEmpty
          ? XFile(presetPaths.first)
          : await picker.pickImage(
              source: ImageSource.camera,
              imageQuality: 85,
              maxWidth: 2400,
              maxHeight: 2400,
            );
      
      // NULL CHECK: User cancelled or camera unavailable
      if (photo == null) {
        DebugLogger().log("User cancelled capture or camera unavailable.");
        return; // Graceful exit, no crash
      }
      
      // Validate file exists
      final File imageFile = File(photo.path);
      if (!await imageFile.exists()) {
        throw Exception("Image file not found after capture: ${photo.path}");
      }
      
      // Save to project photos/ when project open (standardized folder)
      String photoPath = photo.path;
      final pm = Provider.of<ProjectManager>(context, listen: false);
      if (pm.hasOpenProject && pm.currentProjectDir != null) {
        final photosDir = Directory(p.join(pm.currentProjectDir!.path, 'photos'));
        if (!await photosDir.exists()) await photosDir.create(recursive: true);
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final destPath = p.join(photosDir.path, fileName);
        final saved = await imageFile.copy(destPath);
        photoPath = saved.path;
      }
      
      // Extra gallery picks: copy into the project's photos/ as well.
      final extraPaths = <String>[];
      if (presetPaths != null && presetPaths.length > 1) {
        for (var i = 1; i < presetPaths.length; i++) {
          try {
            var dest = presetPaths[i];
            if (pm.hasOpenProject && pm.currentProjectDir != null) {
              dest = p.join(pm.currentProjectDir!.path, 'photos', '${DateTime.now().millisecondsSinceEpoch}_$i.jpg');
              await File(presetPaths[i]).copy(dest);
            }
            extraPaths.add(dest);
          } catch (e) {
            DebugLogger().log("Gallery import: could not copy ${presetPaths[i]}: $e");
          }
        }
      }

      // ============================================================
      // SAFETY NET STEP 4: UPDATE VISUALS (Inside try block)
      // ============================================================
      if (!addToGalleryOnly) {
        setState(() {
          currentTote.photoPath = photoPath;
          if (currentTote.tapeAngles == null) {
            final random = Random(currentTote.position.hashCode);
            currentTote.tapeAngles = List.generate(4, (_) => (30 + random.nextInt(30)) * (random.nextBool() ? 1 : -1) * (pi / 180));
          }
        });
        await _loadToteImage(currentTote, photoPath);
      }
      
      // PRO MODE CHECK: Skip AI if offline mode
      if (!state.isProMode) {
        DebugLogger().log("PRO MODE OFF: Skipping AI Analysis");
        
        // Set default values for offline mode (safe index lookup)
        final toteIndex = state.allTotes.indexWhere((t) => t.id == toteId);
        if (toteIndex != -1) {
          final existingTote = state.allTotes[toteIndex];
          
          if (addToGalleryOnly) {
            List<String> newGallery = List.from(existingTote.photoGallery);
            if (!newGallery.contains(photoPath)) newGallery.add(photoPath);
            await state.saveToteChanges(existingTote.copyWith(photoGallery: newGallery));
          } else {
            List<String> newGallery = List.from(existingTote.photoGallery);
            if (existingTote.photoPath != null) newGallery.add(existingTote.photoPath!);
            
            await state.saveToteChanges(existingTote.copyWith(
              // Never wipe what is already recorded; only label truly empty bins.
              contents: existingTote.contents.isEmpty && existingTote.itemQuantities.isEmpty ? "Unprocessed Item" : null,
              emojis: existingTote.emojis.isEmpty ? "📦" : null,
              photoPath: photoPath,
              photoGallery: newGallery,
            ));
          }
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(addToGalleryOnly ? l10nNow.canvasPhotoAddedGallery : l10nNow.canvasPhotoSavedOffline),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return; // STOP HERE - no AI call
      }
      
      // ============================================================
      // AI READ: one typed path for Claude, Gemini or Grok (lib/services/ai)
      // ============================================================
      final ai = AiService.instance;
      final toteIndex = state.allTotes.indexWhere((t) => t.id == toteId);
      if (toteIndex == -1) {
        DebugLogger().log("WARNING: Visual tote $toteId not found in database.");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10nNow.canvasSyncError), backgroundColor: Colors.orange),
          );
        }
        return;
      }
      final existingTote = state.allTotes[toteIndex];
      final binLabel = state.getDisplayName(existingTote);

      // Keeps the photo with the bin without touching its contents.
      Future<void> savePhotoOnly() async {
        final newGallery = List<String>.from(existingTote.photoGallery);
        for (final x in extraPaths) {
          if (!newGallery.contains(x)) newGallery.add(x);
        }
        Tote updated;
        if (addToGalleryOnly) {
          if (!newGallery.contains(photoPath)) newGallery.add(photoPath);
          updated = existingTote.copyWith(photoGallery: newGallery);
        } else {
          if (existingTote.photoPath != null && existingTote.photoPath!.isNotEmpty && !newGallery.contains(existingTote.photoPath)) {
            newGallery.insert(0, existingTote.photoPath!);
          }
          updated = existingTote.copyWith(photoPath: photoPath, photoGallery: newGallery);
        }
        await state.saveToteChanges(updated);
      }

      if (!ai.isReady) {
        await savePhotoOnly();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l10nNow.canvasPhotoSavedTo(binLabel, GuestDemo.aiBlocked)),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
          ));
        }
        return;
      }

      // Adding a view: send every photo of this bin together so the model
      // merges angles instead of double counting.
      final views = <String>[photoPath, ...extraPaths];
      if (addToGalleryOnly) {
        for (final pth in [existingTote.photoPath, ...existingTote.photoGallery.reversed]) {
          if (pth != null && pth.isNotEmpty && !views.contains(pth) && views.length < 5) views.add(pth);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(l10nNow.canvasReadingBin(ai.providerLabel, binLabel, views.length)),
          duration: const Duration(seconds: 20),
        ));
      }

      BinAnalysis scan;
      try {
        scan = await ai.analyzeBin(
          views,
          binLabel: binLabel,
          knownContents: addToGalleryOnly ? existingTote.itemQuantities : const {},
          inventoryVocabulary: _inventoryVocabulary(state, excludeId: toteId),
        );
      } catch (aiError) {
        DebugLogger().log("AI read failed (photo kept): $aiError");
        await savePhotoOnly();
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          final msg = aiError is ClaudeException ? aiError.userMessage : aiError is AiUnavailable ? aiError.message : l10nNow.canvasAiReadFailed;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.orange, duration: const Duration(seconds: 6)));
        }
        return;
      }

      if (scan.isEmpty) {
        await savePhotoOnly();
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(scan.notes.isNotEmpty ? l10nNow.canvasNothingListed(scan.notes) : l10nNow.canvasNoRecognise),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
          ));
        }
        return;
      }

      // A new front photo is a fresh read of the bin; an extra view merges.
      final newQuantities = addToGalleryOnly
          ? BinAnalysis.mergeIntoQuantities(existingTote.itemQuantities, scan)
          : scan.toQuantities();
      final description = newQuantities.keys.join(", ");
      final newGallery = List<String>.from(existingTote.photoGallery);
      for (final x in extraPaths) {
        if (!newGallery.contains(x)) newGallery.add(x);
      }
      if (addToGalleryOnly) {
        if (!newGallery.contains(photoPath)) newGallery.add(photoPath);
      } else if (existingTote.photoPath != null && existingTote.photoPath!.isNotEmpty && !newGallery.contains(existingTote.photoPath)) {
        newGallery.insert(0, existingTote.photoPath!);
      }
      final emojis = addToGalleryOnly && existingTote.emojis.isNotEmpty
          ? BinAnalysis.mergeEmojis(existingTote.emojis, scan.emojis)
          : scan.emojis;

      final updatedTote = existingTote.copyWith(
        photoPath: addToGalleryOnly ? null : photoPath,
        photoGallery: newGallery,
        contents: description,
        itemQuantities: newQuantities,
        emojis: emojis,
        category: scan.category,
        tapeAngles: currentTote.tapeAngles,
      );
      updatedTote.initParticles(updatedTote.emojis);

      try {
        await state.updateTote(updatedTote);
        DebugLogger().log("Bin $binLabel saved: ${newQuantities.length} items, ${scan.category}");
      } catch (dbError) {
        DebugLogger().log("Database update failed: $dbError");
        state.allTotes[toteIndex] = updatedTote;
        state.notifyListeners();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        final shown = description.length > 90 ? '${description.substring(0, 90)}...' : description;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("$binLabel · ${localizedCategory(l10nNow, scan.category)} $emojis\n$shown${scan.notes.isNotEmpty ? '\n${scan.notes}' : ''}"),
          backgroundColor: const Color(0xFF00FF41),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: l10nNow.commonUndoCaps,
            textColor: Colors.black,
            onPressed: () async {
              await state.updateTote(existingTote);
              if (!addToGalleryOnly) {
                setState(() => currentTote.photoPath = existingTote.photoPath);
              }
            },
          ),
        ));
      }
    } catch (e, stack) {
      // ============================================================
      // SAFETY NET STEP 7: CRASH PREVENTION & STATE ROLLBACK
      // ============================================================
      DebugLogger().log("CRITICAL CAMERA FAILURE CAUGHT: $e");
      DebugLogger().log("Stack trace: $stack");
      
      // RESTORE STATE to prevent data corruption
      setState(() {
        // Restore Box3D visual state
        currentTote.photoPath = backupPhoto;
        currentTote.tapeAngles = backupTapeAngles;
      });
      
      // Restore Tote model state (if found)
      if (toteDataIndex != -1) {
        state.allTotes[toteDataIndex].contents = backupContents;
        state.allTotes[toteDataIndex].emojis = backupEmojis;
        state.allTotes[toteDataIndex].photoPath = backupPhoto;
      }
      
      DebugLogger().log("SAFETY NET: State restored for tote $toteId");
      
      // UI Feedback (swallow exception - DO NOT rethrow)
      if (mounted) {
        final errorMsg = e.toString();
        final truncatedMsg = errorMsg.length > 50 ? errorMsg.substring(0, 50) : errorMsg;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10nNow.canvasCameraError(truncatedMsg)),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: l10nNow.canvasRetryCaps,
              textColor: Colors.white,
              onPressed: _handleCameraAction,
            ),
          ),
        );
      }
      // DO NOT RETHROW - swallow the exception to keep app alive
    }
  }

  IconData _iconForFaceMode(String mode) {
    switch (mode) {
      case 'qr': return Icons.qr_code_2;
      case 'photo': return Icons.photo;
      case 'hidden': return Icons.visibility_off;
      case 'text': return Icons.list;
      case 'tote': return Icons.inventory_2;
      default: return Icons.photo;
    }
  }

  String _faceModeLabel(String mode) {
    final l = context.l10n;
    switch (mode) {
      case 'qr': return l.canvasFaceQr;
      case 'photo': return l.canvasFacePhoto;
      case 'hidden': return l.canvasFaceHidden;
      case 'text': return l.canvasFaceText;
      case 'tote': return l.canvasFaceTote;
      default: return mode.toUpperCase();
    }
  }

  Widget _buildModernButton({required IconData icon, required String label, required VoidCallback onPressed}) {
    final state = Provider.of<InventoryState>(context, listen: false);
    return InkWell(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: state.isMinimalist ? Colors.white.withOpacity(0.9) : Colors.black.withOpacity(0.7), 
          borderRadius: BorderRadius.circular(8), 
          border: Border.all(color: state.accentColor, width: 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: state.accentColor, size: 20), 
          const SizedBox(width: 8), 
          Text(label, style: TextStyle(color: state.textColor, fontWeight: FontWeight.bold, fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _buildQRButton(InventoryState state) {
    final hasMultiSelect = _selectedRackToteIds.isNotEmpty;
    final hasSingleSelect = activeTote != null && activeTote!.isSelected;
    final isReady = hasMultiSelect || hasSingleSelect;
    Tote? toteToShow;
    List<Tote> totesToShow = [];
    if (hasMultiSelect) {
      totesToShow = state.allTotes.where((t) => _selectedRackToteIds.contains(t.id)).toList()
        ..sort((a, b) => a.row != b.row ? a.row.compareTo(b.row) : a.col.compareTo(b.col));
      toteToShow = totesToShow.isNotEmpty ? totesToShow.first : null;
    } else if (hasSingleSelect && activeTote != null) {
      try {
        toteToShow = state.allTotes.firstWhere((t) => t.id == activeTote!.id);
      } catch (_) { toteToShow = null; }
    }
    return InkWell(
      onTap: () {
        if (toteToShow != null) {
          if (hasMultiSelect && totesToShow.isNotEmpty) {
            _showMultiQrDialog(state, totesToShow);
          } else {
            showDialog(context: context, builder: (ctx) => QRGeneratorWidget(tote: toteToShow!, state: state));
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.canvasSelectToteFirst), backgroundColor: Colors.orange),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isReady ? state.accentColor.withOpacity(0.2) : (state.isMinimalist ? Colors.white.withOpacity(0.9) : Colors.black.withOpacity(0.7)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isReady ? state.accentColor : Colors.white38, width: 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.qr_code_2, color: isReady ? state.accentColor : Colors.white54, size: 20),
          const SizedBox(width: 8),
          Text(isReady ? (hasMultiSelect ? "QR (${_selectedRackToteIds.length})" : "QR") : "QR", style: TextStyle(color: isReady ? state.accentColor : Colors.white54, fontWeight: FontWeight.bold, fontSize: 12)),
        ]),
      ),
    );
  }
  
  /// GEMINI FLASH PREVIEW: Content shown during long-press peek
  Widget _buildGeminiPreviewContent(InventoryState state) {
    // Show selected tote info or general inventory summary
    if (activeTote != null) {
      final toteModel = state.allTotes.firstWhere(
        (t) => t.id == activeTote!.id,
        orElse: () => state.allTotes.first,
      );
      
      return Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: state.accentColor, width: 2),
          boxShadow: [
            BoxShadow(
              color: state.accentColor.withOpacity(0.3),
              blurRadius: 30,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2, color: state.accentColor, size: 48),
            const SizedBox(height: 16),
            Text(
              state.getDisplayName(toteModel),
              style: TextStyle(
                color: state.accentColor,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.canvasPosition(state.formatLocationDisplay(toteModel.row, toteModel.col)),
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            if (toteModel.contents.isNotEmpty || toteModel.bullets.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(color: Colors.white24),
              const SizedBox(height: 8),
              Text(
                context.l10n.canvasContentsColon,
                style: TextStyle(color: state.accentColor, fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (toteModel.bullets.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: toteModel.bullets.take(5).map((item) =>
                    Chip(
                      label: Text(item, style: const TextStyle(fontSize: 11)),
                      backgroundColor: state.accentColor.withOpacity(0.2),
                      side: BorderSide.none,
                    ),
                  ).toList(),
                )
              else if (toteModel.contents.isNotEmpty)
                Text(
                  toteModel.contents.length > 100 
                      ? '${toteModel.contents.substring(0, 100)}...'
                      : toteModel.contents,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
            ],
            const SizedBox(height: 20),
            // History button — only in this frame (tap to dismiss)
            TextButton.icon(
              onPressed: () {
                GeminiFlashPreview.dismiss();
                MoveHistoryDialog.show(context);
              },
              icon: Icon(Icons.history, color: state.accentColor, size: 20),
              label: Text(context.l10n.historyTitle, style: TextStyle(color: state.accentColor, fontSize: 14)),
            ),
          ],
        ),
      );
    }
    
    // Default: Show inventory summary
    return Container(
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: state.accentColor, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, color: state.accentColor, size: 48),
          const SizedBox(height: 16),
          Text(
            context.l10n.canvasInventoryCaps,
            style: TextStyle(
              color: state.accentColor,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.canvasTotesCount(state.allTotes.length),
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.canvasGridSize(state.gridRows, state.gridCols),
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 20),
          // History button — only in this frame (tap to dismiss)
          TextButton.icon(
            onPressed: () {
              GeminiFlashPreview.dismiss();
              MoveHistoryDialog.show(context);
            },
            icon: Icon(Icons.history, color: state.accentColor, size: 20),
            label: Text(context.l10n.historyTitle, style: TextStyle(color: state.accentColor, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  void _showInventorySheet() {
    // ADMOB RESTORE: Trigger Interstitial Ad when opening database
    try {
      if (!kHomeBuild) AdService.showInterstitialAd();
    } catch (e) {
      DebugLogger().log("AdMob Trigger Warning: $e");
    }

    final invState = Provider.of<InventoryState>(context, listen: false);
    // DATABASE STABILITY: Mark DB as persistently open
    setState(() {
      _isDbOpen = true;
      _dbPersistent = true;
    });
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: !(_showFirstRunTutorial || invState.showFirstRunTutorialRequested),
      enableDrag: true,
      useRootNavigator: false,
      builder: (ctx) => InventorySheet(
        activeToteId: activeTote?.id,
        onToteSelected: (id) {
          // DATABASE STABILITY: Keep DB open during camera move
          // The sheet stays visible throughout the A1->A2 transition
          _focusTote(id, isDbOpen: true); // Auto-pan + Comet effect WITH DB open
        },
      ),
    ).whenComplete(() {
      // DATABASE STABILITY: Only reset when user explicitly closes the sheet
      setState(() {
        _isDbOpen = false;
        _dbPersistent = false;
      });
      _tutorialOverlay?.markNeedsBuild();
    });
    _tutorialOverlay?.markNeedsBuild();
  }

  /// First-run tutorial demo: pan to A1, show yellow selected slot, add trapezoid tote
  Future<void> _runAddInventoryDemo(InventoryState state) async {
    if (!mounted) return;
    const r = 0;
    const c = 0;
    if (!state.shelf.isValidPosition(r, c) || state.shelf.isOccupied(r, c)) return;

    double inch = 25.4;
    double slotWidth = 20 * inch + 1.5 * inch;
    double shelfHeight = 18.0 * inch;
    v.Vector3 slotCenter = v.Vector3(
      (c * slotWidth) + (slotWidth / 2),
      (r * shelfHeight) + 100 + (shelfHeight / 2),
      0,
    );

    _animateCameraTo(slotCenter, zoom);
    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;
    state.setTutorialDemoHighlighting(true);
    state.selectEmptySlot(r, c);
    setState(() {});
    _buildRackGeometry();

    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;
    state.clearSelection();
    state.setTutorialDemoHighlighting(false);
    await state.addNewToteAt(r, c);
    _buildRackGeometry();

    final newTote = state.allTotes.lastOrNull;
    if (newTote != null && mounted) {
      _focusTote(newTote.id, isDbOpen: false);
    }
  }

  void _showMultiQrDialog(InventoryState state, List<Tote> totes) {
    showDialog(
      context: context,
      builder: (ctx) => _MultiQrFlipbookDialog(state: state, totes: totes),
    );
  }

  /// Shows selection snackbar only once until the current one is dismissed (no repetitive popups).
  void _showSelectionSnackbarOnce(InventoryState state, String message, {Color? backgroundColor}) {
    if (_selectionSnackbarActive) return;
    _selectionSnackbarActive = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? state.accentColor,
      ),
    ).closed.then((_) {
      if (mounted) setState(() => _selectionSnackbarActive = false);
    });
  }

  void _showSelectionLocationSnackbar(InventoryState state) {
    if (_selectedRackToteIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10nNow.canvasNoTotesSelected)));
      return;
    }
    final selected = state.allTotes.where((t) => _selectedRackToteIds.contains(t.id)).toList();
    final locations = selected.map((t) {
      if (t.row < 0)       return l10nNow.canvasToteLoc(state.getDisplayName(t), l10nNow.invFloor);
      return l10nNow.canvasToteLoc(state.getDisplayName(t), state.formatLocationDisplay(t.row, t.col));
    }).take(5).join(" • ");
    final more = selected.length > 5 ? l10nNow.canvasMoreCount(selected.length - 5) : "";
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(l10nNow.canvasSelectionLocations(locations, more)),
      backgroundColor: state.accentColor,
      duration: const Duration(seconds: 3),
    ));
  }

  // --- INSTANT NAV: Grid-based navigation (Up/Down/Left/Right) ---
  // NO animation - instant snap for maximum responsiveness
  void _instantNavTote(int colDelta, int rowDelta) {
    if (totes.isEmpty || activeTote == null) return;
    
    final state = Provider.of<InventoryState>(context, listen: false);
    final currentToteData = state.allTotes.firstWhere(
      (t) => t.id == activeTote!.id, 
      orElse: () => state.allTotes.first
    );
    
    // Calculate target row/col
    int targetRow = currentToteData.row + rowDelta;
    int targetCol = currentToteData.col + colDelta;
    
    // Wrap around grid
    if (targetRow < 0) targetRow = state.gridRows - 1;
    if (targetRow >= state.gridRows) targetRow = 0;
    if (targetCol < 0) targetCol = state.gridCols - 1;
    if (targetCol >= state.gridCols) targetCol = 0;
    
    // Find tote at target position
    final targetToteData = state.allTotes.firstWhere(
      (t) => t.row == targetRow && t.col == targetCol,
      orElse: () => currentToteData, // Stay on current if no tote found
    );
    
    if (targetToteData.id == currentToteData.id) return; // No change
    
    // Find the Box3D for this tote
    final target = totes.firstWhere(
      (t) => t.id == targetToteData.id, 
      orElse: () => activeTote!
    );
    
    // ============================================================
    // INSTANT UPDATE: No animation, just snap camera and selection
    // ============================================================
    
    // 1. Stop ALL running animations
    _cameraController.stop();
    _cometController.stop();
    _swapAnimController.stop();
    _photonController.clear();
    _panAnim = null;
    _zoomAnim = null;
    
    // 2. Update selection immediately
    for (var t in totes) t.isSelected = false;
    target.isSelected = true;
    activeTote = target;
    
    // 3. Calculate instant pan position (center on target)
    final screenSize = MediaQuery.of(context).size;
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    v.Vector3 tCenter = target.position + target.size / 2;
    v.Vector3 rot = viewMat.transformed3(tCenter);
    
    double targetScreenX = screenSize.width * 0.42;
    double targetScreenY = screenSize.height * 0.40;
    
    Offset targetPan = Offset(
      targetScreenX - (rot.x * zoom) - screenSize.width / 2,
      targetScreenY - (rot.y * zoom) - screenSize.height / 2
    );
    
    // 4. INSTANT snap - no animation
    setState(() {
      pan = targetPan;
      
      // Update comet letter for label display (ground truth)
      _cometLetter = state.getDisplayName(targetToteData);
      _cometContrastColor = HSLColor.fromColor(target.lidColor)
        .withHue((HSLColor.fromColor(target.lidColor).hue + 180) % 360)
        .toColor();
      // Sync color flyout to new selection so it shows current tote's colors
      if (_canvasColorFlyoutTote != null) _canvasColorFlyoutTote = targetToteData;
    });
    
    // 5. EYEBALL FIX: Ensure labels are ON when navigating
    if (!state.showLabels) {
      state.toggleLabels();
    }
    
    // Play selection feedback
    SoundService().playImpact(state);
    SoundService().triggerVibration(state, type: HapticFeedbackType.selection);
  }
  
  // --- OLD CYCLE LOGIC (commented out - preserved for reference) ---
  /*
  void _cycleTote(int direction) {
    if (totes.isEmpty) return;
    
    int currentIndex = activeTote == null ? -1 : totes.indexOf(activeTote!);
    int newIndex = (currentIndex + direction) % totes.length;
    if (newIndex < 0) newIndex = totes.length - 1;
    
    final target = totes[newIndex];
    if (target.id == null) return;
    
    _cameraController.stop();
    _cometController.stop();
    _swapAnimController.stop();
    _photonController.clear();
    
    for (var t in totes) t.isSelected = false;
    target.isSelected = true;
    activeTote = target;
    
    setState(() {
      final state = Provider.of<InventoryState>(context, listen: false);
      final toteData = state.allTotes.firstWhere((t) => t.id == target.id, orElse: () => state.allTotes.first);
      _cometLetter = toteData.displayAlias.isNotEmpty 
        ? toteData.displayAlias 
        : target.id!.substring(0, 1).toUpperCase();
    });
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusTote(target.id!, isDbOpen: _dbPersistent);
    });
  }
  */

  // GOLD BETA: Animated fly-to showing ~1/3 of rack extent with selected tote
  void _flyToTote(String toteId, {bool isDbOpen = false}) {
    final state = Provider.of<InventoryState>(context, listen: false);
    final target = totes.firstWhere((t) => t.id == toteId, orElse: () => totes.first);
    
    final screenSize = MediaQuery.of(context).size;
    
    // ORGANIC FRAMING: Center on LABEL, not just physical slot
    double targetScreenY = isDbOpen ? screenSize.height * 0.30 : screenSize.height * 0.45;
    
    // CONTEXTUAL OFFSET: Frame slot slightly left/center for wander into world space
    double targetScreenX = screenSize.width * 0.42;
    
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    v.Vector3 tCenter = target.position + target.size / 2;
    
    // Apply WANDER OFFSET to target position
    v.Vector3 wanderTarget = tCenter + v.Vector3(wanderOffsetX, 0, 0);
    v.Vector3 rot = viewMat.transformed3(wanderTarget);
    
    // GOLD BETA: Zoom level shows ~1/3 of full rack extent
    // Less zoomed in for ISO mode so user sees context (ground truth label)
    final toteData = state.allTotes.firstWhere((t) => t.id == toteId, orElse: () => state.allTotes.first);
    String evolvedTag = state.getDisplayName(toteData);
    
    // Base zoom: 0.50 for ISO (shows ~1/3 of rack), 0.55 for Front 2D
    double baseZoom = isIso ? 0.50 : 0.55;
    double targetZoom = calculateDynamicZoom(evolvedTag, baseZoom: baseZoom);
    
    // Pan = TargetScreen - (RotatedWorld * Zoom)
    Offset targetPan = Offset(
      targetScreenX - (rot.x * targetZoom) - screenSize.width / 2,
      targetScreenY - (rot.y * targetZoom) - screenSize.height / 2
    );

    // ORGANIC MOTION: Smooth easeInOutCubic for weighted, organic feel
    _panAnim = Tween<Offset>(begin: pan, end: targetPan).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic)
    );
    _zoomAnim = Tween<double>(begin: zoom, end: targetZoom).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic)
    );

    _cameraController.forward(from: 0);
  }

  // --- EVOLVING COMPOSITE ID: Auto-Pan with A1/A3-4 Emphasis ---
  // AIRTIGHT: Immediately interrupts any running animation and focuses new tote
  void _focusTote(String toteId, {bool isDbOpen = false}) {
    final target = totes.firstWhere((t) => t.id == toteId, orElse: () => totes.first);
    
    // ============================================================
    // NUCLEAR KILL SWITCH: Zero-tolerance animation interrupt
    // Stop ALL controllers and clear ALL animation state
    // ============================================================
    
    // 1. Camera controller - stop, snap, and clear
    _cameraController.stop();
    if (_panAnim != null) {
      pan = _panAnim!.value;
      _panAnim = null;
    }
    if (_zoomAnim != null) {
      zoom = _zoomAnim!.value;
      _zoomAnim = null;
    }
    
    // 2. Comet controller - stop and reset
    _cometController.stop();
    _cometController.reset();
    
    // 3. Swap animation - stop immediately
    _swapAnimController.stop();
    if (_isSwapAnimating) {
      _isSwapAnimating = false;
      if (_swapToteA != null && _swapTargetA != null) {
        _swapToteA!.position = _swapTargetA!.clone();
        _swapToteA!.position.z = 0;
      }
      if (_swapToteB != null && _swapTargetB != null) {
        _swapToteB!.position = _swapTargetB!.clone();
        _swapToteB!.position.z = 0;
      }
      _swapToteA = null;
      _swapToteB = null;
    }
    
    // 4. Photon controller - clear any pending sparks
    _photonController.clear();
    
    // 5. IMMEDIATE state update - set activeTote NOW, not after animation
    // Setup state and comet effect with IMMEDIATE setState for instant visual feedback
    setState(() {
      _isDbOpen = isDbOpen;
      _dbPersistent = isDbOpen; // DATABASE STABILITY: Lock DB state
      
      // Setup Comet with EVOLVED COMPOSITE ID label
      final state = Provider.of<InventoryState>(context, listen: false);
      final toteData = state.allTotes.firstWhere((t) => t.id == toteId, orElse: () => state.allTotes.first);
      
      // Get evolved tag from slot state with evolution history
      SlotState? slotState = _slotStates[toteId];
      if (slotState != null) {
        final st = Provider.of<InventoryState>(context, listen: false);
        final slotLetter = slotState.row >= 0 ? st.getSlotLetterFromConvention(slotState.row, slotState.col) : "F";
        _cometLetter = generateEvolvedTag(
          slotLetter,
          slotState.containedBoxIds,
          slotState.initialBoxIds,
          evolutionHistory: slotState.evolutionHistory,
        );
      } else {
        _cometLetter = state.getDisplayName(toteData);
      }
      
      // Track slot history for legacy compatibility
      if (!_slotHistory.containsKey(toteId)) {
        _slotHistory[toteId] = 1;
      }
      
      // Contrast Color: Complementary hue for maximum visibility
      HSLColor lidHSL = HSLColor.fromColor(target.lidColor);
      _cometContrastColor = lidHSL.withHue((lidHSL.hue + 180) % 360).toColor();
      // Sync color flyout to new selection so it shows current tote's colors
      if (_canvasColorFlyoutTote != null) _canvasColorFlyoutTote = toteData;
    });
    
    _cometController.forward(from: 0.0);

    // 2. ORGANIC VIEWPORT: Smart Pan targeting LABEL with dynamic zoom
    // TARGETING: Center camera on the Label, not just physical slot
    final screenSize = MediaQuery.of(context).size;
    
    // If DB is open, pan target to top 30% (above sheet), otherwise 45% for wander room
    double targetScreenY = isDbOpen ? screenSize.height * 0.30 : screenSize.height * 0.45;
    
    // CONTEXTUAL OFFSET: Frame slot left/center for wander into world space
    double targetScreenX = screenSize.width * 0.42;
    
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();
    v.Vector3 tCenter = target.position + target.size / 2;
    
    // Apply WANDER OFFSET to show contextual environment
    v.Vector3 wanderTarget = tCenter + v.Vector3(wanderOffsetX, 0, 0);
    v.Vector3 rot = viewMat.transformed3(wanderTarget);
    
    // SMART ZOOM FRAMING: Show 70% of rack height for single selection
    final state = Provider.of<InventoryState>(context, listen: false);
    double targetZoom = _calculateSmartZoom(
      screenSize: screenSize,
      targetTote: target,
      secondTote: null, // Single selection
      gridRows: state.gridRows,
    );
    
    // Pan = TargetScreen - (RotatedWorld * Zoom)
    Offset targetPan = Offset(
      targetScreenX - (rot.x * targetZoom) - screenSize.width / 2,
      targetScreenY - (rot.y * targetZoom) - screenSize.height / 2
    );

    // ORGANIC MOTION: Smooth easeInOutCubic for weighted, organic feel
    _panAnim = Tween<Offset>(begin: pan, end: targetPan).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic)
    );
    _zoomAnim = Tween<double>(begin: zoom, end: targetZoom).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeInOutCubic)
    );

    _cameraController.forward(from: 0);
  }
  
  /// SMART ZOOM FRAMING: Calculate optimal zoom based on context
  /// - Single selection: Show 70% of rack height
  /// - Swap/Move action: Fit bounding box of both totes with 20% padding
  double _calculateSmartZoom({
    required Size screenSize,
    required Box3D targetTote,
    Box3D? secondTote,
    required int gridRows,
  }) {
    final inch = 25.4;
    final shelfHeight = 18.0 * inch;
    final rackHeight = gridRows * shelfHeight + (10 * inch); // Total rack height in mm
    
    if (secondTote == null) {
      // SINGLE SELECTION: Show 70% of rack height
      // targetZoom = (screenHeight * 0.7) / rackHeight
      return (screenSize.height * 0.7) / rackHeight;
    } else {
      // SWAP/MOVE ACTION: Fit bounding box of both totes
      final minX = min(targetTote.position.x, secondTote.position.x);
      final maxX = max(targetTote.position.x + targetTote.size.x, secondTote.position.x + secondTote.size.x);
      final minY = min(targetTote.position.y, secondTote.position.y);
      final maxY = max(targetTote.position.y + targetTote.size.y, secondTote.position.y + secondTote.size.y);
      
      // Add 20% padding
      final boxWidth = (maxX - minX) * 1.2;
      final boxHeight = (maxY - minY) * 1.2;
      
      // Calculate zoom to fit the larger dimension
      final zoomX = screenSize.width / boxWidth;
      final zoomY = screenSize.height / boxHeight;
      
      return min(zoomX, zoomY).clamp(0.15, 1.5);
    }
  }
  
  /// Merge slot states when two totes are combined (blue dot for merged totes)
  void _mergeSlotStatesForMerge(String toteAId, String toteBId) {
    final stateA = _slotStates[toteAId];
    final stateB = _slotStates[toteBId];
    if (stateA == null) return;
    final mergedIds = List<int>.from([...stateA.containedBoxIds, ...(stateB?.containedBoxIds ?? [])]);
    _slotStates[toteAId] = SlotState(
      row: stateA.row,
      col: stateA.col,
      initialBoxIds: stateA.initialBoxIds,
      containedBoxIds: mergedIds,
    );
    _slotStates.remove(toteBId);
  }

  /// EVOLVING SLOT-IDENTITY: Update slot state when boxes move or merge
  void _updateSlotState(String toteId, int newRow, int newCol, {List<int>? mergedBoxIds}) {
    if (!_slotStates.containsKey(toteId)) return;
    
    SlotState state = _slotStates[toteId]!;
    
    // If merging boxes, add to contained list
    if (mergedBoxIds != null) {
      for (int boxId in mergedBoxIds) {
        state.addBox(boxId);
      }
    }
    
    // Update position and mark dirty if moved
    if (state.row != newRow || state.col != newCol) {
      _slotStates[toteId] = SlotState(
        row: newRow,
        col: newCol,
        initialBoxIds: state.initialBoxIds,
        containedBoxIds: state.containedBoxIds,
      )..markDirty();
    }
    
    // Legacy compatibility
    _slotHistory[toteId] = state.containedBoxIds.isNotEmpty ? state.containedBoxIds.first : 1;
  }
  
  /// DATABASE STABILITY: Update slot history when totes are swapped
  void _updateSlotHistory(String toteId, int newLogicalIndex) {
    _slotHistory[toteId] = newLogicalIndex;
  }

  // Helper for Sticky Floor Logic to find empty columns
  bool _isFloorColOccupied(InventoryState state, int col, double slotWidth, String excludeId) {
    return state.allTotes.any((t) {
      if (t.row != -1 || t.orphanX == null || t.id == excludeId) return false;
      // Calculate column of existing floor tote
      int tCol = ((t.orphanX! - (25.4 * 1.5)) / slotWidth).round();
      return tCol == col;
    });
  }
}

// --- THE COMET OVERLAY PAINTER ---
class CometOverlayPainter extends CustomPainter {
  final Box3D tote;
  final double animValue; // 0.0 to 1.0 over 3.7s
  final Matrix4 viewMat;
  final Offset center;
  final double zoom;
  final String letter;
  final Color contrastColor;
  final bool isDbOpen;

  CometOverlayPainter({
    required this.tote,
    required this.animValue,
    required this.viewMat,
    required this.center,
    required this.zoom,
    required this.letter,
    required this.contrastColor,
    this.isDbOpen = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Calculate Opacity (Hold 700ms, then fade)
    // 3700ms total. 700ms = ~0.19
    double opacity = 1.0;
    if (animValue > 0.19) {
      // Logarithmic-ish fade from 0.19 to 1.0
      double fadeProgress = (animValue - 0.19) / (1.0 - 0.19);
      opacity = 1.0 - pow(fadeProgress, 0.5).toDouble(); // Slower start, faster end
    }
    if (opacity <= 0) return;

    // EXECUTIVE: Screenspace Comet - Center in visible viewport
    // If DB is open, shift center up (above the sheet)
    double screenCenterY = size.height * (isDbOpen ? 0.3 : 0.5);
    Offset screenPos = Offset(size.width / 2, screenCenterY);

    // 3. Draw Green Burst (Initial Pop)
    if (animValue < 0.3) {
      double burstSize = 100 * sin(animValue * pi * 3);
      canvas.drawCircle(
        screenPos,
        burstSize,
        Paint()
          ..color = Colors.greenAccent.withOpacity(0.5 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      );
    }

    // 4. Draw 3D Block Letter (Billboarded at Screen Center)
    TextPainter tp = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          fontSize: 80,
          fontWeight: FontWeight.w900,
          color: contrastColor.withOpacity(opacity),
          shadows: [
            Shadow(blurRadius: 15, color: contrastColor),
            const Shadow(offset: Offset(4, 4), blurRadius: 0, color: Colors.black), // "3D" Drop Shadow
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    Offset textOffset = screenPos - Offset(tp.width / 2, tp.height / 2);
    tp.paint(canvas, textOffset);

    // 5. The "Comet" Tracer - A looping yellow tear-drop around the text
    Path outline = Path()..addRect(Rect.fromLTWH(textOffset.dx - 10, textOffset.dy - 10, tp.width + 20, tp.height + 20));
    
    // Compute tracer position
    for (ui.PathMetric metric in outline.computeMetrics()) {
      double pathLen = metric.length;
      double cometPos = (animValue * 4 * pathLen) % pathLen; // Loop 4 times
      
      // Draw the "Tear Drop" tail
      for (int i = 0; i < 20; i++) {
        double tailPos = (cometPos - i * 5) % pathLen;
        if (tailPos < 0) tailPos += pathLen;
        ui.Tangent? t = metric.getTangentForOffset(tailPos);
        if (t != null) {
          canvas.drawCircle(
            t.position,
            4.0 - (i * 0.2), // Taper size
            Paint()..color = Colors.yellowAccent.withOpacity((1.0 - i / 20) * opacity),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CometOverlayPainter old) => old.animValue != animValue;
}

/// Multi-QR flipbook dialog: PageView to flip through selected totes' QRs, footer shows multi-select, export PNG/JPEG/PDF
class _MultiQrFlipbookDialog extends StatefulWidget {
  final InventoryState state;
  final List<Tote> totes;

  const _MultiQrFlipbookDialog({required this.state, required this.totes});

  @override
  State<_MultiQrFlipbookDialog> createState() => _MultiQrFlipbookDialogState();
}

class _MultiQrFlipbookDialogState extends State<_MultiQrFlipbookDialog> {
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _exportAsPng(BuildContext ctx) async {
    try {
      final dir = await getTemporaryDirectory();
      final files = <XFile>[];
      for (final t in widget.totes) {
        final qrData = QRGeneratorWidget.buildQrDataForTote(t, widget.state);
        final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
        if (qrValidationResult.status == QrValidationStatus.valid) {
          final painter = QrPainter.withQr(qr: qrValidationResult.qrCode!, gapless: true);
          final picData = await painter.toImageData(200);
          if (picData != null) {
            final f = File('${dir.path}/qr_${widget.state.getDisplayName(t)}.png');
            await f.writeAsBytes(picData.buffer.asUint8List());
            files.add(XFile(f.path));
          }
        }
      }
      if (files.isNotEmpty && ctx.mounted) {
        await Share.shareXFiles(files, text: l10nNow.canvasShareQrPng);
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportedPng(files.length))));
      }
    } catch (e) {
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportError('$e'))));
    }
  }

  Future<void> _exportAsJpeg(BuildContext ctx) async {
    try {
      final dir = await getTemporaryDirectory();
      final files = <XFile>[];
      for (final t in widget.totes) {
        final qrData = QRGeneratorWidget.buildQrDataForTote(t, widget.state);
        final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
        if (qrValidationResult.status == QrValidationStatus.valid) {
          final painter = QrPainter.withQr(qr: qrValidationResult.qrCode!, gapless: true);
          final picData = await painter.toImageData(200);
          if (picData != null) {
            final f = File('${dir.path}/qr_${widget.state.getDisplayName(t)}.jpg');
            await f.writeAsBytes(picData.buffer.asUint8List());
            files.add(XFile(f.path));
          }
        }
      }
      if (files.isNotEmpty && ctx.mounted) {
        await Share.shareXFiles(files, text: l10nNow.canvasShareQrJpeg);
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportedJpeg(files.length))));
      }
    } catch (e) {
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportError('$e'))));
    }
  }

  Future<void> _exportAsPdf(BuildContext ctx) async {
    try {
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasGeneratingPdf)));
      final pdf = pw.Document();
      int pageCount = 0;
      for (final t in widget.totes) {
        final qrData = QRGeneratorWidget.buildQrDataForTote(t, widget.state);
        final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
        if (qrValidationResult.status != QrValidationStatus.valid) continue;
        final qrCode = qrValidationResult.qrCode!;
        final painter = QrPainter.withQr(qr: qrCode, gapless: true);
        final picData = await painter.toImageData(200);
        if (picData == null) continue;
        final bytes = picData.buffer.asUint8List();
        final locationLabel = t.row < 0 ? l10nNow.invFloor : widget.state.formatLocationDisplay(t.row, t.col);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (pw.Context c) {
              return pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text("${widget.state.getDisplayName(t)} — $locationLabel", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 20),
                  pw.Center(child: pw.Image(pw.MemoryImage(bytes), width: 180, height: 180)),
                ],
              );
            },
          ),
        );
        pageCount++;
      }
      if (pageCount == 0) {
        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasNoValidQr)));
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/DigitalTwin_QR_Book.pdf');
      await file.writeAsBytes(await pdf.save());
      if (ctx.mounted) {
        await Share.shareXFiles([XFile(file.path)], text: l10nNow.canvasShareQrBook);
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportedPages(pageCount))));
      }
    } catch (e) {
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l10nNow.canvasExportError('$e'))));
    }
  }

  void _showFlipbookCameraPreview(BuildContext context) {
    if (widget.totes.isEmpty) return;
    final t = widget.totes[_currentPage];
    final qrData = QRGeneratorWidget.buildQrDataForTote(t, widget.state);
    String pretty;
    try {
      pretty = const JsonEncoder.withIndent('  ').convert(jsonDecode(qrData));
    } catch (_) {
      pretty = qrData;
    }
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(ctx.l10n.canvasCameraPreviewFor(widget.state.getDisplayName(t)), style: TextStyle(color: widget.state.accentColor, fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              Text(ctx.l10n.qrHowScanned, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: widget.state.accentColor, width: 3),
                    boxShadow: [BoxShadow(color: widget.state.accentColor.withOpacity(0.3), blurRadius: 12)],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 124,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(ctx.l10n.qrContains, style: TextStyle(color: widget.state.accentColor, fontSize: 12)),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(8)),
                    child: SelectableText(pretty, style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace')),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: Icon(Icons.copy, size: 16, color: widget.state.accentColor),
                label: Text(ctx.l10n.qrCopyJson, style: TextStyle(color: widget.state.accentColor)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: pretty));
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(ctx.l10n.qrCopied)));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final totes = widget.totes;
    return Dialog(
      backgroundColor: Colors.black,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 480, maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(context.l10n.canvasFlipbookTitle, style: TextStyle(color: state.accentColor, fontSize: 16, fontWeight: FontWeight.bold)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.search, size: 22, color: Color(0xFF00FF41)),
                        tooltip: context.l10n.qrPreviewTooltip,
                        onPressed: () => _showFlipbookCameraPreview(context),
                      ),
                      IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(context)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: totes.length,
                itemBuilder: (context, i) {
                  final t = totes[i];
                  final qrData = QRGeneratorWidget.buildQrDataForTote(t, state);
                  final locationLabel = t.row < 0 ? context.l10n.invFloor : state.formatLocationDisplay(t.row, t.col);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text("${state.getDisplayName(t)} — $locationLabel", style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          color: Colors.white,
                          child: QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            size: 200,
                            backgroundColor: Colors.white,
                            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text(context.l10n.canvasPageOf(_currentPage + 1, totes.length), style: TextStyle(color: state.accentColor.withOpacity(0.9), fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.image, size: 18, color: Color(0xFF00FF41)),
                        label: const Text("PNG", style: TextStyle(color: Color(0xFF00FF41))),
                        onPressed: () => _exportAsPng(context),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.photo, size: 18, color: Color(0xFF00FF41)),
                        label: const Text("JPEG", style: TextStyle(color: Color(0xFF00FF41))),
                        onPressed: () => _exportAsJpeg(context),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.picture_as_pdf, size: 18, color: Color(0xFF00FF41)),
                        label: const Text("PDF", style: TextStyle(color: Color(0xFF00FF41))),
                        onPressed: () => _exportAsPdf(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An [Animatable] from a plain function of t (0..1).
class _FnTween<T> extends Animatable<T> {
  final T Function(double t) fn;
  _FnTween(this.fn);
  @override
  T transform(double t) => fn(t);
}
