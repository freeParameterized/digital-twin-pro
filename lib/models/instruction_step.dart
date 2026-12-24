import 'dart:convert';
import 'package:vector_math/vector_math_64.dart' as v;

/// ACTION TYPES for AI recommendations
enum ActionType {
  swap,   // Exchange two totes
  remove, // Remove a tote (topple animation)
  move,   // Move tote to empty slot
  merge,  // Pour source (donor) into target (survivor), destroy donor, dock survivor
}

/// Weight class the planner uses for "heavy below" ordering.
enum WeightClass { light, medium, heavy }

WeightClass? weightClassFromString(String? s) {
  switch (s?.toLowerCase().trim()) {
    case 'light':
      return WeightClass.light;
    case 'medium':
      return WeightClass.medium;
    case 'heavy':
      return WeightClass.heavy;
  }
  return null;
}

/// INSTRUCTION STEP MODEL
/// 
/// Structured representation of an AI recommendation step.
/// Prepared for Firebase serialization with visual metadata for replay consistency.
class InstructionStep {
  final String id;
  final ActionType actionType;
  final String sourceId;
  final String? targetId; // Null for REMOVE actions
  final String sourceLabel;
  final String targetLabel;
  final String description;
  final VisualMetadata? visualMetadata;
  final DateTime createdAt;

  
  // Firebase execution tracking fields
  final bool isApplied;
  final DateTime? timestamp; // When executed
  final String? executionLog; // Audit trail

  // Explicit slots (row 0 = TOP shelf). Null = unknown / floor. Set by the
  // deterministic sorter so execution never reverse-engineers a slot from
  // animation coordinates.
  final int? sourceRow, sourceCol;
  final int? targetRow, targetCol;
  /// MERGE: where the surviving tote should dock (AI recommendation; the
  /// user may override it while the tote hovers).
  final int? dockRow, dockCol;
  /// Planner annotations (per plan, not persisted on the tote).
  final WeightClass? weightClass;
  final String? category;

  bool get hasDock => dockRow != null && dockCol != null;
  
  InstructionStep({
    required this.id,
    required this.actionType,
    required this.sourceId,
    this.targetId,
    required this.sourceLabel,
    required this.targetLabel,
    required this.description,
    this.visualMetadata,
    DateTime? createdAt,
    this.isApplied = false,
    this.timestamp,
    this.executionLog,
    this.sourceRow,
    this.sourceCol,
    this.targetRow,
    this.targetCol,
    this.dockRow,
    this.dockCol,
    this.weightClass,
    this.category,
  }) : createdAt = createdAt ?? DateTime.now();
  
  /// Create from JSON (Firebase/Firestore)
  factory InstructionStep.fromJson(Map<String, dynamic> json) {
    return InstructionStep(
      id: json['id'] as String,
      actionType: ActionType.values.firstWhere(
        (e) => e.name == json['actionType'],
        orElse: () => ActionType.move,
      ),
      sourceId: json['sourceId'] as String,
      targetId: json['targetId'] as String?,
      sourceLabel: json['sourceLabel'] as String,
      targetLabel: json['targetLabel'] as String? ?? '',
      description: json['description'] as String,
      visualMetadata: json['visualMetadata'] != null
          ? VisualMetadata.fromJson(json['visualMetadata'] as Map<String, dynamic>)
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      isApplied: json['isApplied'] as bool? ?? false,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : null,
      executionLog: json['executionLog'] as String?,
      sourceRow: json['sourceRow'] as int?,
      sourceCol: json['sourceCol'] as int?,
      targetRow: json['targetRow'] as int?,
      targetCol: json['targetCol'] as int?,
      dockRow: json['dockRow'] as int?,
      dockCol: json['dockCol'] as int?,
      weightClass: weightClassFromString(json['weightClass'] as String?),
      category: json['category'] as String?,
    );
  }
  
