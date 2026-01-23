/// Represents a history log entry for tote movements/updates
class HistoryEntry {
  final String id;
  final String toteId;
  final String action; // 'moved', 'updated', 'created', 'deleted'
  final String description;
  final DateTime timestamp;

  HistoryEntry({
    required this.id,
    required this.toteId,
    required this.action,
    required this.description,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'toteId': toteId,
      'action': action,
      'description': description,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory HistoryEntry.fromMap(Map<String, dynamic> map) {
    return HistoryEntry(
      id: map['id'] as String,
      toteId: map['toteId'] as String,
      action: map['action'] as String,
      description: map['description'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}

