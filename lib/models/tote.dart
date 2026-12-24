import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import 'emoji_particle.dart';

class Tote {
  final String id; // Technical Hex ID (e.g., 0x4A1B9C2D)
  String displayAlias; // User-facing alias (e.g., "A", "B", "AA")
  int row;
  int col;
  
  // FLOOR ORPHAN: Position when parked on floor (row=-1)
  double? orphanX;
  double? orphanY;
  double? orphanZ;

  // CHAIN: Linked list for line/order (A -> B -> C). Null = end of chain.
  String? nextToteId;
  // DOCKED: true when on rack; false when in "line" or on floor.
  bool isDocked;

  // SPATIAL: row/col = rack slot; orphanX/orphanZ = floor position (Object Permanence).
  // copyWith accepts these so the AR engine can mutate location without "Coordinate Amnesia."
  
  // Generate Memory-Address style Hex ID
  static String generateHexId() {
    final random = Random();
    final hex = List.generate(8, (_) => random.nextInt(16).toRadixString(16).toUpperCase()).join();
    return '0x$hex';
  }

  /// Creates a new tote that is a floor copy of [source] at (orphanX, orphanZ).
  /// New ID, no chain link. Uses NUMERIC alias (01, 02, 03...) for floor slots.
  static Tote floorCopy(Tote source, double orphanX, double orphanZ, {int? floorSlot}) {
    // Generate numeric floor alias if slot provided
    final floorAlias = floorSlot != null 
        ? generateFloorAlias(floorSlot) 
        : source.displayAlias;
    
    return Tote(
      id: null,
      displayAlias: floorAlias,
      row: -1,
      col: -1,
      orphanX: orphanX,
      orphanZ: orphanZ,
      nextToteId: null,
      isDocked: false,
      lidColor: source.lidColor,
      bodyColor: source.bodyColor,
      style: source.style,
      isXrayMode: source.isXrayMode,
      contents: source.contents,
      bullets: List.from(source.bullets),
      photoPath: source.photoPath,
      photoGallery: List.from(source.photoGallery),
      qrData: source.qrData,
      itemQuantities: Map.from(source.itemQuantities),
      aiFeedback: source.aiFeedback,
      emojis: source.emojis,
      category: source.category,
      tapeAngles: List.from(source.tapeAngles),
      tapeOffsets: List.from(source.tapeOffsets),
    );
  }
  
  /// Generate NUMERIC floor alias (01, 02, 03... 99)
  /// Floor slots use simple two-digit numbering starting from 01
  static String generateFloorAlias(int slotIndex) {
    return (slotIndex + 1).toString().padLeft(2, '0');
  }
  
