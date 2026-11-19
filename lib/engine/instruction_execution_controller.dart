import 'dart:math';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../models/instruction_step.dart';
import '../services/security_service.dart';

/// INSTRUCTION EXECUTION CONTROLLER
/// 
/// Manages the execution of AI recommendation steps with:
/// - Interruptible animations (Prime Directive)
/// - Camera auto-centering
/// - State tracking for undo/redo
/// 
/// Key Principle: NEVER block user input. All animations can be cancelled.
/// 
/// Security: Uses SecurityGuard mixin for Firestore rule verification
class InstructionExecutionController extends ChangeNotifier with SecurityGuard {
  final TickerProvider vsync;
  final SecurityService _security = SecurityService();
  
  // TODO: Firestore Rules check placeholder
  // Before executing any step, verify user has permission:
  // await _security.verifyUserAccess(operation: 'ai:execute', resourceId: step.id);
  
  // Current execution state
  List<InstructionStep> _steps = [];
  List<ExecutionResult> _results = [];
  int _currentIndex = 0;
  bool _isExecuting = false;
  bool _isPaused = false;
  
  // PRIME DIRECTIVE: Current animation controller (interruptible)
  AnimationController? _currentAnimController;
  VoidCallback? _onAnimationComplete;
  
  /// When true, completion handler does not auto-advance (for batch apply)
  bool _suppressAutoAdvance = false;
  void setSuppressAutoAdvance(bool v) {
    _suppressAutoAdvance = v;
  }
  
  // Callbacks for external systems
  Function(v.Vector3 center, double zoom)? onCameraUpdate;
  /// When set, frames each step itself (both bins and the whole animation)
  /// instead of the fixed launch-point zoom below.
  void Function(InstructionStep step)? onStepCamera;
  Function(InstructionStep step, double progress)? onAnimationProgress;
  Function(InstructionStep step)? onStepComplete;
  Function(InstructionStep step, VisualMetadata meta)? onToppleStart;
  Function(InstructionStep step, VisualMetadata meta)? onSwapStart;

  /// MERGE: overlay starts the vortex choreography; the step completes only
  /// when the overlay calls [completeMerge] (after the user or the AI docks).
  Function(InstructionStep step)? onMergeStart;

  /// MERGE snap (Next/Apply mid-merge, prime directive): overlay returns the
  /// slot to dock in right now (null = recommended dock on the step).
  (int, int)? Function(InstructionStep step)? onMergeSnap;

  /// A running step was aborted (skip / undo / navigate / close): nothing is
  /// written; the overlay tears down its VFX and the real totes reappear.
  Function(InstructionStep step)? onStepAborted;

  /// A completed step was undone; the host must restore its data.
  Function(InstructionStep step)? onStepUndone;

  bool _awaitingMergeDock = false;
  
  InstructionExecutionController({required this.vsync});
  
  // Getters
  List<InstructionStep> get steps => List.unmodifiable(_steps);
  List<ExecutionResult> get results => List.unmodifiable(_results);
  int get currentIndex => _currentIndex;
  bool get isExecuting => _isExecuting;
  bool get isPaused => _isPaused;
  bool get hasMoreSteps => _currentIndex < _steps.length;
  bool get isAwaitingDock => _awaitingMergeDock;
  bool get canUndo => _results.any((r) => r.status == ExecutionStatus.completed);
  
  InstructionStep? get currentStep => 
      _currentIndex < _steps.length ? _steps[_currentIndex] : null;
  
  ExecutionResult? get currentResult =>
      _currentIndex < _results.length ? _results[_currentIndex] : null;
  
  /// Load steps from AI recommendations
  void loadSteps(List<InstructionStep> steps) {
    _cancelCurrentAnimation();
    _steps = List.from(steps);
    _results = steps.map((s) => ExecutionResult(
      step: s,
      status: ExecutionStatus.pending,
    )).toList();
    _currentIndex = 0;
    _isExecuting = false;
    notifyListeners();
  }
  
