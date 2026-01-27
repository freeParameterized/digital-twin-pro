import 'dart:io';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import 'package:path_provider/path_provider.dart';
import 'tote.dart';
import 'shelf.dart';
import '../services/database_service.dart';

/// State management for the inventory system
/// PLATINUM REFACTOR: Hex IDs, Systematic Aliases, Safe Resizing
class InventoryState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  Shelf _shelf = Shelf(rows: 5, cols: 5);
  String? _selectedToteId;
  List<Tote> _allTotes = [];
  bool _isLoading = true;
  int _currentPhotons = 100; // Power pack level
  static const int maxPhotons = 100;
  
  // Alias counter for systematic naming (A, B, C...)
  int _nextAliasIndex = 0;

  // Global Preferences
  Color defaultBodyColor = const Color(0xFF212121);
  Color defaultLidColor = const Color(0xFFFFEB3B);
  String floorTexture = 'concrete'; // 'void', 'concrete', or 'vinyl'
  String defaultStyle = 'box'; // 'box' for solid wall, 'trapezoid' for nesting bins
  int gridRows = 5;
  int gridCols = 5;
  
  // ==========================================================================
  // DECOUPLED SYSTEMS: Material (Physical) vs Theme (UI Colors)
  // ==========================================================================
  
  // MATERIAL SYSTEM: Physical appearance of racks/frames (Wood/Metal)
  // Does NOT affect UI colors - purely visual for 3D objects
  String materialSystem = 'metal'; // 'metal' or 'wood'
  
  // THEME SYSTEM: UI color palette (Neon/Bluish/Minimalist)
  // Does NOT affect rack material - purely UI colors
  String colorTheme = 'neon'; // 'neon', 'bluish', 'minimalist'
  
  // VISUAL SETTINGS
  bool showLabels = false;   // Default: Labels Off
  bool enableAutoPan = true; // NAV UPDATE: Camera follows selection by default
  bool showInteractiveEmojis = false; // LIVING INVENTORY: Bouncing emoji particles
  bool enableAudio = true; // SNACK SOUND: Toggle for sound effects
  bool forcePanMode = false; // PAN LOCK: Disable drag, always pan
  final List<String> floorToteLog = []; // PERSISTENT LOGGING: Floor tote history
  
  // ==========================================================================
  // PRO MODE: Offline Toggle (Skip AI Calls)
  // ==========================================================================
  bool isProMode = true; // Defaults to ON (AI Enabled)
  
  // EMPTY SLOT SELECTION: For [+] button placement
  // EMPTY SLOT MULTISELECT: List of selected empty slots
  List<Map<String, int>> selectedEmptySlots = []; // [{row: r, col: c}, ...]
  
  // Operation counter for rating popup
  int _operationCount = 0;
  int get operationCount => _operationCount;
  void incrementOperations() {
    _operationCount++;
    notifyListeners();
  }
  
  // ==========================================================================
  // THEME COLOR GETTERS - Based on colorTheme (NOT materialSystem)
  // ==========================================================================
  
  /// Primary accent color based on theme
  Color get accentColor {
    switch (colorTheme) {
      case 'neon': return const Color(0xFF00FF41); // "The Green formerly known as Hacker Green"
      case 'bluish': return const Color(0xFF00D4FF); // Cyan-blue
      case 'minimalist': return const Color(0xFF78909C); // Gray-scale accent
      default: return const Color(0xFF00FF41);
    }
  }
  
  /// Secondary/glow color for VFX
  Color get glowColor {
    switch (colorTheme) {
      case 'neon': return const Color(0xFF00FF41).withOpacity(0.6);
      case 'bluish': return const Color(0xFF00D4FF).withOpacity(0.6);
      case 'minimalist': return const Color(0xFF90A4AE).withOpacity(0.4);
      default: return const Color(0xFF00FF41).withOpacity(0.6);
    }
  }
  
  /// Photon spark color (Macromedia Flash aesthetic)
  Color get sparkColor {
    switch (colorTheme) {
      case 'neon': return const Color(0xFFADFF2F); // Yellow-green spark
      case 'bluish': return const Color(0xFF80DEEA); // Light cyan spark
      case 'minimalist': return const Color(0xFFB0BEC5); // Silver spark
      default: return const Color(0xFFADFF2F);
    }
  }
  
  // ==========================================================================
  // MATERIAL COLOR GETTERS - Based on materialSystem (NOT colorTheme)
  // ==========================================================================
  
  /// Frame/rack color based on material
  Color get frameColor {
    switch (materialSystem) {
      case 'wood': return const Color(0xFF8B5A2B); // Dark wood
      case 'metal': return const Color(0xFF546E7A); // Steel blue-gray
      default: return const Color(0xFF546E7A);
    }
  }
  
  /// Frame highlight for 3D effect
  Color get frameHighlight {
    switch (materialSystem) {
      case 'wood': return const Color(0xFFD4A574); // Light wood grain
      case 'metal': return const Color(0xFF78909C); // Brushed steel
      default: return const Color(0xFF78909C);
    }
  }
  
  // ==========================================================================
  // LEGACY COMPATIBILITY GETTERS
  // ==========================================================================
  
  bool get isMinimalist => colorTheme == 'minimalist';
  Color get bgColor => isMinimalist ? const Color(0xFFF1F3F4) : Colors.black;
  Color get cardColor => isMinimalist ? Colors.white : const Color(0xFF1E1E1E);
  Color get textColor => isMinimalist ? const Color(0xFF202124) : Colors.white;
  
  // ==========================================================================
  // THEME & MATERIAL SETTERS (Decoupled)
  // ==========================================================================
  
  /// Set UI color theme (Neon/Bluish/Minimalist)
  void setColorTheme(String theme) {
    colorTheme = theme;
    notifyListeners();
  }
  
  /// Set physical material (Metal/Wood) - does NOT change UI colors
  void setMaterialSystem(String material) {
    materialSystem = material;
    notifyListeners();
  }
  
  /// Legacy toggle for minimalist mode
  void toggleTheme(bool val) {
    colorTheme = val ? 'minimalist' : 'neon';
    notifyListeners();
  }
  
  void toggleLabels() {
    showLabels = !showLabels;
    notifyListeners();
  }
  
  void toggleAutoPan() {
    enableAutoPan = !enableAutoPan;
    notifyListeners();
  }

  void toggleForcePanMode() {
    forcePanMode = !forcePanMode;
    notifyListeners();
  }

  /// PERSISTENT LOGGING: Write floor tote state to file for debugging
  Future<void> _logFloorTotes(String reason) async {
    final floorTotes = _allTotes.where((t) => t.row < 0).toList();
    final stamp = DateTime.now().toIso8601String();
    final coords = floorTotes
        .map((t) => '${t.displayAlias}@(${t.orphanX?.toStringAsFixed(0)},${t.orphanZ?.toStringAsFixed(0)})')
        .join(', ');
    final entry = '[$stamp] $reason | floorCount=${floorTotes.length} | $coords';
    floorToteLog.add(entry);
    debugPrint('FLOOR LOG: $entry');
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/floor_tote_log.txt');
      await file.writeAsString('$entry\n', mode: FileMode.append);
    } catch (e) {
      debugPrint('FLOOR LOG ERROR: $e');
    }
  }

  // LIVING INVENTORY: Toggle emoji particle mode
  void toggleEmojiMode(bool val) {
    showInteractiveEmojis = val;
    notifyListeners();
  }
  
  // SNACK SOUND: Toggle audio effects
  void toggleAudio(bool val) {
    enableAudio = val;
    notifyListeners();
  }
  
  /// JUICED PHYSICS: Update emoji physics at ~60fps
  /// 
  /// LOW GRAVITY: 1/3 earth gravity for "moon hops"
  /// Physics continues during camera transitions (zero latency)
  void updateEmojiPhysics() {
    if (!showInteractiveEmojis) return;
    
    // LOW GRAVITY: ~1/3 earth gravity for hoppy "moon" feel
    // Standard would be ~-2.4, we use -0.8 for bouncier effect
    v.Vector3 gravity = v.Vector3(0, -0.8, 0);
    
    for (var tote in _allTotes) {
      if (tote.particles.isNotEmpty) {
        tote.updatePhysics(gravity);
      }
    }
    // Note: notifyListeners() is called by the ticker to trigger repaint
  }
  
  // NAV UPDATE: Helper to convert Row Index to Letter (0->A, 1->B)
  String _getRowLetter(int r) {
    const letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    if (r >= letters.length) return "Z${r - letters.length}";
    return letters[r];
  }

  Shelf get shelf => _shelf;
  String? get selectedToteId => _selectedToteId;
  List<Tote> get allTotes => _allTotes;
  bool get isLoading => _isLoading;
  int get currentPhotons => _currentPhotons;

  /// Initialize and load totes from database
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      final totes = await _db.getAllTotes();
      
      if (totes.isEmpty) {
        // First time initialization: Create grid with Hex IDs and Systematic Aliases
        _nextAliasIndex = 0;
        for (int r = 0; r < gridRows; r++) {
          for (int c = 0; c < gridCols; c++) {
            final newTote = Tote(
              row: r, 
              col: c, 
              displayAlias: Tote.generateAlias(_nextAliasIndex++),
              bodyColor: defaultBodyColor, 
              lidColor: defaultLidColor
            );
            await _db.insertTote(newTote);
            _allTotes.add(newTote);
          }
        }
      } else {
        _allTotes = totes;
        // Restore alias counter based on existing totes
        _nextAliasIndex = _allTotes.length;
        
        // DUPLICATE KILLER: Clean up any corruption from previous sessions
        sanitizeInventory();
      }

      // Rebuild shelf from database (sanitizeInventory already does this, but belt-and-suspenders)
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final tote in _allTotes) {
        if (tote.row >= 0 && tote.col >= 0) {
          _shelf.placeTote(tote, tote.row, tote.col);
        }
      }
    } catch (e) {
      debugPrint('CRITICAL DB ERROR: $e');
      // Self-healing: If DB is corrupted, reset to empty state so app doesn't crash
      _allTotes = [];
      _shelf = Shelf(rows: gridRows, cols: gridCols);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Select a tote
  void selectTote(String? toteId) {
    _selectedToteId = toteId;
    notifyListeners();
  }

  /// Create a new tote with Hex ID and Coordinate Alias (A1, B2...)
  Future<void> createTote(int row, int col) async {
    if (_shelf.isOccupied(row, col)) return;

    // NAV UPDATE: Use Coordinate-based Alias (Row Letter + Col Number)
    String alias = "${_getRowLetter(row)}${col + 1}";

    final tote = Tote(
      row: row, 
      col: col, 
      displayAlias: alias, // NAV UPDATE: Location-based alias (A1, B2, etc.)
      style: defaultStyle, // Use global style setting
      bodyColor: defaultBodyColor, 
      lidColor: defaultLidColor
    );
    _shelf.placeTote(tote, row, col);
    await _db.insertTote(tote);
    _allTotes.add(tote);
    notifyListeners();
  }

  /// Set global tote style
  void setGlobalStyle(String style) {
    defaultStyle = style;
    notifyListeners();
  }

  /// Apply current style/colors to ALL existing totes
  Future<void> applyStyleToAllTotes() async {
    for (int i = 0; i < _allTotes.length; i++) {
      _allTotes[i] = _allTotes[i].copyWith(
        bodyColor: defaultBodyColor,
        lidColor: defaultLidColor,
        style: defaultStyle
      );
      await _db.updateTote(_allTotes[i]);
    }
    notifyListeners();
  }

  /// Update a tote
  Future<void> updateTote(Tote tote) async {
    _shelf.placeTote(tote, tote.row, tote.col);
    await _db.updateTote(tote);
    
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) {
      _allTotes[index] = tote;
    }
    
    notifyListeners();
  }

  /// Move a tote to new position
  /// FIX: Optional [floorX] and [floorZ] preserve drop location when moving to floor.
  /// STITCHING: Bypass the moved tote in the linked list so the chain stays intact (no decapitation).
  Future<void> moveTote(Tote tote, int newRow, int newCol, {double? floorX, double? floorZ}) async {
    if (newRow == -1) {
      // FLOOR PARKING: Update the ACTUAL tote in place, but STITCH the rack chain first
      double finalX = floorX ?? tote.orphanX ?? 0.0;
      double finalZ = floorZ ?? tote.orphanZ ?? 0.0;

      final originalId = tote.id;
      final nextId = tote.nextToteId;
      final oldRow = tote.row;
      final oldCol = tote.col;

      // 0. REMOVE FROM SHELF first so the slot becomes empty (prevents "add tote" from breaking)
      if (oldRow >= 0 && oldCol >= 0 && _shelf.isOccupied(oldRow, oldCol)) {
        _shelf.removeTote(oldRow, oldCol);
      }

      // 1. STITCH: Find anyone pointing to this tote and make them point to this tote's next
      final prevTotes = findAllTotesPointingTo(originalId);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: nextId);
        await _db.updateTote(updatedPrev);
        final prevIdx = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIdx != -1) _allTotes[prevIdx] = updatedPrev;
      }

      // 2. DISCONNECT: This tote is now on the floor; it no longer has a 'next' on the rack
      tote.nextToteId = null;
      tote.row = -1;
      tote.col = -1;
      tote.orphanX = finalX;
      tote.orphanZ = finalZ;
      tote.isDocked = false;

      // 3. UPDATE: Persist changes
      await _db.updateTote(tote);
      final index = _allTotes.indexWhere((t) => t.id == originalId);
      if (index != -1) _allTotes[index] = tote;

      final floorCount = _allTotes.where((t) => t.row < 0).length;
      debugPrint("STITCHED FLOOR MOVE: ${tote.displayAlias} moved to floor, bypassed ${prevTotes.length} predecessors. Total floor totes: $floorCount");
      await _logFloorTotes("MOVE_TOTE_FLOOR:${tote.displayAlias}");
      notifyListeners();
      return;
    }

    if (!_shelf.isValidPosition(newRow, newCol)) {
      debugPrint("MOVE REJECTED: Invalid position ($newRow, $newCol)");
      return;
    }

    final oldRow = tote.row;
    final oldCol = tote.col;

    final existingTote = _shelf.getTote(newRow, newCol);
    if (existingTote != null && existingTote.id != tote.id) {
      existingTote.row = oldRow;
      existingTote.col = oldCol;
      await _db.updateTote(existingTote);
    }

    if (oldRow >= 0 && oldCol >= 0) {
      _shelf.removeTote(oldRow, oldCol);
    }

    tote.row = newRow;
    tote.col = newCol;
    tote.isDocked = true;
    _shelf.placeTote(tote, newRow, newCol);
    await _db.updateTote(tote);

    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) _allTotes[index] = tote;

    notifyListeners();
  }
  
  // ==========================================================================
  // ATOMIC SWAP & DUPLICATE KILLER
  // ==========================================================================
  
  /// SANITIZE INVENTORY: Clean up duplicates and position conflicts
  /// Call this on app start or after detecting corruption
  /// STABILIZATION FIX: Memory-safe iteration with List.from
  void sanitizeInventory() {
    // 1. SAFETY SNAPSHOT: Use List.from to prevent concurrent modification errors
    final safeSnapshot = List<Tote>.from(_allTotes);
    final idsToRemove = <String>[];

    for (var t in safeSnapshot) {
      // 2. ABSOLUTE PROTECTION: Never delete floor totes (Sentinel -1)
      if (t.row == -1) continue;

      // 3. Mark for deletion ONLY if truly invalid grid position
      if (!_shelf.isValidPosition(t.row, t.col)) {
        debugPrint("SANITIZE: Marking invalid tote ${t.id} at (${t.row}, ${t.col})");
        idsToRemove.add(t.id);
      }
    }

    // 4. BATCH REMOVE: Perform removal outside the loop
    if (idsToRemove.isNotEmpty) {
      _allTotes.removeWhere((t) => idsToRemove.contains(t.id));

      // 5. DB SYNC: Ensure DB is cleaned too
      for (var id in idsToRemove) {
        _db.deleteTote(id);
      }
      notifyListeners();
    }

    // 6. Rebuild shelf from clean data (only if changes were made)
    if (idsToRemove.isNotEmpty) {
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final tote in _allTotes) {
        if (tote.row >= 0 && tote.col >= 0) {
          _shelf.placeTote(tote, tote.row, tote.col);
        }
      }

      int floorCount = _allTotes.where((t) => t.row == -1).length;
      int rackCount = _allTotes.length - floorCount;
      debugPrint("SANITIZE: Complete. $rackCount on rack, $floorCount on floor, ${_allTotes.length} total.");
    }
  }
  
  /// ATOMIC MOVE: Performs moves/swaps as single transaction
  /// Returns true if successful, false if failed
  bool performAtomicMove({
    required String toteId,
    required int targetRow,
    required int targetCol,
    required int originRow,
    required int originCol,
  }) {
    // 1. Find the REAL master object by ID
    final int movingIndex = _allTotes.indexWhere((t) => t.id == toteId);
    if (movingIndex == -1) {
      debugPrint("ATOMIC MOVE FAILED: Tote $toteId not found");
      return false;
    }
    Tote movingTote = _allTotes[movingIndex];

    // 2. Check if target is occupied by ANOTHER tote
    final int occupantIndex = _allTotes.indexWhere(
      (t) => t.row == targetRow && t.col == targetCol && t.id != toteId
    );

    if (occupantIndex != -1) {
      // ============================================================
      // SWAP LOGIC: Use atomic swapTotes to prevent double-docking
      // ============================================================
      Tote occupant = _allTotes[occupantIndex];
      
      debugPrint("SWAP: ${movingTote.displayAlias}(${movingTote.row},${movingTote.col}) <-> ${occupant.displayAlias}(${occupant.row},${occupant.col})");
      debugPrint("  Moving ${movingTote.displayAlias} -> ($targetRow,$targetCol)");
      debugPrint("  Moving ${occupant.displayAlias} -> ($originRow,$originCol)");
      
      // ATOMIC SWAP: Update shelf in one operation
      // movingTote goes to target, occupant goes to origin
      _shelf.swapTotes(
        movingTote, targetRow, targetCol,
        occupant, originRow, originCol,
      );
      
      // Persist to DB (fire-and-forget for responsiveness)
      _db.updateTote(occupant);
      _db.updateTote(movingTote);
      
      debugPrint("SWAP COMPLETE: ${movingTote.displayAlias}@($targetRow,$targetCol), ${occupant.displayAlias}@($originRow,$originCol)");
    } else {
      // ============================================================
      // SIMPLE MOVE: No occupant at target
      // ============================================================
      debugPrint("MOVE: ${movingTote.displayAlias} from (${movingTote.row},${movingTote.col}) -> ($targetRow,$targetCol)");
      
      // Use direct placement (no auto-swap)
      _shelf.setToteDirectly(movingTote, targetRow, targetCol);
      
      // Persist to DB
      _db.updateTote(movingTote);
      
      debugPrint("MOVE COMPLETE: ${movingTote.displayAlias}@($targetRow,$targetCol)");
    }

    // 3. FORCE REFRESH to fix "No Visible Change" bug
    notifyListeners(); 
    return true;
  }
  
  /// Move tote to floor (orphan it). Uses same stitch + coordinate path as moveTote(-1,-1).
  Future<void> moveToteToFloor(String id) async {
    final index = _allTotes.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final tote = _allTotes[index];
    await moveTote(
      tote,
      -1,
      -1,
      floorX: tote.orphanX,
      floorZ: tote.orphanZ,
    );
    debugPrint("FLOOR: Tote $id moved to floor (via moveTote)");
  }

  /// Delete a tote
  Future<void> deleteTote(String toteId) async {
    final tote = _allTotes.firstWhere((t) => t.id == toteId);
    _shelf.removeTote(tote.row, tote.col);
    await _db.deleteTote(toteId);
    _allTotes.removeWhere((t) => t.id == toteId);
    
    if (_selectedToteId == toteId) {
      _selectedToteId = null;
    }
    
    notifyListeners();
  }
  
  /// Save changes to an existing tote (contents, emojis, alias, etc.)
  Future<void> saveToteChanges(Tote tote) async {
    // 1. DB Write First
    await _db.updateTote(tote);

    // 2. Local State Update
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) {
      _allTotes[index] = tote; // Replace instance
    } else {
      // Edge case: If editing a tote that got lost, re-add it
      _allTotes.add(tote);
    }

    // 3. Force UI Rebuild
    notifyListeners();
    debugPrint("SAVED TOTE: ${tote.id} | Emojis: ${tote.emojis}");
  }

  /// PHOTO PRESERVATION: Update tote image while preserving old images in gallery
  Future<void> updateToteImage(String toteId, String newImagePath) async {
    final index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) return;

    Tote current = _allTotes[index];
    List<String> updatedGallery = List.from(current.photoGallery);

    // PRESERVE OLD IMAGE: If there was an old image, add to gallery
    if (current.photoPath != null && current.photoPath!.isNotEmpty) {
      if (!updatedGallery.contains(current.photoPath)) {
        updatedGallery.add(current.photoPath!);
      }
    }

    // Update State
    Tote updated = current.copyWith(
      photoPath: newImagePath,
      photoGallery: updatedGallery,
    );

    await saveToteChanges(updated);
  }
  
  /// FLOOR ORPHAN: Mark tote as orphaned (parked on floor, not on rack)
  /// Uses row=-1, col=-1 to indicate orphan status
  Future<void> orphanTote(Tote tote) async {
    // Remove from current rack position
    if (tote.row >= 0 && tote.col >= 0) {
      _shelf.removeTote(tote.row, tote.col);
    }
    
    // Mark as orphaned
    tote.row = -1;
    tote.col = -1;
    
    await _db.updateTote(tote);
    
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) {
      _allTotes[index] = tote;
    }
    
    notifyListeners();
  }
  
  /// FLOOR ORPHAN: "Dupe then dump" — add a new floor tote at ghost position, remove only the one you slid.
  /// Chain is stitched then the original is removed; no in-place mutation of the moved tote. Keeps all other boxes intact.
  /// Floor totes get NUMERIC aliases (01, 02, 03...) based on their column position.
  /// FLOOR ORPHAN: Update tote to floor position with Smart Enumeration (01, 02, etc.)
  Future<void> orphanToteWithPosition(Tote tote, {required double orphanX, required double orphanZ}) async {
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index == -1) {
      debugPrint("ORPHAN ERROR: Tote ${tote.id} not found");
      notifyListeners();
      return;
    }
    final original = _allTotes[index];
    final originalId = original.id;

    // 1. Stitch Chain: Ensure predecessors skip this moved tote
    final prevTotes = findAllTotesPointingTo(originalId);
    for (final prevTote in prevTotes) {
      Tote updatedPrev = prevTote.copyWith(nextToteId: original.nextToteId);
      await _db.updateTote(updatedPrev);
      final prevIdx = _allTotes.indexWhere((t) => t.id == prevTote.id);
      if (prevIdx != -1) _allTotes[prevIdx] = updatedPrev;
    }

    // 2. Remove from physical shelf grid
    if (original.row >= 0 && original.col >= 0 && _shelf.isOccupied(original.row, original.col)) {
      _shelf.removeTote(original.row, original.col);
    }

    // 3. TASK 2: SMART ENUMERATION
    const double inch = 25.4;
    final slotWidth = 20 * inch + 1.5 * inch;
    final margin = 1.5 * inch;
    int logicalCol = ((orphanX - margin) / slotWidth).round().clamp(0, gridCols - 1);
    String smartAlias = (logicalCol + 1).toString().padLeft(2, '0');

    // 4. Update the existing tote instance (maintain ID)
    Tote updatedTote = original.copyWith(
      row: -1,
      col: logicalCol,
      orphanX: orphanX,
      orphanZ: orphanZ,
      displayAlias: smartAlias,
      isDocked: false,
      nextToteId: null,
    );

    // 5. ATOMIC SAVE: Await DB before notify to prevent "Snap Back"
    await _db.updateTote(updatedTote);
    _allTotes[index] = updatedTote;

    debugPrint("SMART FLOOR DROP: ${updatedTote.displayAlias} at X=$orphanX (Col $logicalCol)");
    await _logFloorTotes("ORPHAN_SMART:${updatedTote.displayAlias}");
    notifyListeners();
  }
  
  /// UPDATE FLOOR TOTE POSITION: Move an existing floor tote to a new floor slot
  /// Now accepts optional [logicalCol] to lock in spatial domination
  Future<void> updateFloorTotePosition(String toteId, double newOrphanX, double newOrphanZ, {int? logicalCol}) async {
    final index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) {
      debugPrint("UPDATE FLOOR POS ERROR: Tote $toteId not found");
      return;
    }
    
    final tote = _allTotes[index];
    if (tote.row != -1) {
      debugPrint("UPDATE FLOOR POS ERROR: Tote $toteId is not on floor (row=${tote.row})");
      return;
    }
    
    // Calculate new slot number for alias update (use provided logicalCol or calculate)
    const double inch = 25.4;
    final slotWidth = 20 * inch + 1.5 * inch;
    final margin = 1.5 * inch;
    int newSlot = logicalCol ?? ((newOrphanX - margin) / slotWidth).round().clamp(0, gridCols - 1);
    String newAlias = (newSlot + 1).toString().padLeft(2, '0');
    
    // Update tote in place
    tote.orphanX = newOrphanX;
    tote.orphanZ = newOrphanZ;
    tote.col = newSlot;
    tote.displayAlias = newAlias;
    
    // ATOMIC SAVE: Await DB before notify
    await _db.updateTote(tote);
    
    debugPrint("FLOOR MOVE: ${tote.id.substring(0, 8)} -> slot $newAlias (Col $newSlot) at X=$newOrphanX");
    await _logFloorTotes("UPDATE_FLOOR_POS:${tote.displayAlias}");
    notifyListeners();
  }

  /// Check if a floor slot (logical column) is occupied
  /// Returns the tote occupying the slot, or null if empty
  Tote? getToteAtFloorSlot(int logicalCol, {String? excludeToteId}) {
    try {
      return _allTotes.firstWhere(
        (t) => t.row == -1 && t.col == logicalCol && (excludeToteId == null || t.id != excludeToteId),
      );
    } catch (_) {
      return null;
    }
  }

  /// ATOMIC FLOOR SWAP: Swap two totes - one goes to floor, occupant goes to dragging tote's original position
  Future<void> swapFloorToteWithOccupant({
    required Tote draggingTote,
    required int targetFloorCol,
    required double floorX,
    required double floorZ,
    required int originalRow,
    required int originalCol,
  }) async {
    // Find the occupant at the target floor slot
    final occupant = getToteAtFloorSlot(targetFloorCol, excludeToteId: draggingTote.id);
    
    if (occupant == null) {
      // Slot is empty - just place the dragging tote
      await _placeToteOnFloor(draggingTote, targetFloorCol, floorX, floorZ, originalRow, originalCol);
      return;
    }

    // ATOMIC SWAP: 
    // 1. Dragging tote goes to floor slot (targetFloorCol)
    // 2. Occupant goes to dragging tote's original position (originalRow, originalCol)
    
    debugPrint("FLOOR SWAP: ${draggingTote.displayAlias} -> Floor Col $targetFloorCol, ${occupant.displayAlias} -> Rack ($originalRow, $originalCol)");
    
    // Remove dragging tote from its original position
    if (originalRow >= 0 && originalCol >= 0 && _shelf.isOccupied(originalRow, originalCol)) {
      _shelf.removeTote(originalRow, originalCol);
    }
    
    // Stitch chain for dragging tote if it was on rack
    if (originalRow >= 0) {
      final prevTotes = findAllTotesPointingTo(draggingTote.id);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: draggingTote.nextToteId);
        await _db.updateTote(updatedPrev);
        final prevIndex = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIndex != -1) _allTotes[prevIndex] = updatedPrev;
      }
    }
    
    // Place dragging tote on floor
    draggingTote.row = -1;
    draggingTote.col = targetFloorCol;
    draggingTote.orphanX = floorX;
    draggingTote.orphanZ = floorZ;
    draggingTote.isDocked = false;
    draggingTote.nextToteId = null;
    draggingTote.displayAlias = (targetFloorCol + 1).toString().padLeft(2, '0');
    await _db.updateTote(draggingTote);
    
    // Place occupant on rack (dragging tote's original position)
    if (originalRow >= 0 && originalCol >= 0) {
      occupant.row = originalRow;
      occupant.col = originalCol;
      occupant.orphanX = null;
      occupant.orphanZ = null;
      occupant.isDocked = true;
      _shelf.placeTote(occupant, originalRow, originalCol);
      await _db.updateTote(occupant);
    } else {
      // Original position was floor - move occupant to first available floor slot
      int? freeCol;
      for (int col = 0; col < gridCols; col++) {
        if (getToteAtFloorSlot(col, excludeToteId: draggingTote.id) != null) continue; // Slot is occupied
        freeCol = col;
        break;
      }
      if (freeCol != null) {
        const double inch = 25.4;
        final slotWidth = 20 * inch + 1.5 * inch;
        occupant.col = freeCol;
        occupant.orphanX = freeCol * slotWidth + (1.5 * inch);
        occupant.orphanZ = floorZ;
        occupant.displayAlias = (freeCol + 1).toString().padLeft(2, '0');
        await _db.updateTote(occupant);
      } else {
        // No free floor slot - keep occupant where it is (shouldn't happen in normal flow)
        debugPrint("FLOOR SWAP WARNING: No free floor slot for occupant ${occupant.displayAlias}");
      }
    }
    
    // Update local state
    final dragIndex = _allTotes.indexWhere((t) => t.id == draggingTote.id);
    if (dragIndex != -1) _allTotes[dragIndex] = draggingTote;
    
    final occIndex = _allTotes.indexWhere((t) => t.id == occupant.id);
    if (occIndex != -1) _allTotes[occIndex] = occupant;
    
    await _logFloorTotes("FLOOR_SWAP:${draggingTote.displayAlias}<->${occupant.displayAlias}");
    notifyListeners();
  }

  /// Place a tote on the floor at a specific logical column
  Future<void> _placeToteOnFloor(Tote tote, int logicalCol, double floorX, double floorZ, int originalRow, int originalCol) async {
    // Remove from original position
    if (originalRow >= 0 && originalCol >= 0 && _shelf.isOccupied(originalRow, originalCol)) {
      _shelf.removeTote(originalRow, originalCol);
    }
    
    // Stitch chain if was on rack
    if (originalRow >= 0) {
      final prevTotes = findAllTotesPointingTo(tote.id);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: tote.nextToteId);
        await _db.updateTote(updatedPrev);
        final prevIndex = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIndex != -1) _allTotes[prevIndex] = updatedPrev;
      }
    }
    
    // Update tote to floor
    tote.row = -1;
    tote.col = logicalCol;
    tote.orphanX = floorX;
    tote.orphanZ = floorZ;
    tote.isDocked = false;
    tote.nextToteId = null;
    tote.displayAlias = (logicalCol + 1).toString().padLeft(2, '0');
    
    await _db.updateTote(tote);
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) _allTotes[index] = tote;
    
    await _logFloorTotes("FLOOR_PLACE:${tote.displayAlias}@col$logicalCol");
    notifyListeners();
  }

  /// Find the tote whose nextToteId points to [toteId] (the previous in the chain).
  Tote? findTotePointingTo(String toteId) {
    try {
      return _allTotes.firstWhere((t) => t.nextToteId == toteId);
    } catch (_) {
      return null;
    }
  }

  /// Find all totes whose nextToteId points to [toteId]. Used when stitching so no predecessor is left pointing at the moved tote.
  List<Tote> findAllTotesPointingTo(String toteId) {
    return _allTotes.where((t) => t.nextToteId == toteId).toList();
  }

  /// Docking = "Pluck, not Cut". Stitch B->D before removing C from chain so D,E,F don't vanish.
  Future<void> _handleDocking(Tote toteToDock, int newRow, int newCol) async {
    final idx = _allTotes.indexWhere((t) => t.id == toteToDock.id);
    final nextId = idx != -1 ? _allTotes[idx].nextToteId : toteToDock.nextToteId;
    final prevTotes = findAllTotesPointingTo(toteToDock.id);

    for (final prevTote in prevTotes) {
      Tote updatedPrev = prevTote.copyWith();
      updatedPrev.nextToteId = nextId;
      await _db.updateTote(updatedPrev);
      final prevIndex = _allTotes.indexWhere((t) => t.id == prevTote.id);
      if (prevIndex != -1) _allTotes[prevIndex] = updatedPrev;
    }

    final docked = toteToDock.copyWith(
      row: newRow,
      col: newCol,
      isDocked: true,
      nextToteId: null,
    );
    toteToDock.row = newRow;
    toteToDock.col = newCol;
    toteToDock.isDocked = true;
    toteToDock.nextToteId = null;
    _shelf.placeTote(toteToDock, newRow, newCol);
    await _db.updateTote(toteToDock);
    if (idx != -1) _allTotes[idx] = toteToDock;
    notifyListeners();
  }

  /// FLOOR ORPHAN: Restore orphaned tote to rack position. Uses stitch-before-dock to avoid cascading deletion.
  Future<void> restoreOrphanedTote(Tote tote, int newRow, int newCol) async {
    if (!_shelf.isValidPosition(newRow, newCol)) return;

    final existingTote = _shelf.getTote(newRow, newCol);
    if (existingTote != null && existingTote.id != tote.id) return;

    await _handleDocking(tote, newRow, newCol);
  }
  
  /// Check if a tote is orphaned (on floor, not on rack)
  bool isOrphaned(Tote tote) => tote.row < 0 || tote.col < 0;
  
  /// Get all orphaned totes
  List<Tote> get orphanedTotes => _allTotes.where((t) => isOrphaned(t)).toList();
  
  // ==========================================================================
  // PRO MODE METHODS
  // ==========================================================================
  
  /// Toggle Pro Mode (AI Features On/Off)
  void toggleProMode(bool value) {
    isProMode = value;
    notifyListeners();
  }
  
  // ==========================================================================
  // EMPTY SLOT SELECTION METHODS
  // ==========================================================================
  
  /// Select an empty slot for [+] button placement (multiselect)
  void selectEmptySlot(int r, int c) {
    // Check if already selected
    bool alreadySelected = selectedEmptySlots.any((slot) => slot['row'] == r && slot['col'] == c);
    if (!alreadySelected) {
      selectedEmptySlots.add({'row': r, 'col': c});
      notifyListeners();
    }
  }

  /// Deselect an empty slot
  void deselectEmptySlot(int r, int c) {
    selectedEmptySlots.removeWhere((slot) => slot['row'] == r && slot['col'] == c);
    notifyListeners();
  }

  /// Check if an empty slot is selected
  bool isEmptySlotSelected(int r, int c) {
    return selectedEmptySlots.any((slot) => slot['row'] == r && slot['col'] == c);
  }

  /// Clear all empty slot selections
  void clearEmptySlotSelection() {
    selectedEmptySlots.clear();
    notifyListeners();
  }

  /// Get the last selected empty slot (for [+] button placement)
  Map<String, int>? getLastSelectedEmptySlot() {
    return selectedEmptySlots.isNotEmpty ? selectedEmptySlots.last : null;
  }
  
  /// Add a new tote at specified coordinates
  Future<void> addNewToteAt(int r, int c) async {
    if (!_shelf.isValidPosition(r, c)) return;
    if (_shelf.getTote(r, c) != null) return;
    if (_allTotes.any((t) => t.row == r && t.col == c)) return;

    String newId = "T_${DateTime.now().millisecondsSinceEpoch}";

    // Generate systematic alias (A, B, C, etc.)
    String alias = _generateNextAlias();
    
    Tote newTote = Tote(
      id: newId,
      row: r,
      col: c,
      contents: "New Item",
      emojis: "📦",
      itemQuantities: {},
      displayAlias: alias,
    );
    
    final floorBefore = _allTotes.where((t) => t.row < 0).length;
    debugPrint("ADD_TOTE_START: ${_allTotes.length} total, $floorBefore floor totes");
    
    _allTotes.add(newTote);
    _shelf.placeTote(newTote, r, c);
    await _db.insertTote(newTote);

    // Only deselect the slot we just filled so other selected slots keep the [+] available
    deselectEmptySlot(r, c);

    final floorAfter = _allTotes.where((t) => t.row < 0).length;
    debugPrint("ADD_TOTE_END: ${_allTotes.length} total, $floorAfter floor totes (floor unchanged: ${floorAfter == floorBefore})");
    await _logFloorTotes("ADD_TOTE_RACK:$alias");
    notifyListeners();
  }

  /// Add new totes to ALL currently selected empty slots
  Future<void> addNewTotesToAllSelected() async {
    if (selectedEmptySlots.isEmpty) return;
    
    // Create a copy to avoid modification during iteration
    final slotsToFill = List<Map<String, int>>.from(selectedEmptySlots);
    
    for (var slot in slotsToFill) {
      final r = slot['row']!;
      final c = slot['col']!;
      
      // Validate and check if still empty
      if (!_shelf.isValidPosition(r, c)) continue;
      if (_shelf.getTote(r, c) != null) continue;
      
      // Generate unique ID with microsecond precision for batch creation
      String newId = "T_${DateTime.now().microsecondsSinceEpoch}_${r}_$c";
      
      // Generate systematic alias
      String alias = _generateNextAlias();
      
      Tote newTote = Tote(
        id: newId,
        row: r,
        col: c,
        contents: "New Item",
        emojis: "📦",
        itemQuantities: {},
        displayAlias: alias,
      );
      
      _allTotes.add(newTote);
      _shelf.placeTote(newTote, r, c);
      await _db.insertTote(newTote);
    }
    
    // Clear selection after adding all
    clearEmptySlotSelection();
    
    await _logFloorTotes("ADD_TOTES_MULTI:${slotsToFill.length}");
    notifyListeners();
  }

  /// Add a single new tote at the given slot (for AR view batch add).
  /// Returns true if added, false if slot invalid or occupied.
  Future<bool> addNewToteToSlot(int r, int c) async {
    if (!_shelf.isValidPosition(r, c)) return false;
    if (_shelf.getTote(r, c) != null) return false;
    String newId = "T_${DateTime.now().microsecondsSinceEpoch}_${r}_$c";
    String alias = _generateNextAlias();
    Tote newTote = Tote(
      id: newId,
      row: r,
      col: c,
      contents: "New Item",
      emojis: "📦",
      itemQuantities: {},
      displayAlias: alias,
    );
    _allTotes.add(newTote);
    _shelf.placeTote(newTote, r, c);
    await _db.insertTote(newTote);
    notifyListeners();
    return true;
  }
  
  /// FILL ALL TOTE SPACES: Batch create totes in all empty rack slots
  /// Used from Settings screen to quickly populate the entire rack
  Future<int> fillAllToteSpaces() async {
    int addedCount = 0;
    int counter = 0; // Unique counter for ID generation
    
    // First, collect all empty slots
    List<Map<String, int>> emptySlots = [];
    for (int r = 0; r < gridRows; r++) {
      for (int c = 0; c < gridCols; c++) {
        // Skip if slot is occupied (check both shelf and allTotes)
        if (_shelf.getTote(r, c) != null) continue;
        if (_allTotes.any((t) => t.row == r && t.col == c)) continue;
        emptySlots.add({'row': r, 'col': c});
      }
    }
    
    debugPrint("FILL ALL: Found ${emptySlots.length} empty slots in ${gridRows}x$gridCols grid");
    
    // Now fill each empty slot
    for (var slot in emptySlots) {
      int r = slot['row']!;
      int c = slot['col']!;
      counter++;
      
      // Generate unique ID with counter to ensure uniqueness
      String newId = "T_${DateTime.now().millisecondsSinceEpoch}_${counter}_${r}_$c";
      String alias = _generateNextAlias();
      
      Tote newTote = Tote(
        id: newId,
        row: r,
        col: c,
        contents: "New Item",
        emojis: "📦",
        itemQuantities: {},
        displayAlias: alias,
      );
      
      _allTotes.add(newTote);
      _shelf.placeTote(newTote, r, c);
      await _db.insertTote(newTote);
      addedCount++;
    }
    
    debugPrint("FILL ALL COMPLETE: Added $addedCount totes to rack");
    notifyListeners();
    return addedCount;
  }
  
  /// Get complementary color for empty slots (always blue for clarity)
  Color get emptySlotColor {
    return Colors.blue.shade700; // Solid royal blue for body
  }
  
  /// Get lighter complementary color for empty slot lids
  Color get emptySlotLidColor {
    return Colors.blue.shade400; // Lighter blue for lid
  }
  
  /// Generate next systematic alias (A, B, C... Z, AA, AB...)
  String _generateNextAlias() {
    final letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    int index = _nextAliasIndex;
    _nextAliasIndex++;
    
    if (index < 26) {
      return letters[index];
    } else {
      // For indices >= 26: AA, AB, AC...
      int first = (index ~/ 26) - 1;
      int second = index % 26;
      return '${letters[first]}${letters[second]}';
    }
  }

  /// Check if resizing will destroy data (returns endangered totes)
  List<Tote> checkGridResizeDestruction(int newRows, int newCols) {
    List<Tote> endangered = [];
    for (var tote in _allTotes) {
      if (tote.row >= newRows || tote.col >= newCols) {
        endangered.add(tote);
      }
    }
    return endangered;
  }

  /// Safe resize operation (MUST be called only after user confirmation)
  Future<void> setGridDimensionsSafe(int r, int c) async {
    gridRows = r;
    gridCols = c;
    
    // Delete totes that are now out of bounds
    List<String> idsToDelete = [];
    _allTotes.removeWhere((tote) {
      bool isOutOfBounds = tote.row >= r || tote.col >= c;
      if (isOutOfBounds) idsToDelete.add(tote.id);
      return isOutOfBounds;
    });
    
    // Database cleanup
    for (var id in idsToDelete) {
      await _db.deleteTote(id);
    }
    
    // Rebuild shelf
    _shelf = Shelf(rows: r, cols: c);
    for (final tote in _allTotes) {
      _shelf.placeTote(tote, tote.row, tote.col);
    }

    notifyListeners();
  }

  /// Legacy resize (kept for compatibility)
  void resizeGrid(int rows, int cols) {
    gridRows = rows;
    gridCols = cols;
    _shelf = Shelf(rows: rows, cols: cols);
    // Re-place all totes that fit in new grid
    for (final tote in _allTotes) {
      if (tote.row < rows && tote.col < cols) {
        _shelf.placeTote(tote, tote.row, tote.col);
      }
    }
    notifyListeners();
  }

  /// Update a specific item's quantity within a tote
  Future<void> updateItemQuantity(String toteId, String itemName, int delta) async {
    int index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index != -1) {
      Tote tote = _allTotes[index];
      Map<String, int> newQuantities = Map.from(tote.itemQuantities);
      
      if (newQuantities.containsKey(itemName)) {
        int current = newQuantities[itemName]!;
        int next = (current + delta).clamp(0, 999); // Ensure non-negative
        newQuantities[itemName] = next;
        
        Tote updated = tote.copyWith(itemQuantities: newQuantities);
        _allTotes[index] = updated;
        await _db.updateTote(updated);
        notifyListeners();
      }
    }
  }

  /// Consume photons (for AI scanning)
  void consumePhotons(int amount) {
    _currentPhotons = (_currentPhotons - amount).clamp(0, maxPhotons);
    notifyListeners();
  }

  /// Recharge photons
  void rechargePhotons(int amount) {
    _currentPhotons = (_currentPhotons + amount).clamp(0, maxPhotons);
    notifyListeners();
  }

  void setFloorTexture(String texture) {
    floorTexture = texture;
    notifyListeners();
  }

  void setDefaultColors(Color body, Color lid) {
    defaultBodyColor = body;
    defaultLidColor = lid;
    notifyListeners();
  }
}
