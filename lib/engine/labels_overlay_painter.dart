import 'dart:ui' as ui;
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../models/inventory_state.dart';
import 'projection_3d.dart';

/// EVOLVING COMPOSITE ID: Universal Labels Overlay Painter
/// 
/// Visual Hierarchy:
/// - Slot Letter (A, B, C) = PRIMARY ANCHOR (larger, bold)
/// - Box History (1, 3-4, 3-4-5) = DYNAMIC SUFFIX (smaller, follows)
/// 
/// Evolution States:
/// - A1 = Initial/unmoved state
/// - A3 = Box 3 moved to Slot A
/// - A_3-4 = Boxes 3 and 4 merged in Slot A
/// 
/// Visual "Dirty Flag":
/// - Small colored dot indicates contents changed from initial state
/// - Ensures user knows "something happened" even if box returns home
class LabelsOverlayPainter extends CustomPainter {
  final List<Box3D> totes;
  final Box3D? activeTote;
  final double animValue;
  final bool globalShow;
  final Matrix4 viewMat;
  final double zoom;
  final Offset center;
  final Color themeColor;
  final Map<String, SlotState>? slotStates; // Full slot state tracking
  final Map<String, int>? slotHistory; // Legacy: simple logical index
  final InventoryState? inventoryState; // For convention-based slot letter (ground truth)
  final bool isIso; // ISO view: align label to lid front center; Front view: geometric center