  /// PRIME DIRECTIVE: Cancel current animation immediately
  /// Snap objects to final state and allow new interaction
  /// [commit] true = PRIME DIRECTIVE snap: finish the running step now and
  /// apply it. false = abort: nothing is applied (skip / undo / navigate /
  /// close), so a half-played step never changes the inventory.
  void _cancelCurrentAnimation({bool commit = true}) {
    if (_awaitingMergeDock) {
      final step = _steps[_currentIndex];
      if (commit) {
        final dock = onMergeSnap?.call(step);
        completeMerge(dock?.$1 ?? step.dockRow ?? step.targetRow ?? 0, dock?.$2 ?? step.dockCol ?? step.targetCol ?? 0);
      } else {
        _awaitingMergeDock = false;
        _isExecuting = false;
        _results[_currentIndex] = _results[_currentIndex].copyWith(status: ExecutionStatus.pending);
        onStepAborted?.call(step);
      }
    }
    if (_currentAnimController != null) {
      // Stop the animation
      _currentAnimController!.stop();
      
      if (commit) {
        // Snap to final state (value = 1.0) and finalize
        if (_currentAnimController!.status != AnimationStatus.completed) {
          _currentAnimController!.value = 1.0;
        }
        _onAnimationComplete?.call();
      } else if (_isExecuting && _currentIndex < _steps.length) {
        _isExecuting = false;
        _results[_currentIndex] = _results[_currentIndex].copyWith(status: ExecutionStatus.pending);
        onStepAborted?.call(_steps[_currentIndex]);
      }
      
      // Dispose
      _currentAnimController!.dispose();
      _currentAnimController = null;
      _onAnimationComplete = null;
    }
  }
  
  /// Force cancel - public API for user interruption
  void cancelAndSnap() {
    _cancelCurrentAnimation();
    _isExecuting = false;
    notifyListeners();
  }
  
  /// Execute current step with animation
  Future<void> executeCurrentStep() async {
    if (!hasMoreSteps) {
      _showCompletionMessage();
      return;
    }
    
    // PRIME DIRECTIVE: Cancel any running animation
    _cancelCurrentAnimation();
    
    // Security check
    if (!await _security.canExecuteRecommendations()) {
      return;
    }
    
    final step = _steps[_currentIndex];
    _isExecuting = true;
    _results[_currentIndex] = _results[_currentIndex].copyWith(
      status: ExecutionStatus.executing,
    );
    notifyListeners();
    
    // Generate visual metadata if not present
    final meta = step.visualMetadata ?? _generateVisualMetadata(step);
    final stepWithMeta = step.copyWith(visualMetadata: meta);
    _steps[_currentIndex] = stepWithMeta;
    
    // Calculate camera position
    _updateCameraForStep(stepWithMeta);
    
    // Execute based on action type
    switch (step.actionType) {
      case ActionType.swap:
        await _executeSwap(stepWithMeta, meta);
        break;
      case ActionType.remove:
        await _executeRemove(stepWithMeta, meta);
        break;
      case ActionType.move:
        await _executeMove(stepWithMeta, meta);
        break;
      case ActionType.merge:
        _executeMerge(stepWithMeta);
        break;
    }
  }
  
  /// Skip current step without executing
  void skipCurrentStep() {
    if (!hasMoreSteps) return;
    
    _cancelCurrentAnimation(commit: false);
    
    _results[_currentIndex] = _results[_currentIndex].copyWith(
      status: ExecutionStatus.skipped,
    );
    _currentIndex++;
    _isExecuting = false;
    notifyListeners();
    
    // Auto-focus next step
    if (hasMoreSteps) {
      _updateCameraForStep(_steps[_currentIndex]);
    }
  }
  
  /// Advance to next step without applying or skipping (for checkbox "Next" flow)
  void advanceToNext() {
    if (!hasMoreSteps) return;
    
    _cancelCurrentAnimation(commit: false);
    _currentIndex++;
    _isExecuting = false;
    notifyListeners();
    
    if (hasMoreSteps) {
      _updateCameraForStep(_steps[_currentIndex]);
    }
  }
  
  /// Go to a specific step index (for batch apply)
  void goToIndex(int index) {
    if (index < 0 || index >= _steps.length) return;
    
    _cancelCurrentAnimation(commit: false);
    _currentIndex = index;
    _isExecuting = false;
    notifyListeners();
    
    _updateCameraForStep(_steps[_currentIndex]);
  }
  
