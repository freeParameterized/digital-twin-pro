import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

/// LIVING INVENTORY: Lightweight particle data for rendering
/// (Separate from full EmojiParticle model for decoupling)
class EmojiParticleData {
  final String char;
  final Vector3 pos; // Relative to tote center
  
  EmojiParticleData({required this.char, required this.pos});
}

/// BETA LAUNCH: SlotState manages the evolution history of a physical slot
/// 
/// Tracks which boxes have occupied or merged into a slot over time.
/// Enables the Composite ID system: A1 -> A3 -> A3-4 as boxes move/merge.
/// 
/// EVOLVING IDENTITY LOGIC:
/// - Initial: A1 (Slot A with Box 1)
/// - Box 3 moves in: A3 (Slot A now has Box 3)
/// - Box 4 merges: A3-4 (Slot A has Boxes 3 and 4)
/// - Box returns home with new contents: A1_3-4 (shows history)
/// 
/// EDGE CASES HANDLED:
/// - Label Overflow: 4+ boxes truncated with ellipsis
/// - Un-merge: Supports removing individual boxes from merged state
/// - Move Back: Tracks if box returns to home slot
class SlotState {
  final int row;
  final int col;
  final List<int> initialBoxIds; // Original box(es) at initialization
  List<int> containedBoxIds; // Current box(es) in this slot
  bool _isDirty = false; // Visual flag: contents differ from initial state
  
  // UNDO PATH: Track merge history for un-merge support
  List<List<int>> _mergeHistory = [];
  
  // EVOLUTION TRACKING: What boxes have passed through this slot
  List<int> _evolutionHistory = [];
  
  SlotState({
    required this.row,
    required this.col,
    List<int>? initialBoxIds,
    List<int>? containedBoxIds,
  }) : initialBoxIds = initialBoxIds ?? [],
       containedBoxIds = containedBoxIds ?? [] {
    // Initialize merge history with starting state
    if (this.containedBoxIds.isNotEmpty) {
      _mergeHistory.add(List.from(this.containedBoxIds));
      _evolutionHistory = List.from(this.containedBoxIds);
    }
  }
  
  /// Check if slot contents have changed from initial configuration
  bool get isDirty {
    if (_isDirty) return true;
    return !listEquals(containedBoxIds, initialBoxIds);
  }
  
  /// Check if box has returned to its home slot
  bool get isBackHome => listEquals(containedBoxIds, initialBoxIds) && containedBoxIds.length == 1;
  
  /// Check if this slot has an evolution history (boxes have moved through)
  bool get hasEvolutionHistory => _evolutionHistory.length > initialBoxIds.length;
  
  /// Check if this slot has merged boxes (multiple boxes)
  bool get isMerged => containedBoxIds.length > 1;
  
  /// Check if label would overflow (4+ boxes)
  bool get hasLabelOverflow => containedBoxIds.length > 3;
  
  /// Get box count for UI display
  int get boxCount => containedBoxIds.length;
  
  /// Get evolution history for A1_3-4 style labels
  List<int> get evolutionHistory => List.unmodifiable(_evolutionHistory);
  
  /// Force dirty flag (e.g., after a swap even if box returns home)
  void markDirty() => _isDirty = true;
  
  /// Clear dirty flag (e.g., after user acknowledges change)
  void clearDirty() => _isDirty = false;
  
  /// Add a box to this slot (move or merge)
  void addBox(int boxId) {
    if (!containedBoxIds.contains(boxId)) {
      // Save current state for undo
      _mergeHistory.add(List.from(containedBoxIds));
      containedBoxIds.add(boxId);
      _isDirty = true;
      
      // Track evolution history
      if (!_evolutionHistory.contains(boxId)) {
        _evolutionHistory.add(boxId);
      }
    }
  }
  
  /// Remove a box from this slot (un-merge)
  void removeBox(int boxId) {
    if (containedBoxIds.remove(boxId)) {
      _mergeHistory.add(List.from(containedBoxIds));
      _isDirty = true;
    }
  }
  