  LabelsOverlayPainter({
    required this.totes,
    required this.activeTote,
    required this.animValue,
    required this.globalShow,
    required this.viewMat,
    required this.zoom,
    required this.center,
    required this.themeColor,
    this.slotStates,
    this.slotHistory,
    this.inventoryState,
    this.isIso = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. DRAW EVOLVED COMPOSITE ID LABELS FOR ALL TOTES
    for (int i = 0; i < totes.length; i++) {
      final tote = totes[i];
      
      // Logic: Always show if Global is ON. If OFF, only show Active during animation.
      bool isAnimating = (tote == activeTote && animValue > 0);
      bool showDuringTransition = isAnimating && animValue < 0.8;
      
      if (!globalShow && !isAnimating && !showDuringTransition) continue;

      bool isActive = (tote == activeTote);
      // ISO: align to lid front center (left of geometric center, above QR/photo); Front: no change
      v.Vector3 labelWorld = isIso
          ? tote.position + v.Vector3(tote.size.x / 2, 0, 0) // Lid front center
          : tote.position + tote.size / 2; // Geometric center
      Offset pos = Projection3D.project(labelWorld, viewMat, zoom, center);
      
      // Get slot state for evolved tag generation
      SlotState? slotState = slotStates?[tote.id];
      
      // Parse slot info from displayAlias or calculate from index
      int row = 0;
      int col = 0;
      List<int> containedBoxIds = [];
      List<int> initialBoxIds = [];
      bool isDirty = false;
      
      if (tote.displayAlias.isNotEmpty && tote.displayAlias.length >= 2) {
        String letter = tote.displayAlias[0].toUpperCase();
        row = letter.codeUnitAt(0) - 'A'.codeUnitAt(0);
        String numPart = tote.displayAlias.substring(1);
        
        // Parse evolved format (A_3-4) or simple (A1)
        if (numPart.contains('_')) {
          numPart = numPart.substring(1); // Remove underscore
        }
        if (numPart.contains('-')) {
          containedBoxIds = numPart.split('-').map((s) => int.tryParse(s) ?? 1).toList();
        } else {
          containedBoxIds = [int.tryParse(numPart) ?? (i + 1)];
        }
        initialBoxIds = [containedBoxIds.first]; // Assume first was original
      } else {
        row = i ~/ 5;
        col = i % 5;
        containedBoxIds = [col + 1];
        initialBoxIds = [col + 1];
      }
      
      // Use SlotState if available for accurate dirty tracking
      if (slotState != null) {
        containedBoxIds = slotState.containedBoxIds;
        initialBoxIds = slotState.initialBoxIds;
        isDirty = slotState.isDirty;
        row = slotState.row;
      }
      
      // Generate slot letter — use convention from inventoryState (ground truth)
      // GHOST FIX: For empty-slot ghosts, use displayAlias directly (avoids wrong label when adding totes)
      int slotCol = slotState?.col ?? col;
      String primaryLetter;
      String boxSuffix = '';
      if (tote.isGhost && tote.displayAlias.isNotEmpty) {
        primaryLetter = tote.displayAlias; // Use as-is for ghosts (correct slot label)
      } else if (row < 0) {
        primaryLetter = '⬇'; // Floor indicator
      } else if (!tote.isGhost) {
        final slotLetter = inventoryState?.getSlotLetterFromConvention(row, slotCol) ?? 'A';
        String evolvedTag = generateEvolvedTag(slotLetter, containedBoxIds, initialBoxIds);
        // NOMENCLATURE: No underscores in display — A_3-4 shows as A3-4, A1_3-4 as A13-4
        primaryLetter = evolvedTag.replaceAll('_', '');
        boxSuffix = '';
      } else if (inventoryState != null) {
        primaryLetter = inventoryState!.formatSlotLabel(row, slotCol);
      } else {
        const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
        primaryLetter = row < letters.length ? letters[row] : 'Z${row - letters.length + 1}';
      }
      
      // EMPHASIS EFFECT: Animated style during camera transition
      double emphasisScale = 1.0;
      double glowIntensity = 0.0;
      
      if (isActive && animValue > 0) {
        emphasisScale = 1.0 + sin(animValue * pi * 4) * 0.15;
        glowIntensity = (1.0 - animValue) * 0.8;
      }
      
      // Determine colors and sizes
      Color primaryColor = Colors.white;
      Color suffixColor = Colors.white70;
      Color bubbleColor = Colors.black54;
      double primaryFontSize = isActive ? 28 : 18; // LARGE for primary anchor
      double suffixFontSize = isActive ? 16 : 11;  // Smaller for suffix
      double padding = isActive ? 14 : 8;
      
      if (isActive) {
        HSLColor hsl = HSLColor.fromColor(themeColor);
        primaryColor = hsl.withHue((hsl.hue + 180) % 360).toColor();
        suffixColor = primaryColor.withOpacity(0.8);
        bubbleColor = themeColor.withOpacity(0.95);
      } else {
        bubbleColor = Colors.black.withOpacity(0.75);
        primaryColor = themeColor;
        suffixColor = themeColor.withOpacity(0.7);
      }

      // Draw GLOW effect during emphasis
      if (glowIntensity > 0) {
        Paint glowPaint = Paint()
          ..color = themeColor.withOpacity(glowIntensity * 0.6)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * emphasisScale);
        canvas.drawCircle(pos, (primaryFontSize + padding) * 1.5, glowPaint);
      }

      // Draw PRIMARY LETTER (Slot anchor - large, bold)
      TextPainter primaryTp = TextPainter(
        text: TextSpan(
          text: primaryLetter,
          style: TextStyle(
            color: primaryColor,
            fontSize: primaryFontSize * emphasisScale,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
            letterSpacing: 1.0,
            shadows: [
              const Shadow(blurRadius: 4, color: Colors.black),
              if (isActive) Shadow(blurRadius: 10, color: themeColor.withOpacity(0.6), offset: const Offset(0, 2)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      primaryTp.layout();
      
      // Draw SUFFIX (Box history - smaller, follows primary)
      TextPainter suffixTp = TextPainter(
        text: TextSpan(
          text: boxSuffix,
          style: TextStyle(
            color: suffixColor,
            fontSize: suffixFontSize * emphasisScale,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
            letterSpacing: 0.5,
            shadows: [
              const Shadow(blurRadius: 2, color: Colors.black),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      suffixTp.layout();
      
      // Calculate total width for centering
      double totalWidth = primaryTp.width + suffixTp.width + 2; // 2px gap
      double totalHeight = max(primaryTp.height, suffixTp.height);
      
      // PERFORMANCE: Skip drawing if label would be too small to read
      if (primaryFontSize * emphasisScale * zoom < 4) continue;
      
      // Draw Bubble with rounded corners
      Rect bgRect = Rect.fromCenter(
        center: pos, 
        width: totalWidth + (padding * 2), 
        height: totalHeight + padding
      );
      
      Paint bubblePaint = Paint()..color = bubbleColor..style = PaintingStyle.fill;
      Paint borderPaint = Paint()
        ..color = isActive ? Colors.white.withOpacity(0.8) : Colors.transparent
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 2.0 : 0;
      
      RRect roundedRect = RRect.fromRectAndRadius(bgRect, Radius.circular(isActive ? 10 : 5));
      canvas.drawRRect(roundedRect, bubblePaint);
      if (isActive) canvas.drawRRect(roundedRect, borderPaint);
      
      // Paint PRIMARY letter (left-aligned within center)
      double startX = pos.dx - totalWidth / 2;
      double baselineY = pos.dy - primaryTp.height / 2;
      primaryTp.paint(canvas, Offset(startX, baselineY));
      
      // Paint SUFFIX (right after primary, baseline aligned)
      double suffixX = startX + primaryTp.width + 2;
      double suffixY = pos.dy - suffixTp.height / 2 + (primaryTp.height - suffixTp.height) * 0.3; // Slight baseline offset
      suffixTp.paint(canvas, Offset(suffixX, suffixY));
      
      // Draw DIRTY FLAG: Subtle glowing orange dot in corner (contents changed)
      if (isDirty) {
        Offset dotPos = Offset(bgRect.right - 6, bgRect.top + 6);
        Paint dirtyGlow = Paint()
          ..color = Colors.orange.withOpacity(0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawCircle(dotPos, 6, dirtyGlow);
        Paint dirtyPaint = Paint()
          ..color = Colors.orangeAccent
          ..style = PaintingStyle.fill;
        canvas.drawCircle(dotPos, 4, dirtyPaint);
      }
      // Draw MERGED indicator: Bluish-cyan dot on opposite corner (combined totes)
      if (!tote.isGhost && containedBoxIds.length > 1) {
        Offset dotPos = Offset(bgRect.left + 6, bgRect.top + 6);
        Paint mergedGlow = Paint()
          ..color = Colors.cyan.withOpacity(0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawCircle(dotPos, 6, mergedGlow);
        Paint mergedPaint = Paint()
          ..color = const Color(0xFF00BCD4) // Bluish-cyan
          ..style = PaintingStyle.fill;
        canvas.drawCircle(dotPos, 4, mergedPaint);
      }
    }

    // 2. DRAW 3D "ROAD SIGN" ARROWS (Only for Active Tote)
    if (activeTote != null && globalShow) {
      _draw3DArrows(canvas, activeTote!);
    }
  }

  void _draw3DArrows(Canvas canvas, Box3D tote) {
    double offsetDist = tote.size.x * 0.85; 
    v.Vector3 center3D = tote.position + tote.size / 2;
    
    v.Vector3 leftPos = v.Vector3(center3D.x - offsetDist, center3D.y, center3D.z - 200); 
    v.Vector3 rightPos = v.Vector3(center3D.x + offsetDist, center3D.y, center3D.z - 200);

    Offset pLeft = Projection3D.project(leftPos, viewMat, zoom, center);
    Offset pRight = Projection3D.project(rightPos, viewMat, zoom, center);

    Paint arrowPaint = Paint()..color = themeColor..style = PaintingStyle.fill;
    double arrowSize = 15.0 * zoom;

    // Left Arrow
    Path pathL = Path();
    pathL.moveTo(pLeft.dx + arrowSize, pLeft.dy - arrowSize);
    pathL.lineTo(pLeft.dx - arrowSize, pLeft.dy); 
    pathL.lineTo(pLeft.dx + arrowSize, pLeft.dy + arrowSize);
    pathL.close();
    canvas.drawPath(pathL, arrowPaint);

    // Right Arrow
    Path pathR = Path();
    pathR.moveTo(pRight.dx - arrowSize, pRight.dy - arrowSize);
    pathR.lineTo(pRight.dx + arrowSize, pRight.dy); 
    pathR.lineTo(pRight.dx - arrowSize, pRight.dy + arrowSize);
    pathR.close();
    canvas.drawPath(pathR, arrowPaint);
  }

  @override
  bool shouldRepaint(covariant LabelsOverlayPainter old) => 
    old.animValue != animValue || 
    old.activeTote != activeTote || 
    old.zoom != zoom ||
    old.globalShow != globalShow ||
    old.isIso != isIso;
}