  /// Go to next step (after execution or skip)
  void nextStep() {
    if (_isExecuting) {
      // PRIME DIRECTIVE: snap the running step to its end. Completion already
      // marks it done and advances (unless batch mode suppresses that), so
      // do not advance a second time and skip a step.
      final before = _currentIndex;
      _cancelCurrentAnimation();
      if (_currentIndex != before) return;
    }
    
    if (_currentIndex < _steps.length - 1) {
      _currentIndex++;
      _isExecuting = false;
      notifyListeners();
      
      // Auto-center camera on new step
      _updateCameraForStep(_steps[_currentIndex]);
    } else {
      _showCompletionMessage();
    }
  }
  
  /// Undo last completed step
  void undoLastStep() {
    _cancelCurrentAnimation(commit: false);
    
    // Find last completed step
    for (int i = _results.length - 1; i >= 0; i--) {
      if (_results[i].status == ExecutionStatus.completed) {
        _results[i] = _results[i].copyWith(status: ExecutionStatus.undone);
        onStepUndone?.call(_steps[i]);
        _currentIndex = i;
        _isExecuting = false;
        notifyListeners();
        
        // Camera back to this step
        _updateCameraForStep(_steps[i]);
        return;
      }
    }
  }
  
  /// Generate visual metadata for consistent replays
  VisualMetadata _generateVisualMetadata(InstructionStep step) {
    final random = Random();
    final seed = random.nextInt(1000000);
    final seededRandom = Random(seed);
    
    // Landing point: 1' to 2.5' in front of rack (Z-axis)
    final inch = 25.4;
    final landingZ = inch * 12 + seededRandom.nextDouble() * inch * 18; // 12" to 30"
    final landingX = seededRandom.nextDouble() * inch * 24 - inch * 12; // -12" to +12"
    
    // Landing angle: 20° to 80° tilt
    final landingAngle = 20.0 + seededRandom.nextDouble() * 60.0;
    
    // Lid offset from box
    final lidOffsetX = seededRandom.nextDouble() * inch * 6 - inch * 3;
    final lidOffsetZ = inch * 2 + seededRandom.nextDouble() * inch * 4;
    final lidFaceUp = seededRandom.nextBool();
    
    // Bezier control points for swap animation
    List<v.Vector3>? bezierPoints;
    if (step.actionType == ActionType.swap) {
      // Generate orbital control points
      final orbitHeight = inch * 24 + seededRandom.nextDouble() * inch * 12;
      bezierPoints = [
        v.Vector3(0, orbitHeight, 0),
        v.Vector3(inch * 12, orbitHeight * 0.8, inch * 6),
        v.Vector3(-inch * 12, orbitHeight * 0.8, inch * 6),
      ];
    }
    
    return VisualMetadata(
      launchPoint: v.Vector3.zero(), // Set by caller based on source tote
      landingPoint: v.Vector3(landingX, 0, landingZ),
      landingAngle: landingAngle,
      lidOffsetX: lidOffsetX,
      lidOffsetZ: lidOffsetZ,
      lidFaceUp: lidFaceUp,
      randomSeed: seed,
      bezierControlPoints: bezierPoints,
    );
  }
  
  /// Update camera to center between involved totes
  void _updateCameraForStep(InstructionStep step) {
    if (onStepCamera != null) {
      onStepCamera!(step);
      return;
    }
    // Callback to external camera system
    // Center point and zoom will be calculated by the canvas
    onCameraUpdate?.call(
      step.visualMetadata?.launchPoint ?? v.Vector3.zero(),
      _calculateZoomForStep(step),
    );
  }
  
  double _calculateZoomForStep(InstructionStep step) {
    // ZOOM FIX: Stay zoomed out to show rack context
    // Never zoom in too much - show ~1/3 of tote extent minimum
    // 0.45 is the baseline "whole rack visible" zoom
    if (step.actionType == ActionType.swap) {
      return 0.42; // Slightly closer for swaps but still showing context
    } else if (step.actionType == ActionType.remove || step.actionType == ActionType.merge) {
      return 0.40; // Show floor area for topple / merge debris
    } else {
      return 0.45; // Standard zoomed-out view
    }
  }
  
