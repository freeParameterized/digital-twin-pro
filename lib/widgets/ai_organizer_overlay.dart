import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../engine/projection_3d.dart';
import '../engine/instruction_execution_controller.dart';
import '../engine/topple_physics_controller.dart';
import '../models/instruction_step.dart';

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
  final Function(InstructionStep step, VisualMetadata meta)? onExecuteStep;
  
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
  
  // Trail history for Saturn rings
  List<v.Vector3> _boxTrailHistory = [];
  List<v.Vector3> _lidTrailHistory = [];
  
  // Current animation state
  double _swapProgress = 0.0;
  bool _showingTopple = false;
  
  // Completion state
  bool _allComplete = false;
  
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
    
    _execController.onAnimationProgress = (step, progress) {
      setState(() {
        _swapProgress = progress;
        _updateTrailHistory(step, progress);
      });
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
    };
    
    _execController.addListener(() {
      if (mounted) setState(() {});
      
      // Check for all complete
      if (!_execController.hasMoreSteps && !_allComplete) {
        _allComplete = true;
        _showCompletionOverlay();
      }
    });
    
    // Initialize topple controller
    _toppleController = TopplePhysicsController(vsync: this);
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
      duration: const Duration(milliseconds: 3500), // 3.5 seconds per loop
    )..repeat();
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200), // Pulse
    )..repeat(reverse: true);
    
    _logSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    
    // Auto-focus first step
    if (widget.steps.isNotEmpty) {
      _centerCameraBetweenTotes(widget.steps.first);
    }
  }
  
  @override
  void dispose() {
    _execController.dispose();
    _toppleController.dispose();
    _pathController.dispose();
    _pulseController.dispose();
    _logSlideController.dispose();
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
  
  void _centerCameraBetweenTotes(InstructionStep step) {
    if (step.visualMetadata == null) return;
    
    final meta = step.visualMetadata!;
    
    // Calculate center point between the two totes
    final center = (meta.launchPoint + meta.landingPoint) * 0.5;
    
    // IMPROVED ZOOM: Calculate distance between totes to determine zoom
    // Show BOTH totes with padding for the arc trajectory
    final distance = (meta.launchPoint - meta.landingPoint).length;
    
    // Zoom out more for longer distances to show full arc
    // Base zoom 0.20 for nearby totes, down to 0.12 for far totes
    double targetZoom = 0.20 - (distance / 15000.0).clamp(0.0, 0.08);
    targetZoom = targetZoom.clamp(0.12, 0.22);
    
    widget.onCameraUpdate?.call(center, targetZoom);
  }
  
  /// PRIME DIRECTIVE: Handle user input during animation
  void _handleApply() {
    if (_execController.isExecuting) {
      // Cancel current animation, snap to end, then apply
      _execController.cancelAndSnap();
      _toppleController.cancelAndSnap();
    }
    
    // Execute current step
    _execController.executeCurrentStep();
    
    // Trigger log slide animation
    _logSlideController.forward(from: 0);
  }
  
  void _handleSkip() {
    if (_execController.isExecuting) {
      _execController.cancelAndSnap();
      _toppleController.cancelAndSnap();
    }
    
    _execController.skipCurrentStep();
    _logSlideController.forward(from: 0);
  }
  
  void _handleUndo() {
    if (_execController.isExecuting) {
      _execController.cancelAndSnap();
      _toppleController.cancelAndSnap();
    }
    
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
  
  @override
  Widget build(BuildContext context) {
    final currentStep = _execController.currentStep;
    final size = MediaQuery.of(context).size;
    
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Semi-transparent backdrop - light enough to see rack through
          GestureDetector(
            onTap: () {}, // Absorb taps
            child: Container(
              color: Colors.black.withOpacity(0.45),
            ),
          ),
          
          // Saturn ring path visualization
          if (currentStep != null && !_showingTopple)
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
            child: _buildHeader(),
          ),
          
          // ROLLING LOG: Instruction list at bottom
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 100,
            left: 16,
            right: 16,
            child: _buildRollingLog(),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI ORGANIZER',
                    style: TextStyle(
                      color: widget.accentColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  Text(
                    _execController.isExecuting ? 'Executing...' : 'Preview Mode',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 11,
                    ),
                  ),
                ],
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
                step: widget.steps[_execController.currentIndex - 1],
                result: _execController.results[_execController.currentIndex - 1],
                isPrevious: true,
                slideProgress: _logSlideController.value,
              ),
            
            // Current step (full size, full opacity)
            if (_execController.currentStep != null)
              _buildLogItem(
                step: _execController.currentStep!,
                result: _execController.currentResult,
                isPrevious: false,
                slideProgress: 0,
              ),
          ],
        );
      },
    );
  }
  
  Widget _buildLogItem({
    required InstructionStep step,
    ExecutionResult? result,
    required bool isPrevious,
    required double slideProgress,
  }) {
    final opacity = isPrevious ? 0.4 : 1.0;
    final scale = isPrevious ? 0.85 : 1.0;
    
    // Status indicator
    final statusColor = result?.status == ExecutionStatus.completed
        ? widget.accentColor
        : result?.status == ExecutionStatus.skipped
            ? Colors.orange
            : Colors.white.withOpacity(0.5);
    
    final statusIcon = result?.status == ExecutionStatus.completed
        ? Icons.check_circle
        : result?.status == ExecutionStatus.skipped
            ? Icons.skip_next
            : Icons.radio_button_unchecked;
    
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: opacity,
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
              // Status icon
              Icon(statusIcon, color: statusColor, size: isPrevious ? 20 : 24),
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
                                : Icons.arrow_forward,
                            color: widget.accentColor.withOpacity(opacity),
                            size: isPrevious ? 16 : 20,
                          ),
                        ),
                        if (step.actionType != ActionType.remove)
                          _buildSlotChip(step.targetLabel, isSource: false, small: isPrevious),
                        if (step.actionType == ActionType.remove)
                          Text(
                            'REMOVE',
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
                  step.actionType.name.toUpperCase(),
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
  
  Color _getActionColor(ActionType type) {
    switch (type) {
      case ActionType.swap:
        return Colors.blue;
      case ActionType.remove:
        return Colors.red;
      case ActionType.move:
        return widget.accentColor;
    }
  }
  
  Widget _buildBottomControls() {
    final hasMore = _execController.hasMoreSteps;
    final canUndo = _execController.canUndo;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: widget.accentColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // UNDO
          _buildControlButton(
            icon: Icons.undo,
            label: 'UNDO',
            onPressed: canUndo ? _handleUndo : null,
            color: Colors.orange,
          ),
          
          // APPLY (Primary)
          _buildControlButton(
            icon: Icons.play_arrow,
            label: hasMore ? 'APPLY' : 'DONE',
            onPressed: hasMore ? _handleApply : () => widget.onComplete(_getAppliedSteps()),
            color: widget.accentColor,
            isPrimary: true,
          ),
          
          // SKIP / NEXT
          _buildControlButton(
            icon: hasMore ? Icons.skip_next : Icons.check,
            label: hasMore ? 'SKIP' : 'EXIT',
            onPressed: hasMore ? _handleSkip : widget.onCancel,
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
  }) {
    final enabled = onPressed != null;
    
    return GestureDetector(
      onTap: onPressed,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1.0 : 0.35,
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
              Text(
                label,
                style: TextStyle(
                  color: isPrimary ? Colors.black : color,
                  fontWeight: FontWeight.bold,
                  fontSize: isPrimary ? 14 : 11,
                ),
              ),
            ],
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
                    ? 'All recommended changes\nhave been applied.'
                    : 'Organization Complete',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: allApplied ? widget.accentColor : Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Applied: $completedCount  •  Skipped: $skippedCount',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () => widget.onComplete(_getAppliedSteps()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Text(
                    'CLOSE',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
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
/// Draws Saturn ring comet trails for swap/move animations
class OrganizationPathPainter extends CustomPainter {
  final InstructionStep step;
  final double progress;
  final Color accentColor;
  final Matrix4 viewMatrix;
  final double zoom;
  final Offset screenCenter;
  final List<v.Vector3> trailHistory;
  
  OrganizationPathPainter({
    required this.step,
    required this.progress,
    required this.accentColor,
    required this.viewMatrix,
    required this.zoom,
    required this.screenCenter,
    this.trailHistory = const [],
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    if (step.visualMetadata == null) return;
    
    // ============================================================
    // 3D PROJECTED POSITIONS - FRONT FACE CENTER ORIGIN
    // ============================================================
    // FIXED: Animation origin is now CENTER OF FRONT FACE (screenspace appearance)
    // Not the volumetric center or corner, but where the user SEES the box center
    // Tote dimensions: 20" x 15" x 29" (width x height x depth)
    
    final meta = step.visualMetadata!;
    const inch = 25.4;
    const toteWidth = 20 * inch;   // X dimension
    const toteHeight = 15 * inch;  // Y dimension (visual height)
    
    // Calculate FRONT FACE CENTER: position + (width/2, height/2, 0)
    // The Z=0 offset keeps us on the front face (closest to camera)
    final fromFrontCenter = meta.launchPoint + v.Vector3(toteWidth / 2, toteHeight / 2, 0);
    final toFrontCenter = meta.landingPoint + v.Vector3(toteWidth / 2, toteHeight / 2, 0);
    
    final fromScreen = _projectToScreen(fromFrontCenter);
    final toScreen = _projectToScreen(toFrontCenter);
    
    // Calculate arc control point in 3D world space for consistent curve
    // Use front face centers for the midpoint calculation
    v.Vector3 worldMid = (fromFrontCenter + toFrontCenter) * 0.5;
    
    // Arc height scales with distance for visual balance
    final distance = (fromFrontCenter - toFrontCenter).length;
    double arcHeightWorld = 400.0 + (distance * 0.15); // Base 400mm + 15% of distance
    arcHeightWorld = arcHeightWorld.clamp(400.0, 800.0); // Cap at reasonable height
    
    v.Vector3 worldControl = worldMid + v.Vector3(0, -arcHeightWorld, 0); // Arc "upward" (-Y)
    
    final controlScreen = _projectToScreen(worldControl);
    
    // Convert to cubic bezier control points for the 2D path
    final control1 = Offset(
      fromScreen.dx + (controlScreen.dx - fromScreen.dx) * 0.66,
      fromScreen.dy + (controlScreen.dy - fromScreen.dy) * 0.66,
    );
    final control2 = Offset(
      toScreen.dx + (controlScreen.dx - toScreen.dx) * 0.66,
      toScreen.dy + (controlScreen.dy - toScreen.dy) * 0.66,
    );
    
    // Draw in order: glow, path, object, endpoints
    _drawPathGlow(canvas, fromScreen, toScreen, control1, control2);
    _drawAnimatedPath(canvas, fromScreen, toScreen, control1, control2);
    _drawMovingObject(canvas, fromScreen, toScreen, control1, control2);
    _drawEndpoints(canvas, fromScreen, toScreen);
  }
  
  void _drawPathGlow(Canvas canvas, Offset from, Offset to, Offset c1, Offset c2) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    
    final glowPaint = Paint()
      ..shader = ui.Gradient.linear(
        from, to,
        [
          accentColor.withOpacity(0.0),
          accentColor.withOpacity(0.3),
          accentColor.withOpacity(0.3),
          accentColor.withOpacity(0.0),
        ],
        [0.0, 0.2, 0.8, 1.0],
      )
      ..strokeWidth = 40
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    
    canvas.drawPath(path, glowPaint);
  }
  
  void _drawAnimatedPath(Canvas canvas, Offset from, Offset to, Offset c1, Offset c2) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    
    final metrics = path.computeMetrics().first;
    final totalLength = metrics.length;
    
    // FIXED: Slower animated dash pattern - removed multiplier
    const dashLen = 30.0;
    const gapLen = 20.0;
    final offset = progress * (dashLen + gapLen); // Removed * 4 for slower movement
    
    final dashPaint = Paint()
      ..color = accentColor.withOpacity(0.7)
      ..strokeWidth = 3.5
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
  
  void _drawMovingObject(Canvas canvas, Offset from, Offset to, Offset c1, Offset c2) {
    // Smooth eased progress along the path
    final easedProgress = Curves.easeInOutCubic.transform(progress);
    final pos = _cubicBezier(from, c1, c2, to, easedProgress);
    
    // Generate trail (15 points behind current position)
    final trailHistory = <Offset>[];
    for (int i = 0; i < 15; i++) {
      final trailT = (easedProgress - i * 0.03).clamp(0.0, 1.0);
      trailHistory.add(_cubicBezier(from, c1, c2, to, trailT));
    }
    
    // Draw comet trail
    _drawOriginalCometTrail(canvas, trailHistory);
    
    // Draw object outer glow
    canvas.drawCircle(pos, 28, Paint()
      ..color = accentColor.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    
    // Draw white core
    canvas.drawCircle(pos, 14, Paint()..color = Colors.white);
    
    // Draw box icon
    final boxRect = Rect.fromCenter(center: pos, width: 20, height: 18);
    canvas.drawRect(boxRect, Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
  }
  
  /// ORIGINAL COMET TRAIL STYLE - restored from working implementation
  /// Uses proper tapering, gradient opacity, and bezier smoothing
  void _drawOriginalCometTrail(Canvas canvas, List<Offset> history) {
    if (history.length < 2) return;
    
    const maxWidth = 12.0;
    
    // 1. Draw outer glow trail first
    final glowPath = Path();
    glowPath.moveTo(history.first.dx, history.first.dy);
    for (int i = 1; i < history.length; i++) {
      final prev = history[i - 1];
      final curr = history[i];
      final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
      glowPath.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    
    final glowPaint = Paint()
      ..shader = ui.Gradient.linear(
        history.first,
        history.last,
        [accentColor.withOpacity(0.4), accentColor.withOpacity(0.0)],
      )
      ..strokeWidth = maxWidth * 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(glowPath, glowPaint);
    
    // 2. Draw tapering segments (100% width at head -> 10% at tail)
    for (int i = 0; i < history.length - 1; i++) {
      final start = history[i];
      final end = history[i + 1];
      
      final progress = i / (history.length - 1);
      final taper = 1.0 - (progress * 0.9); // 1.0 -> 0.1
      final opacity = (1.0 - progress).clamp(0.0, 1.0);
      
      final segmentPaint = Paint()
        ..color = accentColor.withOpacity(opacity * 0.8)
        ..strokeWidth = maxWidth * taper
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      
      canvas.drawLine(start, end, segmentPaint);
    }
    
    // 3. Draw bright head glow
    final head = history.first;
    final outerGlow = Paint()
      ..color = accentColor.withOpacity(0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(head, maxWidth * 0.8, outerGlow);
    
    final corePaint = Paint()..color = Colors.white.withOpacity(0.9);
    canvas.drawCircle(head, maxWidth * 0.25, corePaint);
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
