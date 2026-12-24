import 'package:free_inventory_management_system/compat/io.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import 'package:path_provider/path_provider.dart';
import 'tote.dart';
import 'shelf.dart';
import '../services/database_service.dart';
import '../services/debug_logger.dart';
import '../services/project_manager.dart';
import '../services/sound_service.dart';
import '../l10n/l10n.dart';

/// Entry for move history (Position Checker / Icons.history)
class MoveHistoryEntry {
  final DateTime timestamp;
  final String action; // 'MOVE', 'SWAP', 'FLOOR', etc.
  final String from;
  final String to;
  final String toteLabel;
  MoveHistoryEntry({required this.timestamp, required this.action, required this.from, required this.to, required this.toteLabel});
}

/// State management for the inventory system
/// PLATINUM REFACTOR: Hex IDs, Systematic Aliases, Safe Resizing
class InventoryState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  Shelf _shelf = Shelf(rows: 5, cols: 5);
  String? _selectedToteId;
  String? _lastSelectedToteId;
  bool isSelectToteMode = false;
  List<Tote> _allTotes = [];
  bool _isLoading = true;
  /// The load that is running now (or the last one). Anything that reads
  /// the rack to decide what to write (startup fill) must await [ready]
  /// first: main() starts initialize() without awaiting it, and a fill that
  /// ran during the load saw empty slots that were only "empty" because the
  /// list was not loaded yet, then saved a blank bin over a real one.
  Future<void>? _loadFuture;
  Future<void> get ready async {
    // Loop: a project switch can start a new load while we wait.
    Future<void>? f;
    while ((f = _loadFuture) != null && _isLoading) {
      await f;
    }
  }
  int _currentPhotons = 100; // Power pack level
  static const int maxPhotons = 100;
  
  // Alias counter for systematic naming (A, B, C...)
  int _nextAliasIndex = 0;

  // Global Preferences
  Color defaultBodyColor = const Color(0xFF212121);
  Color defaultLidColor = const Color(0xFFFFEB3B);
  String floorTexture = 'concrete'; // 'void', 'concrete', or 'vinyl'
  String defaultStyle = 'trapezoid'; // 'box' for solid wall, 'trapezoid' for nesting bins
  int gridRows = 5;
  int gridCols = 5;
  
  // ==========================================================================
  // DECOUPLED SYSTEMS: Material (Physical) vs Theme (UI Colors)
  // ==========================================================================
  
  // MATERIAL SYSTEM: Physical appearance of racks/frames (Wood/Metal/Plastic)
  // Does NOT affect UI colors - purely visual for 3D objects
  String materialSystem = 'wood'; // 'metal', 'wood', or 'plastic'
  
  // THEME SYSTEM: UI color palette (Neon/Bluish/Minimalist)
  // Does NOT affect rack material - purely UI colors
  String colorTheme = 'neon'; // 'neon', 'bluish', 'minimalist'
  
  // VISUAL SETTINGS
  bool showLabels = false;   
  bool enableAutoPan = true; 
  bool showInteractiveEmojis = false; 
  bool enableAudio = true; // Default ON
  bool enableVibration = true; // Default ON
  bool forcePanMode = false; 
  final List<String> floorToteLog = []; // PERSISTENT LOGGING: Floor tote history
  
  /// Move history: deep log of tote moves for Position Checker / History view
  final List<MoveHistoryEntry> moveHistory = [];
  static const int maxMoveHistory = 500;
  void _logMove(String action, String from, String to, String toteLabel) {
    moveHistory.insert(0, MoveHistoryEntry(
      timestamp: DateTime.now(),
      action: action,
      from: from,
      to: to,
      toteLabel: toteLabel,
    ));
    if (moveHistory.length > maxMoveHistory) moveHistory.removeLast();
    debugPrint("[MOVE] $action: $toteLabel $from → $to");
  }
  
  // DATABASE FILTER: Include/exclude floor (parked) totes in database view
  // Session and project persistent
  bool showFloorTotesInDatabase = true; // Default: show floor totes

  // FACE DISPLAY MODE: QR, PHOTO, HIDDEN, TEXT, TOTE (independent per view)
  // Cycles: QR -> PHOTO -> HIDDEN -> TEXT -> TOTE -> QR
  String faceDisplayModeFront = 'photo'; // 'qr' | 'photo' | 'hidden' | 'text' | 'tote'
  String faceDisplayModeIso = 'photo';
  void cycleFaceDisplayModeFront() {
    const order = ['qr', 'photo', 'hidden', 'text', 'tote'];
    final i = order.indexOf(faceDisplayModeFront);
    faceDisplayModeFront = order[(i + 1) % order.length];
    notifyListeners();
  }
  void cycleFaceDisplayModeIso() {
    const order = ['qr', 'photo', 'hidden', 'text', 'tote'];
    final i = order.indexOf(faceDisplayModeIso);
    faceDisplayModeIso = order[(i + 1) % order.length];
    notifyListeners();
  }
  // Legacy compatibility (for config load)
  bool get showQrOnCanvasFrontView => faceDisplayModeFront == 'qr';
  bool get showQrOnCanvasIsoView => faceDisplayModeIso == 'qr';
  void setShowQrOnCanvasFrontView(bool v) { faceDisplayModeFront = v ? 'qr' : 'photo'; notifyListeners(); }
  void setShowQrOnCanvasIsoView(bool v) { faceDisplayModeIso = v ? 'qr' : 'photo'; notifyListeners(); }

  // QR AUTO-UPDATE: When on, persist new position to DB when tote moves (QR reflects landing spot)
  bool autoUpdateQrLocationsOnMove = true;
  void setAutoUpdateQrLocationsOnMove(bool v) { autoUpdateQrLocationsOnMove = v; notifyListeners(); }

  // SLOT LABEL CONVENTION: Human-friendly A1, B2, etc.
  // lettersOn: 'columns' = A,B,C for cols (default), 'rows' = A,B,C for rows
  // startAt: 'base' = bottom row is 1/A (default), 'top' = top row is 1/A
  String slotLabelLettersOn = 'columns'; // 'columns' | 'rows'
  String slotLabelStartAt = 'base';       // 'base' | 'top'
  void setSlotLabelLettersOn(String v) { slotLabelLettersOn = v; _refreshAllSlotLabels(); notifyListeners(); }
  void setSlotLabelStartAt(String v) { slotLabelStartAt = v; _refreshAllSlotLabels(); notifyListeners(); }

  /// Update all totes' displayAlias to match current slot label convention
  void _refreshAllSlotLabels() {
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        t.displayAlias = formatSlotLabel(t.row, t.col);
      }
    }
    // Persist to DB in background
    // Iterate a copy: the rack can change while these writes await.
    final snapshot = List<Tote>.of(_allTotes);
    Future.microtask(() async {
      for (final t in snapshot) {
        if (t.row >= 0) await _db.updateTote(t);
      }
    });
  }

  // QR CODE EXPORT: Toggleable fields per tote
  bool qrExportColor = true;
  bool qrExportQuantity = true;
  bool qrExportItems = true;
  bool qrExportDescription = true;
  bool qrExportPosition = true;
  bool qrExportWorldCoords = false; // Off by default
  bool qrExportPhotoPath = false; // EXPERIMENTAL

  // FIRST-RUN TUTORIAL: Set from Settings "Show tutorial again"
  bool showFirstRunTutorialRequested = false;
  void requestShowFirstRunTutorial() {
    showFirstRunTutorialRequested = true;
    notifyListeners();
  }
  void clearFirstRunTutorialRequested() {
    showFirstRunTutorialRequested = false;
    notifyListeners();
  }

  // Tutorial demo: use yellow for selected empty slot during add-inventory demo
  bool tutorialDemoHighlighting = false;
  void setTutorialDemoHighlighting(bool v) {
    tutorialDemoHighlighting = v;
    notifyListeners();
  }
  
  // ==========================================================================
  // PRO MODE: Offline Toggle (Skip AI Calls)
  // ==========================================================================
  bool isProMode = !Platform.isWindows; // Windows defaults to AI OFF
  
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
      case 'neon': return const Color(0xFF00FF41); 
      case 'cyan': return const Color(0xFF00FFFF); 
      case 'xenon': return const Color(0xFFBF40BF); 
      case 'amber': return Color(0xFFFFC107);
      case 'magenta': return Color(0xFFFF00FF);
      case 'minimalist': return const Color(0xFF424242); 
      case 'trust': return Colors.white; 
      default: return const Color(0xFF00FF41);
    }
  }
  
  /// Secondary/glow color for VFX
  Color get glowColor {
    switch (colorTheme) {
      case 'neon': return const Color(0xFF00FF41).withOpacity(0.6);
      case 'cyan': return const Color(0xFF00FFFF).withOpacity(0.6);
      case 'xenon': return const Color(0xFFBF40BF).withOpacity(0.6);
      case 'amber': return Color(0xFFFFC107).withOpacity(0.6);
      case 'magenta': return Color(0xFFFF00FF).withOpacity(0.6);
      case 'minimalist': return const Color(0xFF424242).withOpacity(0.4);
      case 'trust': return Colors.white.withOpacity(0.6);
      default: return const Color(0xFF00FF41).withOpacity(0.6);
    }
  }
  
  /// Photon spark color (Macromedia Flash aesthetic)
  Color get sparkColor {
    switch (colorTheme) {
      case 'neon': return const Color(0xFFADFF2F); 
      case 'cyan': return const Color(0xFF80DEEA); 
      case 'xenon': return const Color(0xFFE0B0FF); 
      case 'amber': return Color(0xFFFFE082); 
      case 'magenta': return Color(0xFFF48FB1); 
      case 'minimalist': return const Color(0xFFB0BEC5); 
      case 'trust': return const Color(0xFFE0E0E0); 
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
      case 'metal': return const Color(0xFF607D8B); // Bluish steel gray
      case 'plastic': return const Color(0xFF1A1A1A); // Near-black plastic
      default: return const Color(0xFF607D8B);
    }
  }
  
  /// Frame highlight for 3D effect
  Color get frameHighlight {
    switch (materialSystem) {
      case 'wood': return const Color(0xFFD4A574); // Light wood grain
      case 'metal': return const Color(0xFF90A4AE); // Brushed bluish steel
      case 'plastic': return const Color(0xFF2D2D2D); // Dark gray highlight
      default: return const Color(0xFF90A4AE);
    }
  }
  
  /// Secondary frame color for variety (posts vs beams)
  Color get frameSecondary {
    switch (materialSystem) {
      case 'wood': return const Color(0xFF6D4C3D); // Darker wood
      case 'metal': return const Color(0xFF455A64); // Darker bluish steel
      case 'plastic': return const Color(0xFF0D0D0D); // Black plastic
      default: return const Color(0xFF455A64);
    }
  }
  
  // ==========================================================================
  // LEGACY COMPATIBILITY GETTERS
  // ==========================================================================
  
  bool get isMinimalist => colorTheme == 'minimalist';
  bool get isTrust => colorTheme == 'trust';
  Color get bgColor => isMinimalist ? const Color(0xFF212121) : (isTrust ? Colors.black : Colors.black);
  Color get cardColor => isMinimalist ? const Color(0xFF333333) : (isTrust ? const Color(0xFF121212) : const Color(0xFF1E1E1E));
  Color get textColor => isTrust ? Colors.white : Colors.white;
  
  // ==========================================================================
  // THEME & MATERIAL SETTERS (Decoupled)
  // ==========================================================================
  
  void setColorTheme(String theme) {
    colorTheme = theme;
    DebugLogger().log("SETTINGS: Theme changed to $theme");
    SoundService().playImpact(this);
    SoundService().triggerVibration(this, type: HapticFeedbackType.selection);
    notifyListeners();
  }
  
  void setMaterialSystem(String material) {
    materialSystem = material;
    DebugLogger().log("SETTINGS: Material changed to $material");
    notifyListeners();
  }
  
  /// Legacy toggle for minimalist mode
  void toggleTheme(bool val) {
    colorTheme = val ? 'minimalist' : 'neon';
    notifyListeners();
  }
  
  void toggleLabels() {
    showLabels = !showLabels;
    DebugLogger().log("SETTINGS: Labels ${showLabels ? 'ON' : 'OFF'}");
    notifyListeners();
  }
  
  void toggleAutoPan() {
    enableAutoPan = !enableAutoPan;
    DebugLogger().log("SETTINGS: Auto-pan ${enableAutoPan ? 'ON' : 'OFF'}");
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

  void toggleEmojiMode(bool val) {
    showInteractiveEmojis = val;
    DebugLogger().log("SETTINGS: Emoji mode ${val ? 'ON' : 'OFF'}");
    notifyListeners();
  }
  
  void toggleAudio(bool val) {
    enableAudio = val;
    DebugLogger().log("SETTINGS: Audio ${val ? 'ON' : 'OFF'}");
    notifyListeners();
  }

  void toggleVibration(bool val) {
    enableVibration = val;
    DebugLogger().log("SETTINGS: Vibration ${val ? 'ON' : 'OFF'}");
    notifyListeners();
  }
  
  /// Toggle floor totes visibility in database view
  /// Session and project persistent
  void toggleShowFloorTotes() {
    showFloorTotesInDatabase = !showFloorTotesInDatabase;
    DebugLogger().log("SETTINGS: Floor totes in DB ${showFloorTotesInDatabase ? 'SHOWN' : 'HIDDEN'}");
    notifyListeners();
  }
  
  /// JUICED PHYSICS: Update emoji physics at ~60fps
  /// 
  /// LOW GRAVITY: 1/3 earth gravity for "moon hops"
  /// Physics continues during camera transitions (zero latency)
  /// [movingToteId] - ID of tote being dragged (activates physics for that tote)
  void updateEmojiPhysics({String? movingToteId}) { 
    if (!showInteractiveEmojis) return;
    
    // LOW GRAVITY: ~1/3 earth gravity for hoppy "moon" feel
    // Standard would be ~-2.4, we use -0.8 for bouncier effect
    v.Vector3 gravity = v.Vector3(0, -0.8, 0);
    
    for (var tote in _allTotes) {
      if (tote.particles.isNotEmpty) {
        // Pass whether this tote is being moved
        bool isMoving = movingToteId != null && tote.id == movingToteId;
        tote.updatePhysics(gravity, toteIsMoving: isMoving);
      }
    }
    // Note: notifyListeners() is called by the ticker to trigger repaint
  }
  
  /// Index to letter (0->A, 1->B, ...)
  String _getIndexLetter(int i) {
    const letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    if (i >= letters.length) return "Z${i - letters.length}";
    return letters[i];
  }

  /// Unicode subscript digits ₀₁₂₃₄₅₆₇₈₉
  static String _toSubscript(int n) {
    const sub = '\u2080\u2081\u2082\u2083\u2084\u2085\u2086\u2087\u2088\u2089';
    return n.toString().split('').map((c) => sub[int.parse(c)]).join();
  }

  /// Unicode superscript digits ⁰¹²³⁴⁵⁶⁷⁸⁹
  static String _toSuperscript(int n) {
    const sup = '\u2070\u00B9\u00B2\u00B3\u2074\u2075\u2076\u2077\u2078\u2079';
    return n.toString().split('').map((c) => sup[int.parse(c)]).join();
  }

  /// Rich slot label: (base with subscript, optional superscript for dirty).
  /// Base = Letterₙ (letter + subscript of opposite axis). Superscript = ᵐ when dirty (for orange circle).
  (String base, String? superscript) formatSlotLabelRich(int row, int col, {int moveCount = 0}) {
    if (row < 0 || col < 0) return ("?", null);
    final lettersOnCols = slotLabelLettersOn == 'columns';
    final startAtBase = slotLabelStartAt == 'base';
    if (lettersOnCols) {
      final colLetter = _getIndexLetter(col);
      final displayRow = startAtBase ? (gridRows - row) : (row + 1);
      final sub = _toSubscript(displayRow);
      final sup = moveCount > 0 ? _toSuperscript(moveCount) : null;
      return ("$colLetter$sub", sup);
    } else {
      final rowLetter = startAtBase ? _getIndexLetter(gridRows - 1 - row) : _getIndexLetter(row);
      final displayCol = col + 1;
      final sub = _toSubscript(displayCol);
      final sup = moveCount > 0 ? _toSuperscript(moveCount) : null;
      return ("$rowLetter$sub", sup);
    }
  }

  /// Slot letter for evolved tags (A, B, C...) — respects convention.
  /// Letters on columns: col letter. Letters on rows: row letter.
  String getSlotLetterFromConvention(int row, int col) {
    if (row < 0 || col < 0) return "F";
    final lettersOnCols = slotLabelLettersOn == 'columns';
    final startAtBase = slotLabelStartAt == 'base';
    if (lettersOnCols) return _getIndexLetter(col);
    return startAtBase ? _getIndexLetter(gridRows - 1 - row) : _getIndexLetter(row);
  }

  /// Ground truth: display name for a tote. Rack = formatSlotLabel, Floor = displayAlias (01, 02).
  String getDisplayName(Tote t) {
    if (t.row < 0 || t.col < 0) return t.displayAlias;
    return formatSlotLabel(t.row, t.col);
  }

  /// Format slot label (e.g. A1) from internal row/col. Internal: row 0=top, col 0=left.
  /// Default: columns=letters (A,B,C), rows=numbers, bottom=row 1. So A1 = bottom-left.
  String formatSlotLabel(int row, int col) {
    if (row < 0 || col < 0) return "?";
    final lettersOnCols = slotLabelLettersOn == 'columns';
    final startAtBase = slotLabelStartAt == 'base';
    if (lettersOnCols) {
      final colLetter = _getIndexLetter(col);
      final displayRow = startAtBase ? (gridRows - row) : (row + 1);
      return "$colLetter$displayRow";
    } else {
      final rowLetter = startAtBase ? _getIndexLetter(gridRows - 1 - row) : _getIndexLetter(row);
      final displayCol = col + 1;
      return "$rowLetter$displayCol";
    }
  }

  /// Parse slot label (e.g. "A1") back to internal (row, col). Returns null if invalid.
  (int, int)? parseSlotLabel(String label) {
    final s = label.toUpperCase().trim();
    if (s.isEmpty || s.length < 2) return null;
    final letter = s.codeUnitAt(0) - 65;
    if (letter < 0 || letter > 25) return null;
    final numPart = int.tryParse(s.substring(1));
    if (numPart == null || numPart < 1) return null;
    final lettersOnCols = slotLabelLettersOn == 'columns';
    final startAtBase = slotLabelStartAt == 'base';
    if (lettersOnCols) {
      final col = letter;
      final displayRow = numPart;
      final row = startAtBase ? (gridRows - displayRow) : (displayRow - 1);
      if (row < 0 || row >= gridRows || col < 0 || col >= gridCols) return null;
      return (row, col);
    } else {
      final rowLetter = letter;
      final displayCol = numPart;
      final row = startAtBase ? (gridRows - 1 - rowLetter) : rowLetter;
      final col = displayCol - 1;
      if (row < 0 || row >= gridRows || col < 0 || col >= gridCols) return null;
      return (row, col);
    }
  }

  /// Human-readable location string (e.g. "Row 1, Col A" or "A1")
  String formatLocationDisplay(int row, int col) {
    if (row < 0 || col < 0) return l10nNow.invFloor;
    final lettersOnCols = slotLabelLettersOn == 'columns';
    final startAtBase = slotLabelStartAt == 'base';
    if (lettersOnCols) {
      final colLetter = _getIndexLetter(col);
      final displayRow = startAtBase ? (gridRows - row) : (row + 1);
      return l10nNow.invRowCol(displayRow.toString(), colLetter);
    } else {
      final rowLetter = startAtBase ? _getIndexLetter(gridRows - 1 - row) : _getIndexLetter(row);
      final displayCol = col + 1;
      return l10nNow.invRowCol(rowLetter, displayCol.toString());
    }
  }

  Shelf get shelf => _shelf;
  String? get selectedToteId => _selectedToteId;
  String? get lastSelectedToteId => _lastSelectedToteId;
  List<Tote> get allTotes => _allTotes;
  bool get isLoading => _isLoading;
  int get currentPhotons => _currentPhotons;

  /// Load project: restore UI state from config, then initialize (load totes from project DB)
  Future<void> loadFromProject(String projectPath, Map<String, dynamic> config) async {
    restoreFromProjectConfig(config);
    await initialize();
  }

  /// Restore UI state from project config
  void restoreFromProjectConfig(Map<String, dynamic> config) {
    if (config['gridRows'] != null) gridRows = (config['gridRows'] as num).toInt();
    if (config['gridCols'] != null) gridCols = (config['gridCols'] as num).toInt();
    if (config['floorTexture'] != null) floorTexture = config['floorTexture'] as String;
    if (config['materialSystem'] != null) materialSystem = config['materialSystem'] as String;
    if (config['colorTheme'] != null) colorTheme = config['colorTheme'] as String;
    if (config['enableAudio'] != null) enableAudio = config['enableAudio'] as bool;
    if (config['enableVibration'] != null) enableVibration = config['enableVibration'] as bool;
    if (config['showFloorTotesInDatabase'] != null) showFloorTotesInDatabase = config['showFloorTotesInDatabase'] as bool;
    if (config['faceDisplayModeFront'] != null) faceDisplayModeFront = config['faceDisplayModeFront'] as String;
    if (config['faceDisplayModeIso'] != null) faceDisplayModeIso = config['faceDisplayModeIso'] as String;
    if (config['showQrOnCanvasFrontView'] != null) faceDisplayModeFront = (config['showQrOnCanvasFrontView'] as bool) ? 'qr' : 'photo';
    if (config['showQrOnCanvasIsoView'] != null) faceDisplayModeIso = (config['showQrOnCanvasIsoView'] as bool) ? 'qr' : 'photo';
    if (config['autoUpdateQrLocationsOnMove'] != null) autoUpdateQrLocationsOnMove = config['autoUpdateQrLocationsOnMove'] as bool;
    if (config['slotLabelLettersOn'] != null) slotLabelLettersOn = config['slotLabelLettersOn'] as String;
    if (config['slotLabelStartAt'] != null) slotLabelStartAt = config['slotLabelStartAt'] as String;
    notifyListeners();
  }

  /// Get UI state for persisting to project config
  Map<String, dynamic> getUiStateForConfig() => {
    'gridRows': gridRows,
    'gridCols': gridCols,
    'floorTexture': floorTexture,
    'materialSystem': materialSystem,
    'colorTheme': colorTheme,
    'enableAudio': enableAudio,
    'enableVibration': enableVibration,
    'showFloorTotesInDatabase': showFloorTotesInDatabase,
    'faceDisplayModeFront': faceDisplayModeFront,
    'faceDisplayModeIso': faceDisplayModeIso,
    'autoUpdateQrLocationsOnMove': autoUpdateQrLocationsOnMove,
    'slotLabelLettersOn': slotLabelLettersOn,
    'slotLabelStartAt': slotLabelStartAt,
  };

  /// Initialize and load totes from database
  Future<void> initialize() {
    final f = _initialize();
    _loadFuture = f;
    return f;
  }

  Future<void> _initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      final totes = await _db.getAllTotes();
      
      if (totes.isEmpty) {
        // First time initialization: Create grid with Hex IDs and Coordinate Aliases.
        // Start from an empty list: after a project switch the old
        // project's bins are still in memory and must not carry over.
        _allTotes = [];
        for (int r = 0; r < gridRows; r++) {
          for (int c = 0; c < gridCols; c++) {
            final newTote = Tote(
              row: r, 
              col: c, 
              displayAlias: formatSlotLabel(r, c),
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
      // Apply current slot label convention to all totes (handles migration from old format)
      _refreshAllSlotLabels();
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
  /// Get all totes at a specific slot
  List<Tote> getTotesAt(int row, int col) {
    if (row < 0 || col < 0) return [];
    return _allTotes.where((t) => t.row == row && t.col == col).toList();
  }

  /// Get all photos for all boxes combined with [toteId]
  /// Combined means: same slot OR in the same chain
  List<String> getCombinedPhotos(String toteId) {
    List<String> photos = [];
    Set<String> processedToteIds = {};
    
    try {
      final startTote = _allTotes.firstWhere((t) => t.id == toteId);
      
      // 1. Get all totes in the same slot
      List<Tote> slotTotes = [];
      if (startTote.row >= 0 && startTote.col >= 0) {
        slotTotes = getTotesAt(startTote.row, startTote.col);
      } else {
        slotTotes = [startTote];
      }
      
      // 2. For each tote in slot, gather its chain photos
      for (var tote in slotTotes) {
        if (processedToteIds.contains(tote.id)) continue;
        
        // Find start of chain for this tote
        Tote chainStart = tote;
        Set<String> chainVisited = {tote.id};
        while (true) {
          Tote? prev = findTotePointingTo(chainStart.id);
          if (prev == null || chainVisited.contains(prev.id)) break;
          chainStart = prev;
          chainVisited.add(prev.id);
        }
        
        // Follow chain from start
        String? currentId = chainStart.id;
        while (currentId != null && !processedToteIds.contains(currentId)) {
          processedToteIds.add(currentId);
          try {
            final t = _allTotes.firstWhere((item) => item.id == currentId);
            if (t.photoPath != null && t.photoPath!.isNotEmpty) {
              if (!photos.contains(t.photoPath!)) photos.add(t.photoPath!);
            }
            for (var p in t.photoGallery) {
              if (p.isNotEmpty && !photos.contains(p)) photos.add(p);
            }
            currentId = t.nextToteId;
          } catch (_) {
            currentId = null;
          }
        }
      }
    } catch (_) {
      // Tote not found
    }
    
    return photos;
  }

  /// Get all photos for a chain of totes starting from [startToteId]
  List<String> getChainPhotos(String startToteId) {
    List<String> photos = [];
    String? currentId = startToteId;
    Set<String> visited = {}; // Prevent infinite loops

    while (currentId != null && !visited.contains(currentId)) {
      visited.add(currentId);
      try {
        final tote = _allTotes.firstWhere((t) => t.id == currentId);
        if (tote.photoPath != null && tote.photoPath!.isNotEmpty) {
          photos.add(tote.photoPath!);
        }
        // Also add from gallery
        for (var p in tote.photoGallery) {
          if (p.isNotEmpty && !photos.contains(p)) {
            photos.add(p);
          }
        }
        currentId = tote.nextToteId;
      } catch (_) {
        currentId = null;
      }
    }
    return photos;
  }

  /// Get all photo paths from all totes for project save/export
  List<String> getAllPhotosForExport() {
    final photos = <String>{};
    for (final t in _allTotes) {
      if (t.photoPath != null && t.photoPath!.isNotEmpty) photos.add(t.photoPath!);
      for (final p in t.photoGallery) {
        if (p.isNotEmpty) photos.add(p);
      }
    }
    return photos.toList();
  }

  void selectTote(String? toteId) {
    _selectedToteId = toteId;
    if (toteId != null) {
      _lastSelectedToteId = toteId;
    }
    notifyListeners();
  }

  void toggleSelectToteMode(bool val) {
    isSelectToteMode = val;
    notifyListeners();
  }

  /// Create a new tote with Hex ID and Coordinate Alias (A1, B2...)
  Future<void> createTote(int row, int col) async {
    if (_shelf.isOccupied(row, col)) return;

    String alias = formatSlotLabel(row, col);

    final tote = Tote(
      row: row, 
      col: col, 
      displayAlias: alias, // NAV UPDATE: Location-based alias (A1, B2, etc.)
      style: defaultStyle, // Use global style setting
      bodyColor: defaultBodyColor, 
      lidColor: defaultLidColor,
      contents: "",
      emojis: "📦",
      itemQuantities: {},
    );
    
    _allTotes.add(tote);
    
    // REBUILD SHELF
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }

    await _db.insertTote(tote);
    
    DebugLogger().log("STATE: Created Tote $alias at ($row, $col)");
    notifyListeners();
  }

  /// Fill ALL empty slots in the grid with blank test totes
  Future<void> fillAllEmptySlots() async {
    // Never decide "empty" from a half-loaded rack (see [ready]).
    await ready;
    int created = 0;
    final made = <Tote>[];
    
    for (int r = 0; r < gridRows; r++) {
      for (int c = 0; c < gridCols; c++) {
        // Check if slot is empty
        final existingTotes = _allTotes.where((t) => t.row == r && t.col == c).toList();
        if (existingTotes.isEmpty && !made.any((t) => t.row == r && t.col == c)) {
          // Create a new tote for this empty slot
          String alias = formatSlotLabel(r, c);
          
          final tote = Tote(
            row: r, 
            col: c, 
            displayAlias: alias,
            style: defaultStyle,
            bodyColor: defaultBodyColor, 
            lidColor: defaultLidColor,
            contents: "",
            emojis: "📦",
            itemQuantities: {},
          );
          
          made.add(tote);
          created++;
        }
      }
    }
    // Add to memory first, in one go, then save: no await between deciding
    // and adding, so a concurrent reload cannot drop them from memory while
    // they still land in the database.
    _allTotes.addAll(made);
    for (final t in made) {
      await _db.insertTote(t);
    }
    
    // Rebuild shelf
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }
    
    DebugLogger().log("FILL_ALL: Created $created totes in empty slots");
    notifyListeners();
  }

  void setGlobalStyle(String style) {
    defaultStyle = style;
    DebugLogger().log("SETTINGS: Global style changed to $style");
    notifyListeners();
  }

  Future<void> applyStyleToAllTotes() async {
    DebugLogger().log("APPLY_STYLE: Start - Body: ${defaultBodyColor.value.toRadixString(16)}, Lid: ${defaultLidColor.value.toRadixString(16)}, Style: $defaultStyle");
    
    // 0. Sanitize to ensure clean state
    sanitizeInventory();
    
    // 1. Update in-memory list IMMEDIATELY for UI response
    for (int i = 0; i < _allTotes.length; i++) {
      _allTotes[i] = _allTotes[i].copyWith(
        bodyColor: defaultBodyColor,
        lidColor: defaultLidColor,
        style: defaultStyle
      );
    }

    // 2. Rebuild shelf from updated list
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final tote in _allTotes) {
      if (tote.row >= 0 && tote.col >= 0) {
        _shelf.placeTote(tote, tote.row, tote.col);
      }
    }

    // 3. Notify listeners NOW so UI updates while saving
    notifyListeners();
    DebugLogger().log("APPLY_STYLE: UI Updated instantly. Saving ${_allTotes.length} totes to DB...");

    // 4. Persist to DB in background (await all for safety)
    try {
      for (final t in _allTotes) {
        await _db.updateTote(t);
      }
      DebugLogger().log("APPLY_STYLE: All totes saved to DB successfully.");
    } catch (e) {
      DebugLogger().log("APPLY_STYLE ERROR: DB Save failed: $e");
    }
  }

  /// Add a photo to a tote's gallery or set as primary
  Future<void> addTotePhoto(String toteId, String imagePath, {bool setAsPrimary = true}) async {
    final index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) return;

    Tote current = _allTotes[index];
    List<String> updatedGallery = List.from(current.photoGallery);

    if (setAsPrimary) {
      // 1. Remove the NEW primary from gallery if it was already there
      updatedGallery.remove(imagePath);

      // 2. Move the old primary to gallery
      if (current.photoPath != null && current.photoPath!.isNotEmpty && current.photoPath != imagePath) {
        if (!updatedGallery.contains(current.photoPath)) {
          updatedGallery.insert(0, current.photoPath!);
        }
      }
      
      // 3. Set the new photo as primary
      Tote updated = current.copyWith(
        photoPath: imagePath,
        photoGallery: updatedGallery,
      );
      await updateTote(updated);
    } else {
      // Just add to gallery, don't change primary
      if (!updatedGallery.contains(imagePath) && current.photoPath != imagePath) {
        updatedGallery.add(imagePath);
      }
      
      Tote updated = current.copyWith(
        photoGallery: updatedGallery,
      );
      await updateTote(updated);
    }
  }

  Future<void> updateTote(Tote tote) async {
    DebugLogger().log("STATE: Saving Tote ${tote.displayAlias} (${tote.id.substring(0,8)})");
    
    // 1. Update internal list immediately
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) {
      _allTotes[index] = tote;
    } else {
      _allTotes.add(tote);
    }

    // 2. REBUILD SHELF strictly from _allTotes
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }

    // 3. Persist to DB
    try {
      await _db.updateTote(tote);
      DebugLogger().log("STATE: DB Save Successful for ${tote.displayAlias}");
    } catch (e) {
      DebugLogger().log("STATE ERROR: DB Update failed: $e");
    }
    
    notifyListeners();
  }

  /// Move a tote to new position
  Future<void> moveTote(Tote tote, int newRow, int newCol, {double? floorX, double? floorZ}) async {
    if (newRow == -1) {
      // FLOOR PARKING: Update with copyWith
      double finalX = floorX ?? tote.orphanX ?? 0.0;
      double finalZ = floorZ ?? tote.orphanZ ?? -1000.0;

      final index = _allTotes.indexWhere((t) => t.id == tote.id);
      if (index == -1) return;
      
      final original = _allTotes[index];

      // 0. REMOVE FROM SHELF
      if (original.row >= 0 && original.col >= 0) {
        _shelf.removeTote(original.row, original.col);
      }

      // 1. STITCH Chain
      final prevTotes = findAllTotesPointingTo(original.id);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: original.nextToteId);
        await _db.updateTote(updatedPrev);
        final prevIdx = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIdx != -1) _allTotes[prevIdx] = updatedPrev;
      }

      // 2. DISCONNECT & Move to Floor
      Tote updated = original.copyWith(
        row: -1,
        col: -1,
        orphanX: finalX,
        orphanZ: finalZ,
        isDocked: false,
        nextToteId: null,
      );

      // 3. UPDATE State & DB
      _allTotes[index] = updated;
      await _db.updateTote(updated);

      DebugLogger().log("FLOOR MOVE: ${updated.displayAlias} at X=${finalX.toStringAsFixed(0)}");
      notifyListeners();
      return;
    }

    if (!_shelf.isValidPosition(newRow, newCol)) {
      DebugLogger().log("MOVE REJECTED: Invalid position ($newRow, $newCol)");
      return;
    }

    // RACK MOVE: Use performAtomicMove for consistency
    performAtomicMove(
      toteId: tote.id, 
      targetRow: newRow, 
      targetCol: newCol, 
      originRow: tote.row, 
      originCol: tote.col
    );
  }
  
  // ==========================================================================
  // ATOMIC SWAP & DUPLICATE KILLER
  // ==========================================================================
  
  /// SANITIZE INVENTORY: Clean up duplicates and position conflicts
  /// Call this on app start or after detecting corruption
  /// STABILIZATION FIX: Memory-safe iteration with List.from
  /// How much real data a bin holds; 0 = blank (safe to drop as a duplicate).
  static int toteDataScore(Tote t) =>
      (t.contents.trim().isNotEmpty ? 4 : 0) +
      (t.itemQuantities.isNotEmpty ? 4 : 0) +
      ((t.photoPath ?? '').isNotEmpty ? 2 : 0) +
      (t.photoGallery.isNotEmpty ? 2 : 0) +
      (t.bullets.isNotEmpty ? 1 : 0) +
      ((t.qrData ?? '').isNotEmpty ? 1 : 0) +
      (t.category.trim().isNotEmpty ? 1 : 0);

  void sanitizeInventory() {
    // 1. DUPLICATE KILLER: Remove totes with identical IDs
    final seenIds = <String>{};
    final uniqueTotes = <Tote>[];
    final duplicateIds = <String>[];
    
    for (var t in _allTotes) {
      if (seenIds.contains(t.id)) {
        duplicateIds.add(t.id);
      } else {
        seenIds.add(t.id);
        uniqueTotes.add(t);
      }
    }
    
    if (duplicateIds.isNotEmpty) {
      DebugLogger().log("SANITIZE: Removing ${duplicateIds.length} duplicate IDs: $duplicateIds");
      _allTotes = uniqueTotes;
    }

    // 2. SAFETY SNAPSHOT: Use List.from to prevent concurrent modification errors
    final safeSnapshot = List<Tote>.from(_allTotes);
    final idsToRemove = <String>[];

    for (var t in safeSnapshot) {
      // 3. ABSOLUTE PROTECTION: Never delete floor totes (Sentinel -1)
      if (t.row < 0) continue;

      // 4. Mark for deletion ONLY if truly invalid grid position
      if (!_shelf.isValidPosition(t.row, t.col)) {
        DebugLogger().log("SANITIZE: Marking invalid tote ${t.id} at (${t.row}, ${t.col})");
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

    // 5b. STACKED SLOTS: one rack slot, one bin. An old startup race saved a
    // blank bin into a slot that already had one, once per launch, so the
    // bins drew on top of each other. Keep the bin with the most in it;
    // blank extras are deleted, any extra with data moves to an empty slot
    // (never deleted). With no empty slot left, it stays and is logged.
    final bySlot = <(int, int), List<Tote>>{};
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) bySlot.putIfAbsent((t.row, t.col), () => []).add(t);
    }
    final stacked = bySlot.entries.where((e) => e.value.length > 1).toList();
    if (stacked.isNotEmpty) {
      final taken = bySlot.keys.toSet();
      final free = <(int, int)>[
        for (int r = gridRows - 1; r >= 0; r--)
          for (int c = 0; c < gridCols; c++)
            if (!taken.contains((r, c))) (r, c)
      ];
      final dropIds = <String>{};
      for (final e in stacked) {
        final bins = List<Tote>.from(e.value)
          ..sort((a, b) {
            final s = toteDataScore(b).compareTo(toteDataScore(a));
            return s != 0 ? s : a.createdAt.compareTo(b.createdAt);
          });
        int dropped = 0, moved = 0;
        for (final extra in bins.skip(1)) {
          if (toteDataScore(extra) == 0) {
            dropIds.add(extra.id);
            dropped++;
          } else if (free.isNotEmpty) {
            final (r, c) = free.removeAt(0);
            extra.row = r;
            extra.col = c;
            _db.updateTote(extra);
            moved++;
          }
        }
        DebugLogger().log("SANITIZE: slot ${formatSlotLabel(e.key.$1, e.key.$2)} held ${bins.length} bins; "
            "kept ${bins.first.id}, removed $dropped blank, moved $moved");
      }
      if (dropIds.isNotEmpty) {
        _allTotes.removeWhere((t) => dropIds.contains(t.id));
        for (final id in dropIds) {
          _db.deleteTote(id);
        }
      }
    }

    // 6. ALWAYS Rebuild shelf from clean data to ensure sync
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    int rackCount = 0;
    int floorCount = 0;
    for (final tote in _allTotes) {
      if (tote.row >= 0 && tote.col >= 0) {
        _shelf.placeTote(tote, tote.row, tote.col);
        rackCount++;
      } else {
        floorCount++;
      }
    }
    DebugLogger().log("SANITIZE COMPLETE: $rackCount on rack, $floorCount on floor, Total ${_allTotes.length}");
  }
  
  /// ATOMIC MOVE: Performs moves/swaps as single transaction
  /// Returns true if successful, false if failed
  /// Fire-and-forget save after a move. A failed write is logged instead of
  /// surfacing as an unhandled async error (which would crash a sort).
  void _persistInBackground(Tote t) {
    _db.updateTote(t).catchError((Object e) {
      DebugLogger().log("SAVE ERROR (${t.id}): $e");
    });
  }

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
      DebugLogger().log("ATOMIC MOVE FAILED: Tote $toteId not found");
      return false;
    }
    Tote movingTote = _allTotes[movingIndex];

    // 2. Check if target is occupied by ANOTHER tote
    final int occupantIndex = _allTotes.indexWhere(
      (t) => t.row == targetRow && t.col == targetCol && t.id != toteId
    );

    if (occupantIndex != -1) {
      // SWAP LOGIC
      Tote occupant = _allTotes[occupantIndex];
      
      DebugLogger().log("SWAP: ${movingTote.displayAlias} <-> ${occupant.displayAlias}");
      _logMove("SWAP", formatSlotLabel(originRow, originCol), formatSlotLabel(targetRow, targetCol), movingTote.displayAlias);
      _logMove("SWAP", formatSlotLabel(targetRow, targetCol), formatSlotLabel(originRow, originCol), occupant.displayAlias);
      
      // Update models with copyWith
      Tote updatedMoving = movingTote.copyWith(row: targetRow, col: targetCol, isDocked: true);
      Tote updatedOccupant = occupant.copyWith(row: originRow, col: originCol, isDocked: true);
      
      // Update List
      _allTotes[movingIndex] = updatedMoving;
      _allTotes[occupantIndex] = updatedOccupant;
      
      // Update Shelf
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final t in _allTotes) {
        if (t.row >= 0 && t.col >= 0) {
          _shelf.placeTote(t, t.row, t.col);
        }
      }
      
      // Persist to DB (always; positions must survive a restart)
      _persistInBackground(updatedMoving);
      _persistInBackground(updatedOccupant);
    } else {
      // SIMPLE MOVE
      DebugLogger().log("MOVE: ${movingTote.displayAlias} -> ($targetRow,$targetCol)");
      _logMove("MOVE", formatSlotLabel(originRow, originCol), formatSlotLabel(targetRow, targetCol), movingTote.displayAlias);
      
      Tote updatedMoving = movingTote.copyWith(row: targetRow, col: targetCol, isDocked: true);
      _allTotes[movingIndex] = updatedMoving;
      
      // Update Shelf
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final t in _allTotes) {
        if (t.row >= 0 && t.col >= 0) {
          _shelf.placeTote(t, t.row, t.col);
        }
      }
      
      // Persist to DB (always; positions must survive a restart)
      _persistInBackground(updatedMoving);
    }

    notifyListeners(); 
    return true;
  }

  /// COMBINE: Merge two totes into one. Keeps A at its slot, combines contents, deletes B.
  Future<Tote?> mergeTotes(Tote toteA, Tote toteB) async {
    if (toteA.row < 0 || toteB.row < 0) return null; // Both must be on rack
    final idxA = _allTotes.indexWhere((t) => t.id == toteA.id);
    final idxB = _allTotes.indexWhere((t) => t.id == toteB.id);
    if (idxA == -1 || idxB == -1) return null;

    // Combine contents
    String combinedContents = toteA.contents.isEmpty ? toteB.contents : (toteB.contents.isEmpty ? toteA.contents : '${toteA.contents}\n---\n${toteB.contents}');
    List<String> combinedBullets = [...toteA.bullets, ...toteB.bullets];
    String combinedEmojis = '${toteA.emojis}${toteB.emojis}';
    Map<String, String> combinedItems = Map.from(toteA.itemQuantities);
    for (var e in toteB.itemQuantities.entries) {
      final existing = combinedItems[e.key];
      if (existing != null) {
        final a = int.tryParse(existing) ?? 0;
        final b = int.tryParse(e.value) ?? 0;
        combinedItems[e.key] = (a + b).toString();
      } else {
        combinedItems[e.key] = e.value;
      }
    }

    Tote merged = toteA.copyWith(
      contents: combinedContents,
      bullets: combinedBullets,
      emojis: combinedEmojis,
      itemQuantities: combinedItems,
      photoGallery: [...toteA.photoGallery, ...toteB.photoGallery],
    );

    _shelf.removeTote(toteB.row, toteB.col);
    // Replace A BEFORE removing B: removing first shifts indices, and when B
    // came before A the merged tote overwrote an unrelated tote (data loss +
    // duplicate ids).
    _allTotes[idxA] = merged;
    _allTotes.removeAt(idxB);
    _shelf.placeTote(merged, merged.row, merged.col);

    try {
      await _db.deleteTote(toteB.id);
      await _db.updateTote(merged);
    } catch (e) {
      DebugLogger().log("MERGE DB ERROR: $e");
    }
    _logMove("MERGE", formatSlotLabel(toteB.row, toteB.col), formatSlotLabel(toteA.row, toteA.col), toteB.displayAlias);
    notifyListeners();
    return merged;
  }
  
  /// Deep copy of a tote (for undo snapshots).
  static Tote snapshotTote(Tote t) => Tote.fromMap(Map<String, dynamic>.from(t.toMap()));

  /// UNDO for AI organizer steps: put these tote snapshots back exactly,
  /// re-inserting any that were deleted (e.g. a merge donor), then persist.
  Future<void> restoreTotes(List<Tote> snapshots) async {
    for (final snap in snapshots) {
      final copy = snapshotTote(snap);
      final idx = _allTotes.indexWhere((t) => t.id == copy.id);
      if (idx == -1) {
        _allTotes.add(copy);
      } else {
        _allTotes[idx] = copy;
      }
    }
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) _shelf.placeTote(t, t.row, t.col);
    }
    try {
      for (final snap in snapshots) {
        await _db.insertTote(snapshotTote(snap)); // insert-or-replace
      }
    } catch (e) {
      DebugLogger().log("RESTORE DB ERROR: $e");
    }
    DebugLogger().log("UNDO: restored ${snapshots.length} tote(s)");
    notifyListeners();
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
  
  Future<void> saveToteChanges(Tote tote) async {
    await updateTote(tote);
    DebugLogger().log("SAVED TOTE: ${tote.id} | Contents updated");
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
  /// Logic: Implements spatial hashing for floor totes and Atomic Swap for conflicts.
  Future<void> orphanToteWithPosition(Tote tote, {required double orphanX, required double orphanZ}) async {
    DebugLogger().log("ORPHAN_START: id=${tote.id.substring(0,8)} at ($orphanX, $orphanZ)");
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index == -1) {
      DebugLogger().log("ORPHAN ERROR: Tote ${tote.id} not found in state");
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
    if (original.row >= 0 && original.col >= 0) {
      _shelf.removeTote(original.row, original.col);
    }

    // 3. SPATIAL HASHING & CONFLICT RESOLUTION (ATOMIC SWAP)
    const double inch = 25.4;
    final slotWidth = 20 * inch + 1.5 * inch;
    final margin = 1.5 * inch;
    int logicalCol = ((orphanX - margin) / slotWidth).round().clamp(0, gridCols - 1);
    
    // Conflict Check: Is someone already at this floor slot?
    final squatterIdx = _allTotes.indexWhere((t) => t.row == -1 && t.col == logicalCol && t.id != originalId);
    if (squatterIdx != -1) {
      // ATOMIC SWAP: Move squatter to dragger's origin (on floor or shelf)
      Tote squatter = _allTotes[squatterIdx];
      DebugLogger().log("ORPHAN: Atomic Swap! Squatter ${squatter.displayAlias} moving to origin.");
      
      Tote updatedSquatter = squatter.copyWith(
        row: original.row,
        col: original.col,
        orphanX: original.orphanX,
        orphanZ: original.orphanZ,
        isDocked: original.row >= 0,
      );
      
      // Update squatter in DB and list (when Auto Update QR Locations is on)
      await _db.updateTote(updatedSquatter);
      _allTotes[squatterIdx] = updatedSquatter;
      if (updatedSquatter.row >= 0) {
        _shelf.placeTote(updatedSquatter, updatedSquatter.row, updatedSquatter.col);
      }
    }

    String smartAlias = (logicalCol + 1).toString().padLeft(2, '0');
    final fromSlot = original.row >= 0 ? formatSlotLabel(original.row, original.col) : l10nNow.invFloor;
    _logMove("FLOOR", fromSlot, l10nNow.invFloorCol(smartAlias), original.displayAlias);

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

    // 5. REACTIVE UPDATE: Update local list and notify IMMEDIATELY
    _allTotes[index] = updatedTote;
    notifyListeners(); 
    DebugLogger().log("ORPHAN_UI_UPDATED: ${updatedTote.displayAlias} at X=${orphanX.toStringAsFixed(0)}");

    // 6. ASYNC PERSIST: Save to DB in background (when Auto Update QR Locations is on)
    try {
      await _db.updateTote(updatedTote);
      DebugLogger().log("ORPHAN_DB_SAVED: ${updatedTote.displayAlias}");
    } catch (e) {
      DebugLogger().log("ORPHAN DB ERROR: $e");
    }
    
    await _logFloorTotes("ORPHAN_SMART:${updatedTote.displayAlias}");
  }
  
  /// UPDATE FLOOR TOTE POSITION: Move an existing floor tote to a new floor slot
  Future<void> updateFloorTotePosition(String toteId, double newOrphanX, double newOrphanZ, {int? logicalCol}) async {
    final index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) {
      DebugLogger().log("UPDATE FLOOR POS ERROR: Tote $toteId not found");
      return;
    }
    
    final tote = _allTotes[index];
    if (tote.row != -1) {
      DebugLogger().log("UPDATE FLOOR POS ERROR: Tote $toteId is not on floor (row=${tote.row})");
      return;
    }
    
    // Calculate new slot number for alias update
    const double inch = 25.4;
    final slotWidth = 20 * inch + 1.5 * inch;
    final margin = 1.5 * inch;
    int newSlot = logicalCol ?? ((newOrphanX - margin) / slotWidth).round().clamp(0, gridCols - 1);
    String newAlias = (newSlot + 1).toString().padLeft(2, '0');
    _logMove("FLOOR", l10nNow.invFloorCol(tote.displayAlias), l10nNow.invFloorCol(newAlias), tote.displayAlias);
    
    // 1. Update model
    Tote updated = tote.copyWith(
      orphanX: newOrphanX,
      orphanZ: newOrphanZ,
      col: newSlot,
      displayAlias: newAlias,
    );
    
    // 2. Update local state and notify IMMEDIATELY
    _allTotes[index] = updated;
    notifyListeners();
    DebugLogger().log("FLOOR_MOVE_UI_UPDATED: ${updated.displayAlias} at X=${newOrphanX.toStringAsFixed(0)}");
    
    // 3. ASYNC PERSIST (when Auto Update QR Locations is on)
    try {
      await _db.updateTote(updated);
      DebugLogger().log("FLOOR_MOVE_DB_SAVED: ${updated.displayAlias}");
    } catch (e) {
      DebugLogger().log("FLOOR_MOVE DB ERROR: $e");
    }
    
    await _logFloorTotes("UPDATE_FLOOR_POS:${updated.displayAlias}");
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

    DebugLogger().log("FLOOR_SWAP_START: ${draggingTote.displayAlias} <-> ${occupant.displayAlias}");
    
    // 1. Remove dragging tote from its original position
    if (originalRow >= 0 && originalCol >= 0) {
      _shelf.removeTote(originalRow, originalCol);
    }
    
    // 2. Stitch chain for dragging tote if it was on rack
    if (originalRow >= 0) {
      final prevTotes = findAllTotesPointingTo(draggingTote.id);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: draggingTote.nextToteId);
        await _db.updateTote(updatedPrev);
        final prevIndex = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIndex != -1) _allTotes[prevIndex] = updatedPrev;
      }
    }
    
    // 3. Prepare updated models
    Tote updatedDragging = draggingTote.copyWith(
      row: -1,
      col: targetFloorCol,
      orphanX: floorX,
      orphanZ: floorZ,
      isDocked: false,
      nextToteId: null,
      displayAlias: (targetFloorCol + 1).toString().padLeft(2, '0'),
    );
    
    Tote updatedOccupant;
    if (originalRow >= 0 && originalCol >= 0) {
      updatedOccupant = occupant.copyWith(
        row: originalRow,
        col: originalCol,
        orphanX: null,
        orphanZ: null,
        isDocked: true,
      );
    } else {
      // Original position was floor - find first free
      int? freeCol;
      for (int col = 0; col < gridCols; col++) {
        if (getToteAtFloorSlot(col, excludeToteId: draggingTote.id) != null) continue;
        freeCol = col;
        break;
      }
      if (freeCol != null) {
        const double inch = 25.4;
        final slotWidth = 20 * inch + 1.5 * inch;
        updatedOccupant = occupant.copyWith(
          col: freeCol,
          orphanX: freeCol * slotWidth + (1.5 * inch),
          orphanZ: floorZ,
          displayAlias: (freeCol + 1).toString().padLeft(2, '0'),
        );
      } else {
        updatedOccupant = occupant; // Fallback
      }
    }

    // 4. Update local state and notify IMMEDIATELY
    final dragIndex = _allTotes.indexWhere((t) => t.id == draggingTote.id);
    if (dragIndex != -1) _allTotes[dragIndex] = updatedDragging;
    
    final occIndex = _allTotes.indexWhere((t) => t.id == occupant.id);
    if (occIndex != -1) _allTotes[occIndex] = updatedOccupant;

    // Update shelf if occupant moved to rack
    if (updatedOccupant.row >= 0) {
      _shelf.placeTote(updatedOccupant, updatedOccupant.row, updatedOccupant.col);
    }
    
    notifyListeners();
    DebugLogger().log("FLOOR_SWAP_UI_UPDATED");

    // 5. ASYNC PERSIST
    try {
      await _db.updateTote(updatedDragging);
      await _db.updateTote(updatedOccupant);
      DebugLogger().log("FLOOR_SWAP_DB_SAVED");
    } catch (e) {
      DebugLogger().log("FLOOR_SWAP DB ERROR: $e");
    }
    
    await _logFloorTotes("FLOOR_SWAP:${updatedDragging.displayAlias}<->${updatedOccupant.displayAlias}");
  }

  Future<void> _placeToteOnFloor(Tote tote, int logicalCol, double floorX, double floorZ, int originalRow, int originalCol) async {
    // 1. Remove from original position
    if (originalRow >= 0 && originalCol >= 0) {
      _shelf.removeTote(originalRow, originalCol);
    }
    
    // 2. Stitch chain if was on rack
    if (originalRow >= 0) {
      final prevTotes = findAllTotesPointingTo(tote.id);
      for (final prevTote in prevTotes) {
        Tote updatedPrev = prevTote.copyWith(nextToteId: tote.nextToteId);
        await _db.updateTote(updatedPrev);
        final prevIndex = _allTotes.indexWhere((t) => t.id == prevTote.id);
        if (prevIndex != -1) _allTotes[prevIndex] = updatedPrev;
      }
    }
    
    // 3. Prepare updated model
    Tote updated = tote.copyWith(
      row: -1,
      col: logicalCol,
      orphanX: floorX,
      orphanZ: floorZ,
      isDocked: false,
      nextToteId: null,
      displayAlias: (logicalCol + 1).toString().padLeft(2, '0'),
    );
    
    // 4. Update local state and notify IMMEDIATELY
    final index = _allTotes.indexWhere((t) => t.id == tote.id);
    if (index != -1) _allTotes[index] = updated;
    notifyListeners();
    DebugLogger().log("FLOOR_PLACE_UI_UPDATED: ${updated.displayAlias}");
    
    // 5. ASYNC PERSIST
    try {
      await _db.updateTote(updated);
      DebugLogger().log("FLOOR_PLACE_DB_SAVED: ${updated.displayAlias}");
    } catch (e) {
      DebugLogger().log("FLOOR_PLACE DB ERROR: $e");
    }
    
    await _logFloorTotes("FLOOR_PLACE:${updated.displayAlias}@col$logicalCol");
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

  /// EXECUTIVE: Clear all selections (totes and empty slots)
  void clearSelection() {
    _lastSelectedToteId = null;
    selectedEmptySlots.clear();
    notifyListeners();
  }

  /// SPATIAL HASHING: Is a floor slot occupied?
  bool isFloorSlotOccupied(int col) {
    return _allTotes.any((t) => t.row == -1 && t.col == col);
  }

  /// MASTER PROMPT: Smart Spawn Logic
  /// Finds next empty floor spot or spawns floating at eye level.
  Future<void> addNewTote() async {
    // 1. Interaction Reset
    clearSelection();

    // 2. Find Next Empty Floor Spot
    int targetCol = -1;
    for (int c = 0; c < gridCols; c++) {
      if (!isFloorSlotOccupied(c)) {
        targetCol = c;
        break;
      }
    }

    // 3. Robust ID Generation
    final random = Random();
    String newId = "T_${DateTime.now().millisecondsSinceEpoch}_${random.nextInt(9999).toString().padLeft(4, '0')}";

    Tote newTote;
    double inch = 25.4;
    double slotWidth = 20 * inch + 1.5 * inch;
    double margin = 1.5 * inch;

    if (targetCol != -1) {
      // SPAWN ON FLOOR
      String alias = (targetCol + 1).toString().padLeft(2, '0');
      newTote = Tote(
        id: newId,
        row: -1,
        col: targetCol,
        displayAlias: alias,
        orphanX: margin + (targetCol * slotWidth),
        orphanZ: -1000.0, // Floor front
        isDocked: false,
        contents: "",
        emojis: "📦",
        bodyColor: defaultBodyColor,
        lidColor: defaultLidColor,
        style: defaultStyle,
      );
      DebugLogger().log("SMART_SPAWN: Created Floor Tote $alias at col $targetCol");
    } else {
      // ALL FLOOR SLOTS FULL: Spawn at eye level (y: 1000mm)
      newTote = Tote(
        id: newId,
        row: -1, // Still floor category for rendering but custom coords
        col: 0,
        displayAlias: "FLYING",
        orphanX: (gridCols * slotWidth) / 2, // Center
        orphanY: 1000.0, // Eye level
        orphanZ: -1500.0, // Floating in front
        isDocked: false,
        contents: "EYE LEVEL SPAWN",
        emojis: "🛸",
        bodyColor: Colors.cyanAccent,
        lidColor: Colors.white,
        style: 'box',
      );
      DebugLogger().log("SMART_SPAWN: Floor full! Created Flying Tote at eye level");
    }

    // 4. Update List & Select
    _allTotes.add(newTote);
    _lastSelectedToteId = newId;

    // Persist
    await _db.insertTote(newTote);
    notifyListeners();
  }

  Future<void> addNewToteAt(int r, int c) async {
    if (!_shelf.isValidPosition(r, c)) return;
    if (_shelf.isOccupied(r, c)) return;
    if (_allTotes.any((t) => t.row == r && t.col == c)) return;

    // MASTER PROMPT: Robust ID Generation
    final random = Random();
    String newId = "T_${DateTime.now().millisecondsSinceEpoch}_${random.nextInt(9999).toString().padLeft(4, '0')}";
    String alias = formatSlotLabel(r, c);
    
    Tote newTote = Tote(
      id: newId,
      row: r,
      col: c,
      contents: "",
      emojis: "📦",
      itemQuantities: {},
      displayAlias: alias,
      bodyColor: defaultBodyColor,
      lidColor: defaultLidColor,
      style: defaultStyle,
    );
    
    // 1. Update List
    _allTotes.add(newTote);
    
    // 2. REBUILD SHELF strictly from _allTotes
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }

    // 3. Clear selection
    deselectEmptySlot(r, c);

    // 4. Notify UI IMMEDIATELY
    notifyListeners();
    DebugLogger().log("ADD_TOTE: Created $alias at ($r, $c)");

    // 5. ASYNC PERSIST
    try {
      await _db.insertTote(newTote);
      DebugLogger().log("ADD_TOTE: Saved to DB successfully");
    } catch (e) {
      DebugLogger().log("ADD_TOTE ERROR: Failed to save to DB: $e");
    }
  }

  Future<void> addNewTotesToAllSelected() async {
    if (selectedEmptySlots.isEmpty) {
      DebugLogger().log("ADD_TOTES_BATCH: No slots selected.");
      return;
    }
    
    // Create a copy to avoid modification during iteration
    final slotsToFill = List<Map<String, int>>.from(selectedEmptySlots);
    DebugLogger().log("ADD_TOTES_BATCH: Filling ${slotsToFill.length} slots");
    
    List<Tote> newTotesList = [];
    
    for (var slot in slotsToFill) {
      final r = slot['row']!;
      final c = slot['col']!;
      
      // Validate and check if still empty using the shelf (which should be synced)
      if (!_shelf.isValidPosition(r, c)) continue;
      if (_shelf.isOccupied(r, c)) continue;
      
      // MASTER PROMPT: Robust ID Generation
      final random = Random();
      String newId = "T_${DateTime.now().millisecondsSinceEpoch}_${random.nextInt(9999).toString().padLeft(4, '0')}_${r}_$c";
      String alias = formatSlotLabel(r, c);
      
      Tote newTote = Tote(
        id: newId,
        row: r,
        col: c,
        contents: "",
        emojis: "📦",
        itemQuantities: {},
        displayAlias: alias,
        bodyColor: defaultBodyColor,
        lidColor: defaultLidColor,
        style: defaultStyle,
      );
      
      newTotesList.add(newTote);
    }

    if (newTotesList.isEmpty) {
      DebugLogger().log("ADD_TOTES_BATCH: No valid empty slots found to fill.");
      clearEmptySlotSelection();
      notifyListeners();
      return;
    }

    // 1. Update internal list immediately
    _allTotes.addAll(newTotesList);
    
    // 2. REBUILD SHELF strictly from _allTotes
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }

    // 3. Clear selection
    clearEmptySlotSelection();
    
    // 4. Notify UI IMMEDIATELY for responsiveness
    notifyListeners();
    DebugLogger().log("ADD_TOTES_BATCH: UI Updated with ${newTotesList.length} new totes");

    // 5. Persist to DB in background (await all for safety)
    try {
      for (final t in newTotesList) {
        await _db.insertTote(t);
      }
      DebugLogger().log("ADD_TOTES_BATCH: All ${newTotesList.length} totes saved to DB");
    } catch (e) {
      DebugLogger().log("ADD_TOTES_BATCH ERROR: DB Save failed: $e");
    }
    
    await _logFloorTotes("ADD_TOTES_MULTI:${newTotesList.length}");
  }

  Future<bool> addNewToteToSlot(int r, int c) async {
    if (!_shelf.isValidPosition(r, c)) return false;
    if (_shelf.isOccupied(r, c)) return false;
    
    String newId = "T_${DateTime.now().microsecondsSinceEpoch}_${r}_$c";
    String alias = formatSlotLabel(r, c);
    
    Tote newTote = Tote(
      id: newId,
      row: r,
      col: c,
      contents: "",
      emojis: "📦",
      itemQuantities: {},
      displayAlias: alias,
      bodyColor: defaultBodyColor,
      lidColor: defaultLidColor,
      style: defaultStyle,
    );
    
    _allTotes.add(newTote);
    
    // REBUILD SHELF
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final t in _allTotes) {
      if (t.row >= 0 && t.col >= 0) {
        _shelf.placeTote(t, t.row, t.col);
      }
    }

    await _db.insertTote(newTote);
    DebugLogger().log("ADD_TOTE: Created $alias via Slot Add");
    notifyListeners();
    return true;
  }
  
  bool _isFillingAll = false;
  
  /// FILL WITH BLANK TEST DATA: Batch create totes in all empty rack slots
  /// Used from Settings screen to quickly populate the entire rack with template boxes
  Future<int> fillWithBlankTestData() async {
    if (_isFillingAll) {
      DebugLogger().log("FILL_BLANK: Already in progress, skipping.");
      return 0;
    }
    _isFillingAll = true;
    
    try {
      DebugLogger().log("FILL_BLANK: Starting... Grid: ${gridRows}x$gridCols");
      
      // 0. Ensure state is clean
      sanitizeInventory();
      
      int addedCount = 0;
      
      // 1. REBUILD SHELF
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final tote in _allTotes) {
        if (tote.row >= 0 && tote.col >= 0) {
          _shelf.placeTote(tote, tote.row, tote.col);
        }
      }
      
      // 2. Batch Creation for ALL empty slots
      List<Tote> batch = [];
      for (int r = 0; r < gridRows; r++) {
        for (int c = 0; c < gridCols; c++) {
          if (!_shelf.isOccupied(r, c)) {
            String newId = "T_${DateTime.now().microsecondsSinceEpoch}_${addedCount}_${r}_$c";
            String alias = formatSlotLabel(r, c); 
            
            Tote newTote = Tote(
              id: newId,
              row: r,
              col: c,
              contents: "",
              emojis: "📦",
              itemQuantities: {},
              displayAlias: alias,
              bodyColor: defaultBodyColor,
              lidColor: defaultLidColor,
              style: defaultStyle,
            );
            
            batch.add(newTote);
            addedCount++;
          }
        }
      }
      
      if (batch.isNotEmpty) {
        _allTotes.addAll(batch);
        for (var t in batch) {
          _shelf.placeTote(t, t.row, t.col);
          await _db.insertTote(t);
        }
      }
      
      DebugLogger().log("FILL_BLANK: Complete. Added $addedCount blank totes.");
      notifyListeners();
      return addedCount;
    } catch (e) {
      DebugLogger().log("FILL_BLANK ERROR: $e");
      return 0;
    } finally {
      _isFillingAll = false;
    }
  }

  /// Export current inventory to CSV, JSON, and ODS (LibreOffice) via ProjectManager
  Future<void> exportData(ProjectManager pm) async {
    if (!pm.hasOpenProject) {
      await pm.autoLoadProject();
    }
    
    List<Map<String, dynamic>> data = _allTotes.map((t) => t.toMap()).toList();
    
    // Export to all formats (CSV, JSON, and ODS/LibreOffice)
    String baseName = "Inventory_${pm.projectName}";
    await pm.exportToCsv(data, baseName);
    await pm.exportToJson(data, baseName);
    await pm.exportToOds(data, baseName); // FODS - LibreOffice/OpenOffice compatible
    
    DebugLogger().log("DATA EXPORT: CSV, JSON, and ODS saved to project folder.");
  }
  
  /// Get complementary color for empty slots (yellow during tutorial demo)
  Color get emptySlotColor {
    if (tutorialDemoHighlighting) return Colors.amber.shade700;
    return Colors.blue.shade700; // Solid royal blue for body
  }
  
  /// Get lighter complementary color for empty slot lids
  Color get emptySlotLidColor {
    if (tutorialDemoHighlighting) return Colors.amber.shade300;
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
  Future<void> updateItemQuantity(String toteId, String itemName, String value) async {
    int index = _allTotes.indexWhere((t) => t.id == toteId);
    if (index != -1) {
      Tote tote = _allTotes[index];
      Map<String, String> newQuantities = Map.from(tote.itemQuantities);
      newQuantities[itemName] = value;
      
      Tote updated = tote.copyWith(itemQuantities: newQuantities);
      await updateTote(updated);
      DebugLogger().log("DATABASE: Item $itemName updated to $value in ${tote.displayAlias}");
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

  /// POPULATE RACK WITH TEST DATA: Clears the rack and fills it with fake but
  /// realistic bins: categories set, several same-category pairs that fit in
  /// one bin (so PREVIEW SORT offers merges), like items scattered so the
  /// sorter has work, and a few blank bins.
  /// It refuses (returns -1) when the rack holds any bin with real data,
  /// unless [sandbox] is true (the separate Test Rack project).
  Future<int> populateRackWithTestData({bool sandbox = false}) async {
    DebugLogger().log("POPULATE_TEST: Starting data generation...");
    if (!sandbox && _allTotes.any((t) => t.row >= 0 && toteDataScore(t) > 0)) {
      DebugLogger().log("POPULATE_TEST: refused, this rack has real bins (use the Test Rack)");
      return -1;
    }
    
    // 0. Clear existing rack totes so test data actually shows in database
    final toRemove = _allTotes.where((t) => t.row >= 0).map((t) => t.id).toList();
    _allTotes = _allTotes.where((t) => t.row < 0).toList();
    _shelf = Shelf(rows: gridRows, cols: gridCols);
    for (final id in toRemove) {
      try { await _db.deleteTote(id); } catch (_) {}
    }
    sanitizeInventory();
    
    // Merge pairs (same category, few items): Hardware x2, Electrical x3,
    // Tools x2, Clothing x2. Pairs sit apart so the camera has to travel.
    final testData = <Map<String, Object>>[
      {'contents': 'Hammer and Screwdriver', 'emojis': '🔨🪛', 'cat': 'Tools', 'items': {'Claw Hammer': '1', 'Phillips Screwdriver': '2'}},
      {'contents': 'Bolts and Nuts', 'emojis': '🔩🔩', 'cat': 'Hardware', 'items': {'Hex Bolts': '20', 'Nuts': '20', 'Washers': '30'}},
      {'contents': 'Winter Jackets', 'emojis': '🧥🧥', 'cat': 'Clothing', 'items': {'Parka': '2', 'Fleece': '1'}},
      {'contents': 'USB Cables and Chargers', 'emojis': '⚡🔌', 'cat': 'Electrical', 'items': {'USB-C Cable': '5', 'Wall Charger': '3'}},
      {'contents': 'Spices', 'emojis': '🧂🌿', 'cat': 'Food & Pantry', 'items': {'Salt': '2', 'Pepper': '2', 'Oregano': '1'}},
      {'contents': '', 'emojis': '📦', 'cat': '', 'items': <String, String>{}},
      {'contents': 'Christmas Lights', 'emojis': '🎄✨', 'cat': 'Holiday & Decor', 'items': {'Light Strand': '6', 'Ornaments': '24'}},
      {'contents': 'Screws and Nails', 'emojis': '🔩🔨', 'cat': 'Hardware', 'items': {'Wood Screws': '100', 'Finish Nails': '50'}},
      {'contents': 'Board Games', 'emojis': '♟️🃏', 'cat': 'Toys & Games', 'items': {'Chess Set': '1', 'Card Decks': '3'}},
      {'contents': 'AA and AAA Batteries', 'emojis': '🔋🔋', 'cat': 'Electrical', 'items': {'AA Battery': '12', 'AAA Battery': '8'}},
      {'contents': 'Garden Tools', 'emojis': '🌱🧤', 'cat': 'Garden', 'items': {'Trowel': '1', 'Pruners': '1', 'Garden Gloves': '2'}},
      {'contents': 'Cotton T-Shirts', 'emojis': '👕👕', 'cat': 'Clothing', 'items': {'T-Shirt': '10'}},
      {'contents': '', 'emojis': '📭', 'cat': '', 'items': <String, String>{}},
      {'contents': 'Power Drill', 'emojis': '🛠️⚡', 'cat': 'Tools', 'items': {'Cordless Drill': '1', 'Battery Pack': '2', 'Drill Bits': '1'}},
      {'contents': 'Cleaning Supplies', 'emojis': '🧽🧴', 'cat': 'Cleaning', 'items': {'Sponges': '6', 'Spray Bottle': '2'}},
      {'contents': 'HDMI Cables', 'emojis': '📺🔌', 'cat': 'Electrical', 'items': {'HDMI 6ft': '3'}},
      {'contents': 'Craft Supplies', 'emojis': '🧶✂️', 'cat': 'Craft', 'items': {'Yarn': '4', 'Glue Sticks': '10'}},
      {'contents': 'Paint and Brushes', 'emojis': '🎨🖌️', 'cat': 'Paint & Finishing', 'items': {'Paint Can': '3', 'Brushes': '6'}},
      {'contents': '', 'emojis': '📦', 'cat': '', 'items': <String, String>{}},
      {'contents': 'Tennis Gear', 'emojis': '🎾🎾', 'cat': 'Sports & Outdoor', 'items': {'Tennis Balls': '6', 'Racket': '2'}},
      {'contents': 'Bed Sheets', 'emojis': '🛏️🛏️', 'cat': 'Linens', 'items': {'Queen Sheets': '2', 'Pillowcases': '4'}},
      {'contents': 'Baking Pans', 'emojis': '🍳🧁', 'cat': 'Kitchen', 'items': {'Cake Pan': '2', 'Muffin Tin': '1'}},
      {'contents': 'Car Care', 'emojis': '🚗🛢️', 'cat': 'Automotive', 'items': {'Motor Oil': '2', 'Wiper Blades': '2'}},
      {'contents': '', 'emojis': '📦', 'cat': '', 'items': <String, String>{}},
      {'contents': 'Office Paper', 'emojis': '📎📄', 'cat': 'Office & Paper', 'items': {'Printer Paper': '2', 'Sticky Notes': '6'}},
    ];

    // collect all truly empty slots (works for any grid size)
    List<Map<String, int>> emptySlots = [];
    for (int r = 0; r < gridRows; r++) {
      for (int c = 0; c < gridCols; c++) {
        if (!_shelf.isOccupied(r, c)) {
          emptySlots.add({'row': r, 'col': c});
        }
      }
    }
    
    DebugLogger().log("POPULATE_TEST: Found ${emptySlots.length} empty slots");

    List<Tote> newTotesList = [];
    for (int i = 0; i < emptySlots.length; i++) {
      final slot = emptySlots[i];
      final r = slot['row']!;
      final c = slot['col']!;
      final data = testData[i % testData.length];
      
      String newId = "TEST_${DateTime.now().microsecondsSinceEpoch}_${r}_$c";
      String alias = formatSlotLabel(r, c);
      
      final items = data['items'];
      Tote newTote = Tote(
        id: newId,
        row: r,
        col: c,
        contents: (data['contents'] as String?) ?? '',
        emojis: (data['emojis'] as String?) ?? '📦',
        itemQuantities: items is Map ? Map<String, String>.from(items) : {},
        displayAlias: alias,
        bodyColor: defaultBodyColor,
        lidColor: defaultLidColor,
        style: defaultStyle,
        category: (data['cat'] as String?) ?? '',
      );
      
      newTotesList.add(newTote);
    }

    if (newTotesList.isNotEmpty) {
      // 1. Update List
      _allTotes.addAll(newTotesList);
      
      // 2. Rebuild shelf
      _shelf = Shelf(rows: gridRows, cols: gridCols);
      for (final t in _allTotes) {
        if (t.row >= 0 && t.col >= 0) {
          _shelf.placeTote(t, t.row, t.col);
        }
      }
      
      // 3. Notify UI IMMEDIATELY
      notifyListeners();
      DebugLogger().log("POPULATE_TEST: UI Updated with ${newTotesList.length} test totes.");

      // 4. Save to DB in background
      try {
        for (final t in newTotesList) {
          await _db.insertTote(t);
        }
        DebugLogger().log("POPULATE_TEST: All test data saved to DB.");
      } catch (e) {
        DebugLogger().log("POPULATE_TEST ERROR: DB Save failed: $e");
      }
    }
    
    return newTotesList.length;
  }

  void setFloorTexture(String texture) {
    floorTexture = texture;
    DebugLogger().log("SETTINGS: Floor changed to $texture");
    notifyListeners();
  }

  void setQrExportColor(bool v) { qrExportColor = v; notifyListeners(); }
  void setQrExportQuantity(bool v) { qrExportQuantity = v; notifyListeners(); }
  void setQrExportItems(bool v) { qrExportItems = v; notifyListeners(); }
  void setQrExportDescription(bool v) { qrExportDescription = v; notifyListeners(); }
  void setQrExportPosition(bool v) { qrExportPosition = v; notifyListeners(); }
  void setQrExportWorldCoords(bool v) { qrExportWorldCoords = v; notifyListeners(); }
  void setQrExportPhotoPath(bool v) { qrExportPhotoPath = v; notifyListeners(); }

  void setDefaultColors(Color body, Color lid) {
    defaultBodyColor = body;
    defaultLidColor = lid;
    DebugLogger().log("SETTINGS: Default colors updated");
    notifyListeners();
  }
}
