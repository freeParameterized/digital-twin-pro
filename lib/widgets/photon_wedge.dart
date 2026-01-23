import 'package:flutter/material.dart';

class PhotonWedge extends StatelessWidget {
  final int currentPhotons;
  final int maxPhotons;

  const PhotonWedge({
    super.key, 
    required this.currentPhotons, 
    this.maxPhotons = 100
  });

  @override
  Widget build(BuildContext context) {
    final double percentage = (currentPhotons / maxPhotons).clamp(0.0, 1.0);

    return SizedBox(
      width: 40,
      height: 100,
      child: CustomPaint(
        painter: _WedgePainter(percentage: percentage),
      ),
    );
  }
}

class _WedgePainter extends CustomPainter {
  final double percentage;

  _WedgePainter({required this.percentage});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    
    // Wedge Shape (Wider top)
    final Path path = Path();
    final double topWidth = size.width;
    final double bottomWidth = size.width * 0.4;
    final double xOffset = (topWidth - bottomWidth) / 2;

    path.moveTo(xOffset, size.height); 
    path.lineTo(size.width - xOffset, size.height); 
    path.lineTo(size.width, 0); 
    path.lineTo(0, 0); 
    path.close();

    // Background (Dark)
    paint.color = Colors.grey[900]!;
    canvas.drawPath(path, paint);

    // Gradient Fill
    canvas.save();
    canvas.clipPath(path);

    final double fillHeight = size.height * percentage;
    final Rect fillRect = Rect.fromLTWH(0, size.height - fillHeight, size.width, fillHeight);

    paint.shader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        const Color(0xFFFF0000), 
        const Color(0xFFFFFF00),
        const Color(0xFF00FF41),
      ],
      stops: const [0.2, 0.5, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(fillRect, paint);
    canvas.restore();

    // Border
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(_WedgePainter oldDelegate) => oldDelegate.percentage != percentage;
}
