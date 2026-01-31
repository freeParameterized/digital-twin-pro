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

  void placeTote(Tote tote, int row, int col) {
    // SAFETY: Don't place floor totes on shelf
    if (row < 0 || col < 0) return;
    
    // Position validation
    if (row >= rows || col >= cols) return;

    // Remove from any existing position in this shelf map
    totes.removeWhere((key, t) => t.id == tote.id);

    // Place at new position
    final newKey = '${row}_$col';
    
    // Update model coordinates
    tote.row = row;
    tote.col = col;
    
    totes[newKey] = tote;
  }

  /// Remove tote from position
  void removeTote(int row, int col) {
    totes.remove('${row}_$col');
  }
  
  void setToteDirectly(Tote tote, int row, int col) {
    if (row < 0 || col < 0 || row >= rows || col >= cols) return;
    
    // Remove current
    totes.removeWhere((key, t) => t.id == tote.id);
    
    // Update model
    tote.row = row;
    tote.col = col;
    
    // Set map
    totes['${row}_$col'] = tote;
  }
  
  void swapTotes(Tote toteA, int rowA, int colA, Tote toteB, int rowB, int colB) {
    // Remove both
    totes.removeWhere((key, t) => t.id == toteA.id || t.id == toteB.id);
    
    // Update models
    toteA.row = rowA;
    toteA.col = colA;
    toteB.row = rowB;
    toteB.col = colB;
    
    // Set map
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

