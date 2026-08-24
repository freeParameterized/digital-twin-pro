import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;
import 'projection_3d.dart';

class SceneRenderer extends CustomPainter {
  final List<Box3D> lumber;
  final List<Box3D> totes;
  final Box3D? activeTote;
  final Box3D? ghostBox;
  final double rotateX, rotateY, zoom;
  final Offset pan;
  final bool isIso;
  final String floorTexture;
  final bool showInteractiveEmojis; // LIVING INVENTORY
  final int gridRows;
  final int gridCols;
  final bool showRunway; // Only show runway when dragging
  final String materialSystem; // 'metal', 'wood', 'plastic' - plastic uses cylindrical tubes
  final String faceDisplayMode; // 'qr' | 'photo' | 'hidden' | 'text' | 'tote'
  final String? Function(String? toteId)? getQrDataForTote;
  final String? Function(String? toteId)? getContentsForTote; // For TEXT mode: contents as list string
  final double textScrollOffset; // 0–1 for scrolling text (TEXT/TOTE modes)

  SceneRenderer({
    required this.lumber,
    required this.totes,
    this.activeTote,
    this.ghostBox,
    required this.rotateX,
    required this.rotateY,
    required this.isIso,
    required this.zoom,
    required this.pan,
    this.floorTexture = 'concrete',
    this.showInteractiveEmojis = false,
    this.gridRows = 5,
    this.gridCols = 5,
    this.showRunway = false,
    this.materialSystem = 'metal',
    this.faceDisplayMode = 'photo',
    this.getQrDataForTote,
    this.getContentsForTote,
    this.textScrollOffset = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    Offset center = Offset(size.width / 2 + pan.dx, size.height / 2 + pan.dy);
    Matrix4 viewMat = isIso ? Projection3D.getIsoMatrix() : Projection3D.getFrontMatrix();

    // 0. Floor (RUNWAY & BASE)
    if (floorTexture != 'void') {
      _drawFloor(canvas, size, viewMat, center);
    }

    // 1. Shadows (Advanced Front-Casting)
    _drawShadows(canvas, [...lumber, ...totes], viewMat, center);

    // ============================================================
    // FOUR-CORNER POST FIX: Each post handled individually
    // ============================================================
    // Isometric view: looking from front-right toward back-left
    // Draw order (back to front):
    //   1. Back-left post (furthest)
    //   2. Back-right post  
    //   3. Front-left post
    //   4. Beams + Totes (middle layer)
    //   5. Front-right post (closest - drawn LAST)
    // ============================================================
    
    final inch = 25.4;
    final rackDepth = 32 * inch;
    final rackWidth = (gridCols * (20 * inch + 1.5 * inch)) + (1.5 * inch);
    
    final xMid = rackWidth / 2;
    final zMid = rackDepth / 2;
    
    List<Box3D> backLeftPosts = [];
    List<Box3D> backRightPosts = [];
    List<Box3D> frontLeftPosts = [];
    List<Box3D> frontRightPosts = [];
    List<Box3D> middleLayer = []; // Beams + Totes
    
    for (var box in lumber) {
      bool isPost = box.size.y > box.size.z * 2;
      
      if (isPost) {
        bool isBack = box.position.z > zMid;
        bool isRight = box.position.x > xMid;
        
        if (isBack && !isRight) backLeftPosts.add(box);
        else if (isBack && isRight) backRightPosts.add(box);
        else if (!isBack && !isRight) frontLeftPosts.add(box);
        else frontRightPosts.add(box); // front-right
      } else {
        middleLayer.add(box); // Beams
      }
    }
    
    // Add totes to middle layer
    for (var tote in totes) {
      if (activeTote != null && tote.id == activeTote!.id) continue;
      if (tote.isGhost == true) continue; 
      middleLayer.add(tote);
    }
    
    // Sort middle layer
    int zSort(Box3D a, Box3D b) {
      Vector3 ca = viewMat.transformed3(a.position + a.size / 2);
      Vector3 cb = viewMat.transformed3(b.position + b.size / 2);
      int cmp = cb.z.compareTo(ca.z);
      if (cmp != 0) return cmp;
      return ca.y.compareTo(cb.y);
    }
    middleLayer.sort(zSort);
    
    // Draw in order: back-left, back-right, front-left, middle, front-right
    void drawLumber(Box3D box) {
      if (materialSystem == 'plastic') {
        final isPost = box.size.y > box.size.z * 2;
        _drawCylinder(canvas, box, viewMat, center, isPost: isPost);
      } else {
        _drawCube(canvas, box, viewMat, center);
      }
    }
    for (var box in backLeftPosts) drawLumber(box);
    for (var box in backRightPosts) drawLumber(box);
    for (var box in frontLeftPosts) drawLumber(box);
    for (var box in middleLayer) {
      // middleLayer contains beams (lumber) + totes; only lumber gets cylinder when plastic
      final isBeam = box.id == null && !box.isGhost;
      if (isBeam && materialSystem == 'plastic') {
        _drawCylinder(canvas, box, viewMat, center, isPost: false);
      } else {
        _drawCube(canvas, box, viewMat, center);
      }
    }
    for (var box in frontRightPosts) drawLumber(box);

    // 4. Ghost boxes (parking highlights)
    for (var box in totes) {
      if (box.isGhost == true) _drawCube(canvas, box, viewMat, center);
    }
    
    // ACTIVE GHOST: Draw the single active snap target if it exists
    if (ghostBox != null) {
      _drawCube(canvas, ghostBox!, viewMat, center);
    }

    // 5. Active dragging tote always on top
    if (activeTote != null) {
      _drawCube(canvas, activeTote!, viewMat, center, isDangling: true);
    }
  }

  void _drawFloor(Canvas c, Size size, Matrix4 viewMat, Offset center) {
    // Large floor plane at the same Y level as the runway
    double floorSize = 100000; 
    double rackWidth = 109 * 25.4;
    final inch = 25.4;
    final floorY = (gridRows * 18 * inch) + (10 * inch) + 200.0;
    
    // Position floor globally, centered on the rack
    List<Vector3> floorCorners = [
      Vector3(-floorSize, floorY, -floorSize),
      Vector3(floorSize, floorY, -floorSize),
      Vector3(floorSize, floorY, floorSize),
      Vector3(-floorSize, floorY, floorSize),
    ];

    List<Offset> p = floorCorners.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
    Path path = Path()..moveTo(p[0].dx, p[0].dy);
    for (int i = 1; i < 4; i++) path.lineTo(p[i].dx, p[i].dy);
    path.close();

    // PLATINUM: Support multiple floor textures
    Paint floorPaint;
    if (floorTexture == 'vinyl') {
      // VINYL STYLE (Lighter, Clean Industrial)
      floorPaint = Paint()
        ..shader = ui.Gradient.radial(
          Projection3D.project(Vector3(rackWidth / 2, 0, 0), viewMat, zoom, center),
          floorSize * zoom * 0.4,
          [const Color(0xFFE8E8E8), const Color(0xFFB0B0B0)],
        );
    } else {
      // CONCRETE (Default Dark)
      floorPaint = Paint()
        ..shader = ui.Gradient.radial(
          Projection3D.project(Vector3(rackWidth / 2, 0, 0), viewMat, zoom, center),
          floorSize * zoom * 0.5,
          [const Color(0xFF2A2A2A), const Color(0xFF151515)],
        );
    }
    c.drawPath(path, floorPaint);

    // Draw a subtle "Speckled" concrete effect
    final random = Random(42);
    final specklePaint = Paint()..color = Colors.white.withOpacity(0.05);
    for (int i = 0; i < 500; i++) {
      double rx = (random.nextDouble() - 0.5) * 50000;
      double rz = (random.nextDouble() - 0.5) * 50000;
      Offset specklePos = Projection3D.project(Vector3(rx, 0, rz), viewMat, zoom, center);
      c.drawCircle(specklePos, 1.0 + random.nextDouble() * 3.0, specklePaint);
    }

    // FLOOR GRID: Only draw runway when showRunway is true (i.e. when dragging)
    if (showRunway) {
      _drawFloorGrid(c, viewMat, center, rackWidth);
    }
  }
  
  /// CONTINUOUS FRONTAL RUNWAY (only visible when dragging)
  /// COORDINATE TRUTH:
  /// - Y increases DOWNWARD (Y=0 is top, high Y is floor)
  /// - Z negative = IN FRONT of rack (toward viewer)
  void _drawFloorGrid(Canvas c, Matrix4 viewMat, Offset center, double rackWidth) {
    final inch = 25.4;
    final toteWidth = 20 * inch;
    final toteDepth = 29 * inch;
    
    // MUST match canvas rackBottomY so runway and floor totes align
    final rackHeight = (gridRows * 18 * inch) + (10 * inch);
    final floorY = rackHeight + 200.0; // Same as canvas
    final toteHeight = 15 * inch;

    // Runway dimensions: NEGATIVE Z = toward viewer (front)
    final runwayBackZ = -500.0;    // Back edge: near rack (less negative)
    final runwayFrontZ = -1500.0;  // Front edge: toward viewer (more negative)
    final runwayMinX = -500.0;     // Overhang left
    final runwayMaxX = rackWidth + 500.0; // Overhang right

    // ============================================================
    // 3D EXTRUDED RUNWAY: Cubic volume extruded up to tote height
    // ============================================================

    // Define the 8 corners of the extruded runway volume
    List<Vector3> runwayCorners = [
      // Bottom face (floor level)
      Vector3(runwayMinX, floorY, runwayBackZ),      // Back-Left bottom
      Vector3(runwayMaxX, floorY, runwayBackZ),      // Back-Right bottom
      Vector3(runwayMaxX, floorY, runwayFrontZ),     // Front-Right bottom
      Vector3(runwayMinX, floorY, runwayFrontZ),     // Front-Left bottom
      // Top face (tote height up)
      Vector3(runwayMinX, floorY - toteHeight, runwayBackZ),   // Back-Left top
      Vector3(runwayMaxX, floorY - toteHeight, runwayBackZ),   // Back-Right top
      Vector3(runwayMaxX, floorY - toteHeight, runwayFrontZ),  // Front-Right top
      Vector3(runwayMinX, floorY - toteHeight, runwayFrontZ),  // Front-Left top
    ];

    // Draw the 6 faces of the extruded runway
    List<List<int>> faces = [
      [0, 1, 2, 3], // Bottom face
      [4, 5, 6, 7], // Top face
      [0, 1, 5, 4], // Back face
      [1, 2, 6, 5], // Right face
      [2, 3, 7, 6], // Front face
      [3, 0, 4, 7], // Left face
    ];

    for (var face in faces) {
      List<Offset> p = face.map((i) => Projection3D.project(runwayCorners[i], viewMat, zoom, center)).toList();
      Path facePath = Path()..moveTo(p[0].dx, p[0].dy);
      for (int i = 1; i < p.length; i++) facePath.lineTo(p[i].dx, p[i].dy);
      facePath.close();

      // Different opacity for different faces
      double opacity = 0.15; // Default
      if (face == faces[0]) opacity = 0.25; // Bottom face more visible
      if (face == faces[2]) opacity = 0.20; // Back face (near rack)

      Paint facePaint = Paint()
        ..color = const Color(0xFF00FFFF).withOpacity(opacity)
        ..style = PaintingStyle.fill;

      c.drawPath(facePath, facePaint);

      // Add subtle border
      Paint borderPaint = Paint()
        ..color = const Color(0xFF00FFFF).withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      c.drawPath(facePath, borderPaint);
    }

    // Glowing edge at the back (near rack) - brightest part
    Offset edgeLeft = Projection3D.project(Vector3(runwayMinX, floorY - toteHeight/2, runwayBackZ), viewMat, zoom, center);
    Offset edgeRight = Projection3D.project(Vector3(runwayMaxX, floorY - toteHeight/2, runwayBackZ), viewMat, zoom, center);

    Paint edgeGlow = Paint()
      ..color = const Color(0xFF00FFFF).withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    c.drawLine(edgeLeft, edgeRight, edgeGlow);
    
    // ============================================================
    // GHOST BOX HIGHLIGHT: Show active floor dock target
    // ============================================================
    if (ghostBox != null && ghostBox!.isOrphaned) {
      final snapPos = ghostBox!.position;
      // Box3D position = front-left; box extends +X, +Y, +Z. Back = snapPos.z + toteDepth.
      List<Vector3> snapCorners = [
        Vector3(snapPos.x, floorY, snapPos.z),
        Vector3(snapPos.x + toteWidth, floorY, snapPos.z),
        Vector3(snapPos.x + toteWidth, floorY, snapPos.z + toteDepth),
        Vector3(snapPos.x, floorY, snapPos.z + toteDepth),
        Vector3(snapPos.x, floorY - toteHeight, snapPos.z),
        Vector3(snapPos.x + toteWidth, floorY - toteHeight, snapPos.z),
        Vector3(snapPos.x + toteWidth, floorY - toteHeight, snapPos.z + toteDepth),
        Vector3(snapPos.x, floorY - toteHeight, snapPos.z + toteDepth),
      ];
      
      // Draw bottom face
      List<Offset> bottomFace = snapCorners.sublist(0, 4).map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
      Path bottomPath = Path()..moveTo(bottomFace[0].dx, bottomFace[0].dy);
      for (int i = 1; i < 4; i++) bottomPath.lineTo(bottomFace[i].dx, bottomFace[i].dy);
      bottomPath.close();

      // Draw top face
      List<Offset> topFace = snapCorners.sublist(4, 8).map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
      Path topPath = Path()..moveTo(topFace[0].dx, topFace[0].dy);
      for (int i = 1; i < 4; i++) topPath.lineTo(topFace[i].dx, topFace[i].dy);
      topPath.close();

      // Draw side faces for 3D effect
      List<List<int>> sideFaces = [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7]];
      for (var faceIndices in sideFaces) {
        List<Offset> facePoints = faceIndices.map((i) => Projection3D.project(snapCorners[i], viewMat, zoom, center)).toList();
        Path facePath = Path()..moveTo(facePoints[0].dx, facePoints[0].dy);
        for (int i = 1; i < facePoints.length; i++) facePath.lineTo(facePoints[i].dx, facePoints[i].dy);
        facePath.close();

        Paint facePaint = Paint()
          ..color = const Color(0xFF00FFFF).withOpacity(0.3)
          ..style = PaintingStyle.fill;
        c.drawPath(facePath, facePaint);
      }

      // Bright cyan fill for bottom and top faces
      Paint highlightPaint = Paint()
        ..color = const Color(0xFF00FFFF).withOpacity(0.6)
        ..style = PaintingStyle.fill;

      c.drawPath(bottomPath, highlightPaint);
      c.drawPath(topPath, highlightPaint);

      // Bright borders
      Paint highlightBorder = Paint()
        ..color = const Color(0xFF00FFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;

      c.drawPath(bottomPath, highlightBorder);
      c.drawPath(topPath, highlightBorder);
    }
  }
  
  /// Draw floor-orphaned totes; use same floor Y as runway (gridRows + 200).
  void _drawFloorTote(Canvas canvas, Box3D tote, Matrix4 viewMat, Offset center) {
    final inch = 25.4;
    final floorY = (gridRows * 18 * inch) + (10 * inch) + 200.0;
    final pos = tote.position;
    final shadowPos = Projection3D.project(
      Vector3(pos.x + tote.size.x / 2, floorY + 10, pos.z + tote.size.z / 2),
      viewMat, zoom, center
    );
    canvas.drawCircle(shadowPos, 30 * zoom, Paint()..color = Colors.black45);
    _drawCube(canvas, tote, viewMat, center);
  }

  void _drawShadows(Canvas c, List<Box3D> objects, Matrix4 viewMat, Offset center) {
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);

    final inch = 25.4;
    final floorY = (gridRows * 18 * inch) + (10 * inch) + 200.0;

    for (var box in objects) {
      if (box.isGhost) continue;
      
      // PRO SHADOWS: Project to floorY with forward skew (Light from Top-Back-Left)
      // Height h is (floorY - v.y). 
      List<Vector3> corners = box.getCorners();
      List<Vector3> shadowCorners = corners.map((v) {
        double heightAboveFloor = (floorY - v.y).clamp(0.0, double.infinity);
        // Shift forward (+Z) and right (+X) based on height
        // Adjusted for lower left screen space projection
        return Vector3(v.x + heightAboveFloor * 0.3, floorY, v.z + heightAboveFloor * 0.8);
      }).toList();

      List<Offset> p = shadowCorners.map((v) => 
        Projection3D.project(v, viewMat, zoom, center)
      ).toList();
      
      // Draw shadow footprint (Bottom face of projected shadow)
      Path path = Path()..moveTo(p[4].dx, p[4].dy); 
      for (int i in [5, 6, 7]) path.lineTo(p[i].dx, p[i].dy);
      path.close();
      
      c.drawPath(path, shadowPaint);
    }
  }