  // Generate Systematic Alias (A, B, C... Z, AA, AB...) for RACK totes
  static String generateAlias(int index) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    if (index < letters.length) return letters[index];
    // Overflow: AA, AB, AC... BA, BB...
    int first = index ~/ letters.length - 1;
    int second = index % letters.length;
    return '${letters[first]}${letters[second]}';
  }
  
  // Visual Styles
  Color lidColor;
  Color bodyColor;
  String style; // 'box' or 'trapezoid'
  bool isXrayMode;

  String contents; // Detailed description
  List<String> bullets; // Bullet points for items
  String? photoPath; // Local path to image
  List<String> photoGallery; // History of previous images
  String? qrData;
  String? dbIconDisplayMode; // 'photo' | 'qr' | null (null = photo)
  String category; // Sorting zone, e.g. "Tools". Empty = not set (inferred offline).
  DateTime createdAt;
  DateTime updatedAt;
  
  Map<String, String> itemQuantities;
  bool? aiFeedback; // true for thumb up, false for thumb down
  
  // LIVING INVENTORY: Emoji particles for X-Ray mode
  String emojis; // Stored emoji string (e.g., "🛠️⚡🔋")
  List<EmojiParticle> particles = []; // Runtime physics particles

  // Visual Persistence (Random seeds for tape look)
  late final List<double> tapeAngles; 
  late final List<Offset> tapeOffsets;
  
  // Tote dimensions for physics (in mm) - matches Box3D size
  static final v.Vector3 defaultSize = v.Vector3(20 * 25.4 - 20, 15 * 25.4, 29 * 25.4);

  Tote({
    String? id,
    String? displayAlias,
    required this.row,
    required this.col,
    this.orphanX,
    this.orphanY,
    this.orphanZ,
    this.nextToteId,
    this.isDocked = true,
    this.lidColor = const Color(0xFFFFEB3B),
    this.bodyColor = const Color(0xFF212121),
    this.style = 'box',
    this.isXrayMode = false,
    this.contents = '',
    List<String>? bullets,
    this.photoPath,
    List<String>? photoGallery,
    this.qrData,
    this.dbIconDisplayMode,
    this.category = '',
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, String>? itemQuantities,
    this.aiFeedback,
    this.emojis = '',
    List<double>? tapeAngles,
    List<Offset>? tapeOffsets,
  })  : id = id ?? generateHexId(),
        displayAlias = displayAlias ?? '',
        bullets = bullets ?? [],
        photoGallery = photoGallery ?? const [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now(),
        itemQuantities = itemQuantities ?? {} {
    // Generate consistent "random" tape positions for this tote
    final random = Random(this.id.hashCode);
    this.tapeAngles = tapeAngles ?? List.generate(4, (_) => (30 + random.nextInt(30)) * (random.nextBool() ? 1 : -1) * (pi / 180));
    this.tapeOffsets = tapeOffsets ?? List.generate(4, (_) => Offset(random.nextDouble() * 5, random.nextDouble() * 5));
    
    // Initialize particles if emojis exist
    if (emojis.isNotEmpty) {
      initParticles(emojis);
    }
  }
  
  /// LIVING INVENTORY: Initialize bouncing emoji particles
  void initParticles(String emojiString) {
    final rng = Random(id.hashCode);
    particles = emojiString.runes.map((r) {
      var p = EmojiParticle(char: String.fromCharCode(r));
      p.randomize(rng, defaultSize);
      return p;
    }).toList();
    emojis = emojiString;
  }
  
  /// Update physics for all particles (called by ticker)
  /// [toteIsMoving] - true when tote is being dragged, activates physics
  void updatePhysics(v.Vector3 gravity, {bool toteIsMoving = false}) {
    for (var p in particles) {
      p.update(defaultSize, gravity, toteIsMoving: toteIsMoving);
    }
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'displayAlias': displayAlias,
    'row': row,
    'col': col,
    'orphanX': orphanX,
    'orphanY': orphanY,
    'orphanZ': orphanZ,
    'nextToteId': nextToteId,
    'isDocked': isDocked ? 1 : 0,
    'lidColor': lidColor.value,
    'bodyColor': bodyColor.value,
    'style': style,
    'isXrayMode': isXrayMode ? 1 : 0,
    'contents': contents,
    'bullets': jsonEncode(bullets),
    'photoPath': photoPath,
    'photoGallery': jsonEncode(photoGallery),
    'qrData': qrData,
    'dbIconDisplayMode': dbIconDisplayMode,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'itemQuantities': jsonEncode(itemQuantities),
    'aiFeedback': aiFeedback == null ? null : (aiFeedback! ? 1 : 0),
    'emojis': emojis,
    'category': category,
  };

  factory Tote.fromMap(Map<String, dynamic> map) {
    Map<String, String> decodedQuantities = {};
    if (map['itemQuantities'] != null && map['itemQuantities'] is String) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(map['itemQuantities']);
        decodedQuantities = decoded.map((key, value) => MapEntry(key, value.toString()));
      } catch (e) {
        debugPrint("Error decoding itemQuantities: $e");
      }
    }

    List<String> decodedBullets = [];
    if (map['bullets'] != null && map['bullets'] is String) {
      try {
        decodedBullets = List<String>.from(jsonDecode(map['bullets']));
      } catch (e) {
        debugPrint("Error decoding bullets: $e");
      }
    }

    List<String> decodedPhotoGallery = [];
    if (map['photoGallery'] != null && map['photoGallery'] is String) {
      try {
        decodedPhotoGallery = List<String>.from(jsonDecode(map['photoGallery']));
      } catch (e) {
        debugPrint("Error decoding photoGallery: $e");
      }
    }

    return Tote(
      id: map['id'],
      displayAlias: map['displayAlias'] ?? '',
      row: map['row'],
      col: map['col'],
      orphanX: map['orphanX']?.toDouble(),
      orphanY: map['orphanY']?.toDouble(),
      orphanZ: map['orphanZ']?.toDouble(),
      nextToteId: map['nextToteId'],
      isDocked: map['isDocked'] == null ? true : (map['isDocked'] == 1),
      lidColor: Color(map['lidColor']),
      bodyColor: Color(map['bodyColor']),
      style: map['style'] ?? 'box',
      isXrayMode: map['isXrayMode'] == 1,
      contents: map['contents'] ?? '',
      bullets: decodedBullets,
      photoPath: map['photoPath'],
      photoGallery: decodedPhotoGallery,
      qrData: map['qrData'],
      dbIconDisplayMode: map['dbIconDisplayMode'],
      createdAt: DateTime.parse(map['createdAt']),
      updatedAt: DateTime.parse(map['updatedAt']),
      itemQuantities: decodedQuantities,
      aiFeedback: map['aiFeedback'] == null ? null : (map['aiFeedback'] == 1),
      emojis: map['emojis'] ?? '',
      category: map['category'] ?? '',
    );
  }
  
  /// Allows spatial and chain updates so the AR engine can move/stitch without losing coordinates.
  Tote copyWith({
    int? row,
    int? col,
    double? orphanX,
    double? orphanY,
    double? orphanZ,
    String? nextToteId,
    bool? isDocked,
    String? displayAlias,
    Color? lidColor,
    Color? bodyColor,
    String? style,
    bool? isXrayMode,
    String? contents,
    List<String>? bullets,
    String? photoPath,
    List<String>? photoGallery,
    String? dbIconDisplayMode,
    Map<String, String>? itemQuantities,
    bool? aiFeedback,
    String? emojis,
    String? category,
    List<double>? tapeAngles,
  }) {
    return Tote(
      id: id,
      displayAlias: displayAlias ?? this.displayAlias,
      row: row ?? this.row, 
      col: col ?? this.col,
      orphanX: orphanX ?? this.orphanX,
      orphanY: orphanY ?? this.orphanY,
      orphanZ: orphanZ ?? this.orphanZ,
      nextToteId: nextToteId ?? this.nextToteId,
      isDocked: isDocked ?? this.isDocked,
      lidColor: lidColor ?? this.lidColor, 
      bodyColor: bodyColor ?? this.bodyColor,
      style: style ?? this.style,
      isXrayMode: isXrayMode ?? this.isXrayMode,
      contents: contents ?? this.contents,
      bullets: bullets ?? this.bullets,
      photoPath: photoPath ?? this.photoPath,
      photoGallery: photoGallery ?? this.photoGallery,
      qrData: qrData,
      dbIconDisplayMode: dbIconDisplayMode ?? this.dbIconDisplayMode,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      itemQuantities: itemQuantities ?? this.itemQuantities,
      aiFeedback: aiFeedback ?? this.aiFeedback,
      emojis: emojis ?? this.emojis,
      category: category ?? this.category,
      tapeAngles: tapeAngles ?? this.tapeAngles,
      tapeOffsets: tapeOffsets,
    );
  }
}