  /// Mark the current step completed, hand it to the host, and advance.
  void _completeCurrent(InstructionStep step) {
    _results[_currentIndex] = _results[_currentIndex].copyWith(
      status: ExecutionStatus.completed,
      executedAt: DateTime.now(),
    );
    onStepComplete?.call(step);
    if (!_suppressAutoAdvance) {
      _currentIndex++;
      _isExecuting = false;
      if (_currentIndex < _steps.length) {
        _updateCameraForStep(_steps[_currentIndex]);
      }
    } else {
      _isExecuting = false;
    }
    notifyListeners();
  }

  /// Execute MERGE: vortex + smash + collapse are driven by the overlay; the
  /// step waits in "awaiting dock" until [completeMerge].
  void _executeMerge(InstructionStep step) {
    _awaitingMergeDock = true;
    onMergeStart?.call(step);
  }

  /// MERGE docked at (row, col): record the final slot and complete the step.
  void completeMerge(int dockRow, int dockCol) {
    if (!_awaitingMergeDock) return;
    _awaitingMergeDock = false;
    final step = _steps[_currentIndex].copyWith(dockRow: dockRow, dockCol: dockCol);
    _steps[_currentIndex] = step;
    _completeCurrent(step);
  }

  /// Execute SWAP animation
  Future<void> _executeSwap(InstructionStep step, VisualMetadata meta) async {
    // Notify external systems to start swap animation
    onSwapStart?.call(step, meta);
    
    // Create interruptible animation controller
    _currentAnimController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 1400),
    );
    
    final completer = Future<void>.delayed(Duration.zero);
    
    _onAnimationComplete = () => _completeCurrent(step);
    
    // Listen to animation progress
    _currentAnimController!.addListener(() {
      onAnimationProgress?.call(step, _currentAnimController!.value);
    });
    
    _currentAnimController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onAnimationComplete?.call();
        _currentAnimController?.dispose();
        _currentAnimController = null;
      }
    });
    
    _currentAnimController!.forward();
  }
  
  /// Execute REMOVE animation (Topple & Dissolve)
  Future<void> _executeRemove(InstructionStep step, VisualMetadata meta) async {
    // Notify external systems to start topple animation
    onToppleStart?.call(step, meta);
    
    // Create interruptible animation controller
    // Total 2600ms; phase fractions live in TopplePhysicsController (keep durations equal)
    _currentAnimController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 2600),
    );
    
    _onAnimationComplete = () => _completeCurrent(step);
    
    _currentAnimController!.addListener(() {
      onAnimationProgress?.call(step, _currentAnimController!.value);
    });
    
    _currentAnimController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onAnimationComplete?.call();
        _currentAnimController?.dispose();
        _currentAnimController = null;
      }
    });
    
    _currentAnimController!.forward();
  }
  
  /// Execute MOVE animation
  Future<void> _executeMove(InstructionStep step, VisualMetadata meta) async {
    // Similar to swap but single tote
    _currentAnimController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 1100),
    );
    
    _onAnimationComplete = () => _completeCurrent(step);
    
    _currentAnimController!.addListener(() {
      onAnimationProgress?.call(step, _currentAnimController!.value);
    });
    
    _currentAnimController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onAnimationComplete?.call();
        _currentAnimController?.dispose();
        _currentAnimController = null;
      }
    });
    
    _currentAnimController!.forward();
  }
  
  void _showCompletionMessage() {
    // All steps completed
    final completedCount = _results.where((r) => r.status == ExecutionStatus.completed).length;
    final skippedCount = _results.where((r) => r.status == ExecutionStatus.skipped).length;
    
    if (completedCount == _steps.length) {
      // Perfect execution
      print('[AI Organizer] All recommended changes have been applied.');
    } else {
      print('[AI Organizer] Completed: $completedCount, Skipped: $skippedCount');
    }
    
    notifyListeners();
  }
  
  @override
  void dispose() {
    // Closing the organizer never commits a merge that has not docked.
    _cancelCurrentAnimation(commit: false);
    super.dispose();
  }
}
