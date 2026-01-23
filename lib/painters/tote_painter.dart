import 'package:flutter/material.dart';
import '../models/tote.dart';

class TotePainter extends CustomPainter {
  final Tote? tote;
  final bool isSelected;
  final bool isIsoView;

  TotePainter({this.tote, required this.isSelected, required this.isIsoView});

  @override
  void paint(Canvas canvas, Size size) {
    if (tote == null) return;

    final paintBody = Paint()..color = const Color(0xFF212121); // Black Plastic
    final paintLid = Paint()..color = const Color(0xFFFFEB3B); // Safety Yellow
    final paintRim = Paint()..color = Colors.black;

    // Selection Glow (Gaussian Blur)
    if (isSelected) {
      canvas.drawRect(
        Rect.fromLTWH(-10, -10, size.width + 20, size.height + 20),
        Paint()..color = const Color(0xFF00E676).withOpacity(0.6)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15)
      );
    }

    if (!isIsoView) {
      // Front View: Simple Trapezoid
      Path p = Path();
      p.moveTo(0, 0); // Top Left
      p.lineTo(size.width, 0); // Top Right
      p.lineTo(size.width * 0.9, size.height); // Bottom Right (Taper)
      p.lineTo(size.width * 0.1, size.height); // Bottom Left (Taper)
      p.close();
      
      canvas.drawPath(p, paintBody);
      // Lid
      canvas.drawRect(Rect.fromLTWH(-2, 0, size.width + 4, 12), paintLid);
    } else {
      // Iso View: 3D Box
      double d = 15.0; // Depth factor
      
      // 1. Draw Side/Top faces first (Background)
      Path top = Path()
        ..moveTo(0, 0)
        ..lineTo(d, -d/2)
        ..lineTo(size.width + d, -d/2)
        ..lineTo(size.width, 0)
        ..close();
      canvas.drawPath(top, paintLid); // Yellow Lid Top

      // 2. Draw Front Face
      Path front = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width * 0.95, size.height)
        ..lineTo(size.width * 0.05, size.height)
        ..close();
      canvas.drawPath(front, paintBody);
      
      // 3. Lid Rim on Front
      canvas.drawRect(Rect.fromLTWH(-2, 0, size.width+4, 10), paintLid);
      
      // 4. Side Face (Right)
      Path side = Path()
        ..moveTo(size.width, 0)
        ..lineTo(size.width + d, -d/2)
        ..lineTo(size.width * 0.95 + d, size.height - d/2)
        ..lineTo(size.width * 0.95, size.height)
        ..close();
      canvas.drawPath(side, Paint()..color = const Color(0xFF424242));
    }
    
    // Tape Label
    if (tote!.contents.isNotEmpty) {
      canvas.drawRect(
        Rect.fromCenter(center: Offset(size.width/2, size.height/3), width: 40, height: 20), 
        Paint()..color = const Color(0xFFE0E0E0)
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
