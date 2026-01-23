import 'tote.dart';

/// Represents the physical shelf structure (5x5 grid by default)
class Shelf {
  final int rows;
  final int cols;
  final Map<String, Tote> totes; // Key: "${row}_${col}"

  Shelf({
    this.rows = 5,
    this.cols = 5,
    Map<String, Tote>? totes,
  }) : totes = totes ?? {};

  /// Get tote at specific row/col
  Tote? getTote(int row, int col) {
    return totes['${row}_$col'];
  }

  /// Place tote at position (removes from old position if exists)
  void placeTote(Tote tote, int row, int col) {
    // Remove from old position
    final oldKey = '${tote.row}_${tote.col}';
    if (totes.containsKey(oldKey) && totes[oldKey]!.id == tote.id) {
      totes.remove(oldKey);
    }

    // Place at new position
    final newKey = '${row}_$col';
    final existingTote = totes[newKey];
    if (existingTote != null && existingTote.id != tote.id) {
      // Swap positions
      existingTote.row = tote.row;
      existingTote.col = tote.col;
      totes['${tote.row}_${tote.col}'] = existingTote;
    }

    tote.row = row;
    tote.col = col;
    totes[newKey] = tote;
  }

  /// Remove tote from position
  void removeTote(int row, int col) {
    totes.remove('${row}_$col');
  }
  
  /// ATOMIC SWAP HELPER: Set tote at position WITHOUT auto-swap logic
  /// Use this when manually managing a swap operation
  void setToteDirectly(Tote tote, int row, int col) {
    // Just remove from old key and set at new key - no swap logic
    final oldKey = '${tote.row}_${tote.col}';
    if (totes.containsKey(oldKey) && totes[oldKey]!.id == tote.id) {
      totes.remove(oldKey);
    }
    
    // Update tote position
    tote.row = row;
    tote.col = col;
    
    // Set directly at new position
    final newKey = '${row}_$col';
    totes[newKey] = tote;
  }
  
  /// ATOMIC SWAP: Swap two totes' positions atomically
  void swapTotes(Tote toteA, int rowA, int colA, Tote toteB, int rowB, int colB) {
    // 1. Remove both from their current positions
    totes.remove('${toteA.row}_${toteA.col}');
    totes.remove('${toteB.row}_${toteB.col}');
    
    // 2. Update model positions
    toteA.row = rowA;
    toteA.col = colA;
    toteB.row = rowB;
    toteB.col = colB;
    
    // 3. Place both at new positions
    totes['${rowA}_$colA'] = toteA;
    totes['${rowB}_$colB'] = toteB;
  }

  /// Get all totes as list
  List<Tote> getAllTotes() {
    return totes.values.toList();
  }

  /// Check if position is occupied
  bool isOccupied(int row, int col) {
    return totes.containsKey('${row}_$col');
  }

  /// Validate coordinates (0-based indexing to match List loops in Canvas)
  bool isValidPosition(int row, int col) {
    return row >= 0 && row < rows && col >= 0 && col < cols;
  }
}