  /// Replace all boxes with a single box (move, no merge)
  void setBox(int boxId) {
    _mergeHistory.add(List.from(containedBoxIds));
    containedBoxIds = [boxId];
    _isDirty = !listEquals(containedBoxIds, initialBoxIds);
    
    // Track evolution
    if (!_evolutionHistory.contains(boxId)) {
      _evolutionHistory.add(boxId);
    }
  }
  
  /// UNDO PATH: Revert to previous merge state
  bool canUndo() => _mergeHistory.length > 1;
  
  void undo() {
    if (_mergeHistory.length > 1) {
      _mergeHistory.removeLast(); // Remove current state
      containedBoxIds = List.from(_mergeHistory.last);
      _isDirty = !listEquals(containedBoxIds, initialBoxIds);
    }
  }
  
  /// UNDO PATH: Un-merge specific box (remove from merged state)
  int? unmergeBox(int boxId) {
    if (containedBoxIds.contains(boxId) && containedBoxIds.length > 1) {
      removeBox(boxId);
      return boxId;
    }
    return null;
  }
  
  /// Reset to initial state (move back home)
  void resetToInitial() {
    _mergeHistory.add(List.from(containedBoxIds));
    containedBoxIds = List.from(initialBoxIds);
    _isDirty = false;
  }
  
  /// Get the slot letter (A, B, C...)
  String get slotLetter {
    if (row < 0) return "F"; // Floor slot indicator
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    return row < letters.length ? letters[row] : 'Z${row - letters.length + 1}';
  }
  
  /// DEBUG: Get raw state string for debugger overlay
  String get debugString => '${slotLetter}[$row,$col]: ${containedBoxIds.join(",")} ${isDirty ? "⚠" : "✓"} evo:[${_evolutionHistory.join(",")}]';
}

/// Generate an evolved Composite ID tag based on slot history
/// 
/// EVOLVING IDENTITY LOGIC:
/// - Initial, unchanged: A1 (simple - Slot A with Box 1)
/// - Box moved in: A3 (Slot A now has Box 3)
/// - Boxes merged: A3-4 (Slot A has Boxes 3 AND 4)
/// - Underscore for evolved: A_3-4-5
/// - Box returns home with history: A1_3-4 (shows what passed through)
/// 
/// LABEL OVERFLOW HANDLING:
/// - 1-3 boxes: Show all (A_3-4-5)
/// - 4+ boxes: Truncate with count (A_3-4+2)
/// - This prevents UI overflow while preserving information
String generateEvolvedTag(String slotLetter, List<int> currentBoxes, List<int> initialBoxes, {List<int>? evolutionHistory}) {
  // Edge case: empty slot
  if (currentBoxes.isEmpty) {
    return '${slotLetter}∅'; // Empty slot indicator
  }
  
  // Simple case: nothing has changed, single box, no evolution history
  bool isOriginal = listEquals(currentBoxes, initialBoxes) && currentBoxes.length == 1;
  bool hasHistory = evolutionHistory != null && evolutionHistory.length > initialBoxes.length;
  
  if (isOriginal && !hasHistory) {
    return '$slotLetter${currentBoxes.first}';
  }
  
  // LABEL OVERFLOW: Handle 4+ boxes with truncation
  String boxString;
  if (currentBoxes.length > 3) {
    // Show first 2 boxes + count: A_3-4+5 (meaning 5 more boxes)
    final shown = currentBoxes.take(2).join('-');
    final remaining = currentBoxes.length - 2;
    boxString = '$shown+$remaining';
  } else {
    boxString = currentBoxes.join('-');
  }
  
  // A1_3-4 LOGIC: Box returned home but has evolution history
  // Shows that box was away and interacted with other boxes
  if (isOriginal && hasHistory) {
    // Get non-original boxes from history
    List<int> historyBoxes = evolutionHistory!
        .where((id) => !initialBoxes.contains(id))
        .toList();
    
    if (historyBoxes.isNotEmpty) {
      String historyStr = historyBoxes.length > 2
          ? '${historyBoxes.take(2).join("-")}+${historyBoxes.length - 2}'
          : historyBoxes.join('-');
      return '${slotLetter}${currentBoxes.first}_$historyStr';
    }
  }
  
  // Use underscore separator for evolved multi-box tags
  if (currentBoxes.length > 1 || !listEquals(currentBoxes, initialBoxes)) {
    return '${slotLetter}_$boxString';
  }
  
  return '$slotLetter$boxString';
}