  void _drawCube(Canvas c, Box3D box, Matrix4 viewMat, Offset center, {bool isDangling = false}) {
    List<Vector3> corners = box.getCorners();
    
    if (isDangling) {
      // RAGDOLL PHYSICS: Rotate around handle (top center)
      Vector3 pivot = box.getHandlePivot();
      Matrix4 rot = Matrix4.identity()
        ..translate(pivot.x, pivot.y, pivot.z)
        ..rotateX(rotateX)..rotateY(rotateY)
        ..translate(-pivot.x, -pivot.y, -pivot.z);
      for(int i=0; i<corners.length; i++) corners[i] = rot.transformed3(corners[i]);
    }

    // --- SELECTION GLOW (GREEN AURORA) ---
    if (box.isSelected && !box.isGhost) {
      final centerPt = Projection3D.project(box.position + box.size/2, viewMat, zoom, center);
      final glowPaint = Paint()
        ..shader = ui.Gradient.radial(
          centerPt, 
          box.size.x * zoom * 2.0, 
          [Colors.greenAccent.withOpacity(0.6), Colors.transparent]
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
      c.drawCircle(centerPt, box.size.x * zoom * 2.0, glowPaint);
    }

    List<Offset> p = corners.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
    
    // Face Indices: 0=Front, 1=Bottom, 2=Right, 3=Left, 4=Back, 5=Top
    var faces = [
      [0, 1, 2, 3], // 0: Front
      [3, 2, 6, 7], // 1: Bottom (y=h)
      [1, 5, 6, 2], // 2: Right
      [0, 4, 7, 3], // 3: Left
      [4, 5, 6, 7], // 4: Back
      [0, 1, 5, 4], // 5: Top (y=0)
    ];

    // PLATINUM FIX: DRAW ORDER
    // Draw Back/Top/Sides FIRST, then Front LAST so photo is never covered
    List<int> drawOrder = [4, 1, 3, 2, 5, 0]; // Back, Bottom, Left, Right, Top, FRONT
    
    for (int i in drawOrder) {
      // X-Ray Check: Skip back/bottom faces unless X-Ray mode
      // NOTE: We ALWAYS want to see the Top (5) and Front (0)
      if (!box.isXrayMode && (i == 4 || i == 1)) continue; // Skip Back and Bottom if not X-Ray

      Path path = Path()..moveTo(p[faces[i][0]].dx, p[faces[i][0]].dy);
      for (int j = 1; j < 4; j++) path.lineTo(p[faces[i][j]].dx, p[faces[i][j]].dy);
      path.close();

      Paint fill = Paint()..style = PaintingStyle.fill;
      double opacity = box.isXrayMode ? 0.4 : 1.0;

      if (box.isGhost) {
        fill.color = Colors.yellow.withOpacity(0.3);
      } else {
        Color baseColor = box.color;
        if (i == 5) fill.color = _lighten(baseColor, 0.2).withOpacity(opacity); // Top lighter
        else if (i == 1) fill.color = _darken(baseColor, 0.3).withOpacity(opacity); // Bottom darker
        else if (i == 0) fill.color = baseColor.withOpacity(opacity); // Front normal
        else fill.color = _darken(baseColor, 0.1).withOpacity(opacity); // Sides slightly dark
      }

      c.drawPath(path, fill);
      
      Paint borderPaint = Paint()..style = PaintingStyle.stroke..strokeWidth = box.isXrayMode ? 0.5 : 1;
      borderPaint.color = box.isGhost ? Colors.yellow : Colors.black45.withOpacity(box.isXrayMode ? 0.2 : 1.0);
      c.drawPath(path, borderPaint);

      // FACE DISPLAY MODE: QR, PHOTO, HIDDEN, TEXT, TOTE on Front Face (i==0)
      if (i == 0 && !box.isGhost) {
        final pts = [p[faces[i][0]], p[faces[i][1]], p[faces[i][2]], p[faces[i][3]]];
        if (faceDisplayMode == 'qr') {
          final qrData = getQrDataForTote?.call(box.id);
          if (qrData != null && qrData.isNotEmpty) {
            _drawTapedQr(c, path, box, pts, qrData);
          }
        } else if (faceDisplayMode == 'photo' && box.textureImage != null) {
          _drawTapedPhoto(c, path, box, pts);
        } else if (faceDisplayMode == 'text') {
          final contents = getContentsForTote?.call(box.id);
          if (contents != null && contents.isNotEmpty) {
            _drawTapedText(c, path, box, pts, contents);
          }
        } else if (faceDisplayMode == 'tote') {
          final alias = box.displayAlias.trim();
          if (alias.isNotEmpty) {
            _drawTapedText(c, path, box, pts, alias);
          }
        }
        // 'hidden': draw nothing
      }
    }

    // --- LIVING INVENTORY: Draw Emoji Particles (Only in X-Ray Mode) ---
    if (box.isXrayMode && showInteractiveEmojis && box.particles.isNotEmpty) {
      _drawParticles(c, box, viewMat, center);
    }

    // --- LID GEOMETRY (Separate Box with Overhang) ---
    if (!box.isGhost) {
      _drawLid(c, box, viewMat, center, isDangling: isDangling);
    }
  }

  /// Plastic tubular rack: draw cylinder (16 segments) for slender tube look
  void _drawCylinder(Canvas c, Box3D box, Matrix4 viewMat, Offset center, {required bool isPost}) {
    const double inch = 25.4;
    const double radius = 0.5 * inch; // Slender tube (diameter 1")
    const int segments = 16;

    Vector3 boxCenter = box.position + (box.size / 2);
    double length;
    int axis; // 0=X, 1=Y, 2=Z
    if (isPost) {
      length = box.size.y;
      axis = 1;
    } else {
      length = box.size.z;
      axis = 2;
    }

    // Generate cylinder surface points (two circles at each end)
    List<Vector3> topRing = [];
    List<Vector3> bottomRing = [];
    for (int i = 0; i < segments; i++) {
      double angle = (i / segments) * 2 * pi;
      double cx = cos(angle) * radius;
      double cz = sin(angle) * radius;
      if (axis == 1) {
        topRing.add(boxCenter + Vector3(cx, -length / 2, cz));
        bottomRing.add(boxCenter + Vector3(cx, length / 2, cz));
      } else {
        double cy = sin(angle) * radius;
        topRing.add(boxCenter + Vector3(cx, cy, -length / 2));
        bottomRing.add(boxCenter + Vector3(cx, cy, length / 2));
      }
    }

    Color baseColor = box.color;
    Color darkColor = _darken(baseColor, 0.25);
    Color lightColor = _lighten(baseColor, 0.15);

    // Draw side faces (rectangular strips) with gradient
    for (int i = 0; i < segments; i++) {
      int next = (i + 1) % segments;
      List<Vector3> quad = [topRing[i], topRing[next], bottomRing[next], bottomRing[i]];
      List<Offset> p = quad.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
      Path path = Path()..moveTo(p[0].dx, p[0].dy);
      for (int j = 1; j < 4; j++) path.lineTo(p[j].dx, p[j].dy);
      path.close();

      double t = (i + 0.5) / segments;
      Color faceColor = Color.lerp(darkColor, lightColor, t) ?? baseColor;
      c.drawPath(path, Paint()..color = faceColor..style = PaintingStyle.fill);
      c.drawPath(path, Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
    }

    // Draw end caps (ellipses)
    List<Vector3> topCap = topRing;
    List<Offset> topP = topCap.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
    Path topPath = Path()..moveTo(topP[0].dx, topP[0].dy);
    for (int i = 1; i < topP.length; i++) topPath.lineTo(topP[i].dx, topP[i].dy);
    topPath.close();
    c.drawPath(topPath, Paint()..color = lightColor..style = PaintingStyle.fill);
    c.drawPath(topPath, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1.5);

    List<Vector3> bottomCap = bottomRing;
    List<Offset> bottomP = bottomCap.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
    Path bottomPath = Path()..moveTo(bottomP[0].dx, bottomP[0].dy);
    for (int i = 1; i < bottomP.length; i++) bottomPath.lineTo(bottomP[i].dx, bottomP[i].dy);
    bottomPath.close();
    c.drawPath(bottomPath, Paint()..color = darkColor..style = PaintingStyle.fill);
    c.drawPath(bottomPath, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1.5);
  }
  
  /// GOLD BETA: Render MUCH BIGGER bouncing emoji particles inside X-Ray totes
  /// 
  /// Scale: ~4 inch diameter emojis in world space
  /// For 27 gallon totes (~20" x 15" x 29"), this allows 20-30 emojis
  void _drawParticles(Canvas c, Box3D box, Matrix4 viewMat, Offset center) {
    for (var p in box.particles) {
      // Calculate World Position: Box Center + Particle Relative Position
      Vector3 boxCenter = box.position + (box.size / 2);
      Vector3 particleWorldPos = boxCenter + p.pos;
      
      // Project to Screen
      Offset screenPos = Projection3D.project(particleWorldPos, viewMat, zoom, center);
      
      // GOLD BETA: MUCH BIGGER emojis - ~4 inch = ~100mm in world space
      // At typical zoom levels, this should be visible and fit 20-30 per tote
      // Base size is 100mm scaled by zoom, but with minimum visibility
      double worldSizeMm = 100.0; // 4 inches in mm
      double baseFontSize = worldSizeMm * zoom * 0.8; // Scale factor for screen
      double fontSize = baseFontSize.clamp(24.0, 80.0); // Min 24px, max 80px
      
      // Draw Emoji with BIG scaling and depth shadow
      TextPainter tp = TextPainter(
        text: TextSpan(
          text: p.char,
          style: TextStyle(
            fontSize: fontSize,
            shadows: [
              // Multiple shadows for 3D pop effect
              const Shadow(blurRadius: 4, color: Colors.black, offset: Offset(2, 2)),
              Shadow(blurRadius: 8, color: Colors.black.withOpacity(0.5), offset: const Offset(4, 4)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr
      );
      tp.layout();
      
      // Center the emoji text
      tp.paint(c, screenPos - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawLid(Canvas c, Box3D box, Matrix4 viewMat, Offset center, {bool isDangling = false}) {
    // GOLD BETA: THICKER LID for better 3D form
    double lidH = box.size.y * 0.20;
    double overhang = 0.08;
    
    Vector3 lidSize = Vector3(box.size.x * (1 + overhang), lidH, box.size.z * (1 + overhang));
    Vector3 lidPos = Vector3(
      box.position.x - (box.size.x * overhang / 2),
      box.position.y - lidH,
      box.position.z - (box.size.z * overhang / 2)
    );

    Box3D lidBox = Box3D(
      position: lidPos,
      size: lidSize,
      color: box.lidColor,
      isXrayMode: box.isXrayMode,
    );

    List<Vector3> corners = lidBox.getCorners();
    if (isDangling) {
      Vector3 pivot = box.getHandlePivot();
      Matrix4 rot = Matrix4.identity()
        ..translate(pivot.x, pivot.y, pivot.z)
        ..rotateX(rotateX)..rotateY(rotateY)
        ..translate(-pivot.x, -pivot.y, -pivot.z);
      for(int i=0; i<corners.length; i++) corners[i] = rot.transformed3(corners[i]);
    }

    List<Offset> p = corners.map((v) => Projection3D.project(v, viewMat, zoom, center)).toList();
    
    // Face Indices: 0=Front, 1=Bottom, 2=Right, 3=Left, 4=Back, 5=Top
    var faces = [
      [0, 1, 2, 3], // 0: Front
      [3, 2, 6, 7], // 1: Bottom
      [1, 5, 6, 2], // 2: Right
      [0, 4, 7, 3], // 3: Left
      [4, 5, 6, 7], // 4: Back
      [0, 1, 5, 4], // 5: Top
    ];

    double opacity = box.isXrayMode ? 0.4 : 1.0;
    
    if (box.isXrayMode) {
      // X-Ray mode: Draw all visible faces with transparency
      for (int i = 0; i < faces.length; i++) {
        if (i == 4 || i == 1) continue; // Skip back/bottom faces even in x-ray
        
        Path path = Path()..moveTo(p[faces[i][0]].dx, p[faces[i][0]].dy);
        for (int j = 1; j < 4; j++) path.lineTo(p[faces[i][j]].dx, p[faces[i][j]].dy);
        path.close();

        Paint fill = Paint()..style = PaintingStyle.fill;
        if (i == 5) fill.color = _lighten(box.lidColor, 0.1).withOpacity(opacity);
        else if (i == 0) fill.color = box.lidColor.withOpacity(opacity);
        else fill.color = _darken(box.lidColor, 0.1).withOpacity(opacity);

        c.drawPath(path, fill);
        Paint border = Paint()..style = PaintingStyle.stroke..strokeWidth = 0.5;
        border.color = Colors.black45.withOpacity(0.2);
        c.drawPath(path, border);
      }
    } else {
      // GOLD BETA: Non-xray - Draw ONLY Top and Front faces
      // This shows full outer-extent of lid without the left side triangle wedge
      
      // Draw TOP face (brighter)
      Path topPath = Path()..moveTo(p[faces[5][0]].dx, p[faces[5][0]].dy);
      for (int j = 1; j < 4; j++) topPath.lineTo(p[faces[5][j]].dx, p[faces[5][j]].dy);
      topPath.close();
      c.drawPath(topPath, Paint()..color = _lighten(box.lidColor, 0.15)..style = PaintingStyle.fill);
      
      // Draw FRONT face (normal color)
      Path frontPath = Path()..moveTo(p[faces[0][0]].dx, p[faces[0][0]].dy);
      for (int j = 1; j < 4; j++) frontPath.lineTo(p[faces[0][j]].dx, p[faces[0][j]].dy);
      frontPath.close();
      c.drawPath(frontPath, Paint()..color = box.lidColor..style = PaintingStyle.fill);
      
      // Draw RIGHT face (slightly darker) - visible from ISO angle
      Path rightPath = Path()..moveTo(p[faces[2][0]].dx, p[faces[2][0]].dy);
      for (int j = 1; j < 4; j++) rightPath.lineTo(p[faces[2][j]].dx, p[faces[2][j]].dy);
      rightPath.close();
      c.drawPath(rightPath, Paint()..color = _darken(box.lidColor, 0.1)..style = PaintingStyle.fill);
      
      // Draw edge line between TOP and FRONT (the common verts)
      // Top face [0, 1, 5, 4] and Front face [0, 1, 2, 3] share 0 and 1
      Paint edgePaint = Paint()
        ..color = Colors.black54
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      c.drawLine(p[faces[5][0]], p[faces[5][1]], edgePaint);
      
      // Draw outer border for definition
      c.drawPath(topPath, Paint()..color = Colors.black38..style = PaintingStyle.stroke..strokeWidth = 1);
      c.drawPath(frontPath, Paint()..color = Colors.black38..style = PaintingStyle.stroke..strokeWidth = 1);
      c.drawPath(rightPath, Paint()..color = Colors.black38..style = PaintingStyle.stroke..strokeWidth = 1);
    }
  }

  void _drawTapedQr(Canvas c, Path facePath, Box3D box, List<Offset> facePoints, String qrData) {
    c.save();
    if (!facePath.getBounds().isEmpty) c.clipPath(facePath);
    Offset tl = facePoints[0], tr = facePoints[1], br = facePoints[2], bl = facePoints[3];
    Matrix4 skew = Matrix4.identity();
    skew.setEntry(0, 0, tr.dx - tl.dx);
    skew.setEntry(1, 0, tr.dy - tl.dy);
    skew.setEntry(0, 1, bl.dx - tl.dx);
    skew.setEntry(1, 1, bl.dy - tl.dy);
    skew.setEntry(0, 3, tl.dx);
    skew.setEntry(1, 3, tl.dy);
    c.transform(skew.storage);
    try {
      // Match photo layout: polaroid frame (0.10–0.90), inner image area
      const photoRect = Rect.fromLTRB(0.10, 0.10, 0.90, 0.90);
      final polaroidPaint = Paint()..color = Colors.white;
      c.drawRRect(
        RRect.fromRectAndRadius(photoRect, const Radius.circular(0.02)),
        polaroidPaint,
      );
      Rect imageArea = Rect.fromLTRB(
        photoRect.left + 0.02,
        photoRect.top + 0.02,
        photoRect.right - 0.02,
        photoRect.bottom - 0.06,
      );
      // Rasterize QR at 256x256 for crisp rendering (like database icon), then scale to fit
      const int qrPixelSize = 256;
      final recorder = ui.PictureRecorder();
      final qrCanvas = Canvas(recorder);
      qrCanvas.drawRect(Rect.fromLTWH(0, 0, qrPixelSize.toDouble(), qrPixelSize.toDouble()), Paint()..color = Colors.white);
      final qrPainter = QrPainter(
        data: qrData,
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
      );
      qrPainter.paint(qrCanvas, Size(qrPixelSize.toDouble(), qrPixelSize.toDouble()));
      final picture = recorder.endRecording();
      c.save();
      c.translate(imageArea.left, imageArea.top);
      c.scale(imageArea.width / qrPixelSize, imageArea.height / qrPixelSize);
      c.drawPicture(picture);
      c.restore();
      // Tape strips (like photos)
      final tapePaint = Paint()..color = const Color(0xDDDDD0C0);
      if (box.tapeAngles != null && box.tapeAngles!.length >= 4) {
        _drawTapeStrip(c, photoRect.topLeft, box.tapeAngles![0], tapePaint);
        _drawTapeStrip(c, photoRect.topRight, box.tapeAngles![1], tapePaint);
        _drawTapeStrip(c, photoRect.bottomLeft, box.tapeAngles![2], tapePaint);
        _drawTapeStrip(c, photoRect.bottomRight, box.tapeAngles![3], tapePaint);
      }
    } catch (_) {}
    c.restore();
  }

  // PLATINUM FIX: Safe clipPath restoration (only clip if path is valid)
  void _drawTapedPhoto(Canvas c, Path facePath, Box3D box, List<Offset> facePoints) {
    if (box.textureImage == null) return;
    
    c.save();
    // Safe clip: Only apply if the face path has valid bounds
    if (!facePath.getBounds().isEmpty) {
      c.clipPath(facePath);
    }
    
    // --- REAL 3D SKEW TRANSFORMATION ---
    // facePoints: [0: TL, 1: TR, 2: BR, 3: BL] (from _drawCube faces[0])
    Offset tl = facePoints[0];
    Offset tr = facePoints[1];
    Offset br = facePoints[2];
    Offset bl = facePoints[3];

    // Transformation matrix mapping (0,0)->tl, (1,0)->tr, (0,1)->bl
    Matrix4 skew = Matrix4.identity();
    skew.setEntry(0, 0, tr.dx - tl.dx);
    skew.setEntry(1, 0, tr.dy - tl.dy);
    skew.setEntry(0, 1, bl.dx - tl.dx);
    skew.setEntry(1, 1, bl.dy - tl.dy);
    skew.setEntry(0, 3, tl.dx);
    skew.setEntry(1, 3, tl.dy);

    c.transform(skew.storage);
    
    // Now we are in "Unit Coordinates" (0,0 to 1,1) on the 3D face
    Rect photoRect = const Rect.fromLTRB(0.10, 0.10, 0.90, 0.90);

    // Draw polaroid frame
    final polaroidPaint = Paint()..color = Colors.white;
    c.drawRRect(
      RRect.fromRectAndRadius(photoRect, const Radius.circular(0.02)), 
      polaroidPaint
    );
    
    // Draw photo area
    Rect imageArea = Rect.fromLTRB(
      photoRect.left + 0.02, 
      photoRect.top + 0.02, 
      photoRect.right - 0.02, 
      photoRect.bottom - 0.06
    );
    
    paintImage(
      canvas: c,
      rect: imageArea,
      image: box.textureImage!,
      fit: BoxFit.cover,
    );
    
    // Draw Tape Strips
    final tapePaint = Paint()..color = const Color(0xDDDDD0C0);
    if (box.tapeAngles != null) {
      _drawTapeStrip(c, photoRect.topLeft, box.tapeAngles![0], tapePaint);
      _drawTapeStrip(c, photoRect.topRight, box.tapeAngles![1], tapePaint);
      _drawTapeStrip(c, photoRect.bottomLeft, box.tapeAngles![2], tapePaint);
      _drawTapeStrip(c, photoRect.bottomRight, box.tapeAngles![3], tapePaint);
    }
    c.restore();
  }

  /// Draw text in perspective on the face (TEXT and TOTE modes)
  /// Small non-rasterized text with optional scroll; same polaroid frame as photo/QR.
  void _drawTapedText(Canvas c, Path facePath, Box3D box, List<Offset> facePoints, String text) {
    c.save();
    if (!facePath.getBounds().isEmpty) c.clipPath(facePath);
    Offset tl = facePoints[0], tr = facePoints[1], br = facePoints[2], bl = facePoints[3];
    Matrix4 skew = Matrix4.identity();
    skew.setEntry(0, 0, tr.dx - tl.dx);
    skew.setEntry(1, 0, tr.dy - tl.dy);
    skew.setEntry(0, 1, bl.dx - tl.dx);
    skew.setEntry(1, 1, bl.dy - tl.dy);
    skew.setEntry(0, 3, tl.dx);
    skew.setEntry(1, 3, tl.dy);
    c.transform(skew.storage);
    const rect = Rect.fromLTRB(0.10, 0.10, 0.90, 0.90);
    final paint = Paint()..color = Colors.white;
    c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(0.02)), paint);
    final inner = Rect.fromLTRB(rect.left + 0.02, rect.top + 0.02, rect.right - 0.02, rect.bottom - 0.06);
    final lines = text.split(RegExp(r'[\n,;]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (lines.isEmpty) {
      if (box.tapeAngles != null && box.tapeAngles!.length >= 4) {
        final tapePaint = Paint()..color = const Color(0xDDDDD0C0);
        _drawTapeStrip(c, rect.topLeft, box.tapeAngles![0], tapePaint);
        _drawTapeStrip(c, rect.topRight, box.tapeAngles![1], tapePaint);
        _drawTapeStrip(c, rect.bottomLeft, box.tapeAngles![2], tapePaint);
        _drawTapeStrip(c, rect.bottomRight, box.tapeAngles![3], tapePaint);
      }
      c.restore();
      return;
    }
    const maxCharsPerLine = 18;
    final displayLines = lines.map((l) => l.length > maxCharsPerLine ? '${l.substring(0, maxCharsPerLine)}…' : l).toList();
    final joined = displayLines.join('\n');
    // Small non-rasterized text: scale canvas so inner rect maps to design space
    const designW = 72.0;
    const designH = 72.0;
    const fontSize = 7.0;
    final tp = TextPainter(
      text: TextSpan(
        text: joined,
        style: const TextStyle(color: Colors.black87, fontSize: fontSize, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout(maxWidth: designW - 8);
    final textHeight = tp.height;
    final visibleH = designH - 8;
    final scrollRange = (textHeight - visibleH).clamp(0.0, double.infinity);
    final scrollY = scrollRange * textScrollOffset;
    final offsetY = scrollRange > 0 ? -scrollY : (visibleH - textHeight) / 2; // center when short
    c.save();
    c.translate(inner.left, inner.top);
    c.scale(inner.width / designW, inner.height / designH);
    c.clipRect(Rect.fromLTWH(4, 4, designW - 8, designH - 8));
    c.translate(4, 4 + offsetY);
    tp.paint(c, Offset.zero);
    c.restore();
    final tapePaint = Paint()..color = const Color(0xDDDDD0C0);
    if (box.tapeAngles != null && box.tapeAngles!.length >= 4) {
      _drawTapeStrip(c, rect.topLeft, box.tapeAngles![0], tapePaint);
      _drawTapeStrip(c, rect.topRight, box.tapeAngles![1], tapePaint);
      _drawTapeStrip(c, rect.bottomLeft, box.tapeAngles![2], tapePaint);
      _drawTapeStrip(c, rect.bottomRight, box.tapeAngles![3], tapePaint);
    }
    c.restore();
  }

  void _drawTapeStrip(Canvas c, Offset pos, double angle, Paint paint) {
    c.save();
    c.translate(pos.dx, pos.dy);
    c.rotate(angle);
    c.drawRect(const Rect.fromLTWH(-0.05, -0.02, 0.1, 0.04), paint);
    c.restore();
  }

  Color _darken(Color c, double amount) => HSLColor.fromColor(c).withLightness((HSLColor.fromColor(c).lightness - amount).clamp(0.0, 1.0)).toColor();
  Color _lighten(Color c, double amount) => HSLColor.fromColor(c).withLightness((HSLColor.fromColor(c).lightness + amount).clamp(0.0, 1.0)).toColor();

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
