import 'package:flutter/material.dart';

class RackPainter extends CustomPainter {
  final int rows;
  final int cols;
  final bool isIsoView;

  RackPainter({required this.rows, required this.cols, required this.isIsoView});

  @override
  void paint(Canvas canvas, Size size) {
    // Wood Colors
    final paintFace = Paint()..color = const Color(0xFF8D6E63); // Brown 400
    final paintSide = Paint()..color = const Color(0xFF5D4037); // Brown 700 (Shadow)
    final paintTop  = Paint()..color = const Color(0xFFA1887F); // Brown 300 (Highlight)

    // Grid Dimensions
    double pad = 40.0;
    double cellW = (size.width - (pad * 2)) / cols;
    double cellH = (size.height - (pad * 2)) / rows;

    if (!isIsoView) {
      // --- FRONT VIEW (2D Architectural) ---
      final paintStruct = Paint()..color = const Color(0xFF5D4037)..style = PaintingStyle.stroke..strokeWidth = 2.0;
      
      // Draw 2x4 Uprights
      for (int i = 0; i <= cols; i++) {
        double x = pad + (i * cellW);
        canvas.drawRect(Rect.fromLTWH(x - 2, pad, 4, size.height - (pad * 2)), Paint()..color = const Color(0xFF8D6E63));
        canvas.drawRect(Rect.fromLTWH(x - 2, pad, 4, size.height - (pad * 2)), paintStruct);
      }
      
      // Draw 2x2 Rails
      for (int i = 0; i <= rows; i++) {
        double y = pad + (i * cellH);
        canvas.drawRect(Rect.fromLTWH(pad, y - 2, size.width - (pad * 2), 4), Paint()..color = const Color(0xFFA1887F));
      }
    } else {
      // --- ISO VIEW (3D Extrusion) ---
      // We simulate depth by drawing the front face, then offset side face
      
      // Draw Vertical Studs (2x4s)
      for (int i = 0; i <= cols; i++) {
        double x = pad + (i * cellW);
        _drawPrism(canvas, x, pad, 8, size.height - (pad*2), 5, paintFace, paintSide, paintTop);
      }

      // Draw Rails (2x2s)
      for (int i = 0; i <= rows; i++) {
        double y = pad + (i * cellH);
        _drawPrism(canvas, pad, y, size.width - (pad*2), 6, 5, paintFace, paintSide, paintTop);
      }
    }
  }

  // Helper to draw a 3D isometric prism
  void _drawPrism(Canvas c, double x, double y, double w, double h, double depth, Paint face, Paint side, Paint top) {
    // Front Face
    c.drawRect(Rect.fromLTWH(x, y, w, h), face);
    
    // Side Face (Right)
    Path sidePath = Path()
      ..moveTo(x + w, y)
      ..lineTo(x + w + (depth * 0.5), y - (depth * 0.5)) // Iso angle
      ..lineTo(x + w + (depth * 0.5), y + h - (depth * 0.5))
      ..lineTo(x + w, y + h)
      ..close();
    c.drawPath(sidePath, side);

    // Top Face
    Path topPath = Path()
      ..moveTo(x, y)
      ..lineTo(x + (depth * 0.5), y - (depth * 0.5))
      ..lineTo(x + w + (depth * 0.5), y - (depth * 0.5))
      ..lineTo(x + w, y)
      ..close();
    c.drawPath(topPath, top);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