/// Generate full (non-truncated) tag for tooltips/debug
String generateFullEvolvedTag(String slotLetter, List<int> currentBoxes) {
  if (currentBoxes.isEmpty) return '${slotLetter}∅';
  if (currentBoxes.length == 1) return '$slotLetter${currentBoxes.first}';
  return '${slotLetter}_${currentBoxes.join("-")}';
}

/// Calculate dynamic zoom level based on evolved tag length
/// 
/// Longer tags (e.g., A1_3-4-5) need wider zoom to stay visible
double calculateDynamicZoom(String evolvedTag, {double baseZoom = 0.75}) {
  final tagLength = evolvedTag.length;
  
  // Base zoom for short tags (A1, B2)
  if (tagLength <= 2) return baseZoom;
  
  // Gradually widen zoom for longer tags
  // Each extra character reduces zoom by ~3%
  double zoomReduction = (tagLength - 2) * 0.03;
  return (baseZoom - zoomReduction).clamp(0.45, baseZoom);
}

/// EVOLVING COMPOSITE ID: FocusTarget bridges physical position and evolved label
/// 
/// Context: The camera targets physical slots, but the display represents logical states.
/// 
/// Initial State: A1 = Slot A with Box 1 (unmoved)
/// Dynamic Evolution:
/// - If Box 3 moves to Slot A: Label becomes A3
/// - If Box 4 merges into Slot A: Label becomes A3-4
/// 
/// Visual Hierarchy:
/// - Slot Letter (A) = Primary anchor (larger/bold)
/// - Box History (3-4) = Dynamic suffix
class FocusTarget {
  final Vector3 physicalPosition;
  final String label; // Evolved label: "A1", "A3", "A_3-4", etc.
  final String slotLetter; // Primary anchor: "A", "B", "C"
  final String boxSuffix; // Dynamic suffix: "1", "3-4", "3-4-5"
  final double zoomLevel; // Dynamic zoom based on label length
  final Vector3 wanderOffset; // Camera offset for contextual awareness
  final String? toteId; // Reference to the actual tote
  final int slotRow; // Physical slot row
  final int slotCol; // Physical slot column
  final List<int> containedBoxIds; // Current boxes in slot
  final bool isDirty; // Visual "dirty flag" - contents changed from initial
  
  FocusTarget({
    required this.physicalPosition,
    required this.label,
    required this.slotLetter,
    required this.boxSuffix,
    this.zoomLevel = 0.75,
    Vector3? wanderOffset,
    this.toteId,
    this.slotRow = 0,
    this.slotCol = 0,
    this.containedBoxIds = const [],
    this.isDirty = false,
  }) : wanderOffset = wanderOffset ?? Vector3(-2.5 * 25.4, 0, 0); // 2.5" left wander
  
  /// Factory: Create FocusTarget from SlotState with full evolution support
  factory FocusTarget.fromSlotState({
    required SlotState slotState,
    required Vector3 position,
    String? toteId,
    double baseZoom = 0.75,
  }) {
    // Generate evolved tag
    final evolvedTag = generateEvolvedTag(
      slotState.slotLetter,
      slotState.containedBoxIds,
      slotState.initialBoxIds,
    );
    
    // Parse slot letter and suffix
    String slotLetter = slotState.slotLetter;
    String boxSuffix = '';
    
    if (evolvedTag.contains('_')) {
      // Evolved format: A_3-4
      boxSuffix = evolvedTag.split('_').last;
    } else if (evolvedTag.length > 1) {
      // Simple format: A1
      boxSuffix = evolvedTag.substring(1);
    }
    
    // Calculate dynamic zoom based on tag length
    final dynamicZoom = calculateDynamicZoom(evolvedTag, baseZoom: baseZoom);
    
    return FocusTarget(
      physicalPosition: position,
      label: evolvedTag,
      slotLetter: slotLetter,
      boxSuffix: boxSuffix,
      zoomLevel: dynamicZoom,
      toteId: toteId,
      slotRow: slotState.row,
      slotCol: slotState.col,
      containedBoxIds: List.from(slotState.containedBoxIds),
      isDirty: slotState.isDirty,
    );
  }
  