  /// Convert to JSON for Firebase/Firestore
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'actionType': actionType.name,
      'sourceId': sourceId,
      'targetId': targetId,
      'sourceLabel': sourceLabel,
      'targetLabel': targetLabel,
      'description': description,
      'visualMetadata': visualMetadata?.toJson(),
      'createdAt': createdAt.toIso8601String(),
      'isApplied': isApplied,
      'timestamp': timestamp?.toIso8601String(),
      'executionLog': executionLog,
      'sourceRow': sourceRow,
      'sourceCol': sourceCol,
      'targetRow': targetRow,
      'targetCol': targetCol,
      'dockRow': dockRow,
      'dockCol': dockCol,
      'weightClass': weightClass?.name,
      'category': category,
    };
  }
  
  /// Create a copy with modifications
  InstructionStep copyWith({
    String? id,
    ActionType? actionType,
    String? sourceId,
    String? targetId,
    String? sourceLabel,
    String? targetLabel,
    String? description,
    VisualMetadata? visualMetadata,
    bool? isApplied,
    DateTime? timestamp,
    String? executionLog,
    int? sourceRow,
    int? sourceCol,
    int? targetRow,
    int? targetCol,
    int? dockRow,
    int? dockCol,
    WeightClass? weightClass,
    String? category,
  }) {
    return InstructionStep(
      id: id ?? this.id,
      actionType: actionType ?? this.actionType,
      sourceId: sourceId ?? this.sourceId,
      targetId: targetId ?? this.targetId,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      targetLabel: targetLabel ?? this.targetLabel,
      description: description ?? this.description,
      visualMetadata: visualMetadata ?? this.visualMetadata,
      createdAt: createdAt,
      isApplied: isApplied ?? this.isApplied,
      timestamp: timestamp ?? this.timestamp,
      executionLog: executionLog ?? this.executionLog,
      sourceRow: sourceRow ?? this.sourceRow,
      sourceCol: sourceCol ?? this.sourceCol,
      targetRow: targetRow ?? this.targetRow,
      targetCol: targetCol ?? this.targetCol,
      dockRow: dockRow ?? this.dockRow,
      dockCol: dockCol ?? this.dockCol,
      weightClass: weightClass ?? this.weightClass,
      category: category ?? this.category,
    );
  }
  
  /// Mark step as applied with timestamp and log
  InstructionStep markApplied({String? log}) {
    return copyWith(
      isApplied: true,
      timestamp: DateTime.now(),
      executionLog: log ?? 'Applied at ${DateTime.now().toIso8601String()}',
    );
  }
  
  @override
  String toString() => 'InstructionStep($actionType: $sourceLabel → $targetLabel)';
}

/// VISUAL METADATA
/// 
/// Stores calculated physics endpoints so replays look identical.
/// Captures random seeds and trajectory parameters.
class VisualMetadata {
  final v.Vector3 launchPoint;
  final v.Vector3 landingPoint;
  final double landingAngle; // 20-80 degrees
  final double lidOffsetX;
  final double lidOffsetZ;
  final bool lidFaceUp;
  final int randomSeed;
  final List<v.Vector3>? bezierControlPoints;
  
  VisualMetadata({
    required this.launchPoint,
    required this.landingPoint,
    required this.landingAngle,
    required this.lidOffsetX,
    required this.lidOffsetZ,
    required this.lidFaceUp,
    required this.randomSeed,
    this.bezierControlPoints,
  });
  
  factory VisualMetadata.fromJson(Map<String, dynamic> json) {
    return VisualMetadata(
      launchPoint: _vector3FromJson(json['launchPoint']),
      landingPoint: _vector3FromJson(json['landingPoint']),
      landingAngle: (json['landingAngle'] as num).toDouble(),
      lidOffsetX: (json['lidOffsetX'] as num).toDouble(),
      lidOffsetZ: (json['lidOffsetZ'] as num).toDouble(),
      lidFaceUp: json['lidFaceUp'] as bool,
      randomSeed: json['randomSeed'] as int,
      bezierControlPoints: json['bezierControlPoints'] != null
          ? (json['bezierControlPoints'] as List)
              .map((e) => _vector3FromJson(e))
              .toList()
          : null,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'launchPoint': _vector3ToJson(launchPoint),
      'landingPoint': _vector3ToJson(landingPoint),
      'landingAngle': landingAngle,
      'lidOffsetX': lidOffsetX,
      'lidOffsetZ': lidOffsetZ,
      'lidFaceUp': lidFaceUp,
      'randomSeed': randomSeed,
      'bezierControlPoints': bezierControlPoints?.map(_vector3ToJson).toList(),
    };
  }
  
  static v.Vector3 _vector3FromJson(Map<String, dynamic> json) {
    return v.Vector3(
      (json['x'] as num).toDouble(),
      (json['y'] as num).toDouble(),
      (json['z'] as num).toDouble(),
    );
  }
  
  static Map<String, dynamic> _vector3ToJson(v.Vector3 v) {
    return {'x': v.x, 'y': v.y, 'z': v.z};
  }
}

/// EXECUTION RESULT
/// 
/// Tracks the outcome of executing an instruction step.
enum ExecutionStatus { pending, executing, completed, skipped, undone }

class ExecutionResult {
  final InstructionStep step;
  final ExecutionStatus status;
  final DateTime? executedAt;
  final String? errorMessage;
  
  ExecutionResult({
    required this.step,
    required this.status,
    this.executedAt,
    this.errorMessage,
  });
  
  ExecutionResult copyWith({ExecutionStatus? status, DateTime? executedAt}) {
    return ExecutionResult(
      step: step,
      status: status ?? this.status,
      executedAt: executedAt ?? this.executedAt,
      errorMessage: errorMessage,
    );
  }
}