  /// Factory: Create simple FocusTarget from slot coordinates (backward compatible)
  factory FocusTarget.fromSlot({
    required int row,
    required int col,
    required Vector3 position,
    int boxId = 1,
    String? toteId,
    double zoomLevel = 0.75,
    bool isDirty = false,
  }) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    String slotLetter = row < letters.length ? letters[row] : 'Z${row - letters.length + 1}';
    String label = '$slotLetter$boxId';
    String boxSuffix = '$boxId';
    
    return FocusTarget(
      physicalPosition: position,
      label: label,
      slotLetter: slotLetter,
      boxSuffix: boxSuffix,
      zoomLevel: zoomLevel,
      toteId: toteId,
      slotRow: row,
      slotCol: col,
      containedBoxIds: [boxId],
      isDirty: isDirty,
    );
  }
  
  /// Calculate camera target position with contextual "wander" effect
  /// 
  /// The wander offset shifts camera slightly left, allowing viewport to 
  /// "wander" into world space on the right side. This ensures the user 
  /// sees contextual environment (racks/adjacent slots) to stay oriented.
  Vector3 getCameraTarget() {
    return physicalPosition + wanderOffset;
  }
  
  /// Get the center position for label rendering (targets the label, not just slot)
  Vector3 getLabelPosition() {
    return physicalPosition;
  }
  
  /// Check if this target represents an evolved state (moved/merged boxes)
  bool get isEvolved => containedBoxIds.length > 1 || isDirty;
  
  /// Check if label is long enough to need wider zoom
  bool get needsWiderZoom => label.length > 3;
}

class Projection3D {
  static const double inch = 25.4;
  static const double rackFaceDepth = 32 * inch;
  static const double virtualPlaneZ = -20 * inch; // Dragging plane 20" IN FRONT of rack

  /// Converts a 3D point in world space to a 2D point on screen
  static Offset project(Vector3 point, Matrix4 viewMatrix, double scale, Offset center) {
    Vector3 rotated = viewMatrix.transformed3(point);
    return Offset(
      (rotated.x * scale) + center.dx,
      (rotated.y * scale) + center.dy
    );
  }

  /// Projects a screen point onto a specific 3D Axis (constrained line).
  /// Returns the distance along that axis from the origin.
  static double raycastToAxis(Offset screenPos, Matrix4 viewMat, Offset center, double zoom, Vector3 axisOrigin, Vector3 axisDir) {
    Matrix4 invView = Matrix4.inverted(viewMat);
    double x = (screenPos.dx - center.dx) / zoom;
    double y = (screenPos.dy - center.dy) / zoom;
    
    // Create a ray from the camera through the screen point
    Vector3 rayStart = invView.transformed3(Vector3(x, y, -1000));
    Vector3 rayEnd = invView.transformed3(Vector3(x, y, 1000));
    Vector3 rayDirection = (rayEnd - rayStart).normalized();

    // Find the closest point on the line (axisOrigin + t * axisDir) to the ray
    // Using standard ray-line shortest distance algorithm
    Vector3 w0 = rayStart - axisOrigin;
    double a = rayDirection.dot(rayDirection); // 1.0
    double b = rayDirection.dot(axisDir);
    double c = axisDir.dot(axisDir); // 1.0
    double d = rayDirection.dot(w0);
    double e = axisDir.dot(w0);

    double denom = a * c - b * b;
    if (denom.abs() < 1e-6) return 0.0;

    double t = (a * e - b * d) / denom;
    return t;
  }

  /// Projects screen point onto a flat 3D plane (Z = constant)
  static Vector3 unprojectToPlane(Offset screenPos, Matrix4 viewMat, Offset center, double zoom, double planeZ) {
    Matrix4 invView = Matrix4.inverted(viewMat);
    double x = (screenPos.dx - center.dx) / zoom;
    double y = (screenPos.dy - center.dy) / zoom;

    Vector3 rayStart = invView.transformed3(Vector3(x, y, -2000));
    Vector3 rayEnd = invView.transformed3(Vector3(x, y, 2000));
    Vector3 rayDir = (rayEnd - rayStart).normalized();

    if (rayDir.z.abs() < 1e-5) return Vector3.zero(); 
    double t = (planeZ - rayStart.z) / rayDir.z;
    
    return rayStart + (rayDir * t);
  }

  static Matrix4 getIsoMatrix() {
    Matrix4 m = Matrix4.identity();
    m.rotateX(pi / 5); 
    m.rotateY(pi / 4); 
    return m;
  }

  static Matrix4 getFrontMatrix() {
    return Matrix4.identity();
  }
}

class Box3D {
  Vector3 position;
  Vector3 size; 
  Color color;
  Color lidColor; // PRO: Support distinct lid colors
  String style; // 'box' or 'trapezoid'
  bool isXrayMode;
  bool isGhost; 
  bool isSelected;
  bool isOrphaned; // FIX: Floor tote marker
  String? id; 
  String? photoPath;
  ui.Image? textureImage; 
  List<double>? tapeAngles;
  
  // LIVING INVENTORY: Particle data for bouncing emojis
  List<EmojiParticleData> particles;
  String displayAlias; // For label rendering

  Box3D({
    required this.position, 
    required this.size, 
    required this.color,
    this.lidColor = const Color(0xFFFFEB3B),
    this.style = 'box',
    this.isXrayMode = false,
    this.isGhost = false,
    this.isSelected = false,
    this.isOrphaned = false,
    this.id,
    this.photoPath,
    this.textureImage,
    this.tapeAngles,
    this.particles = const [],
    this.displayAlias = '',
  });

  List<Vector3> getCorners({Vector3? overridePos}) {
    Vector3 p = overridePos ?? position;
    double w = size.x;
    double h = size.y;
    double d = size.z;

    if (style == 'trapezoid') {
      Vector3 topCenter = p + Vector3(w / 2, 0, d / 2);
      Vector3 bottomCenter = p + Vector3(w / 2, h, d / 2);
      
      // Top Corners (y=0)
      Vector3 tlf = p;
      Vector3 trf = p + Vector3(w, 0, 0);
      Vector3 trb = p + Vector3(w, 0, d);
      Vector3 tlb = p + Vector3(0, 0, d);

      // Bottom Corners (y=h) - Lerp towards bottomCenter by 20%
      Vector3 blfRaw = p + Vector3(0, h, 0);
      Vector3 brfRaw = p + Vector3(w, h, 0);
      Vector3 brbRaw = p + Vector3(w, h, d);
      Vector3 blbRaw = p + Vector3(0, h, d);

      // Manual lerp: a + (b - a) * t (Vector3.lerp doesn't exist in vector_math)
    Vector3 lerpVec(Vector3 a, Vector3 b, double t) => a + (b - a) * t;
    
    return [
        tlf, // 0: TL front
        trf, // 1: TR front
        lerpVec(brfRaw, bottomCenter, 0.20), // 2: BR front
        lerpVec(blfRaw, bottomCenter, 0.20), // 3: BL front
        tlb, // 4: TL back
        trb, // 5: TR back
        lerpVec(brbRaw, bottomCenter, 0.20), // 6: BR back
        lerpVec(blbRaw, bottomCenter, 0.20), // 7: BL back
      ];
    }

    return [
      p, 
      p + Vector3(w, 0, 0), 
      p + Vector3(w, h, 0), 
      p + Vector3(0, h, 0), 
      p + Vector3(0, 0, d), 
      p + Vector3(w, 0, d), 
      p + Vector3(w, h, d), 
      p + Vector3(0, h, d), 
    ];
  }

  Vector3 getFrontCenter() => position + Vector3(size.x / 2, size.y / 2, 0);
  Vector3 getHandlePivot() => position + Vector3(size.x / 2, size.y, size.z / 2); 
}
