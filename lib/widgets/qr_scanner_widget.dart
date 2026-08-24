import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:free_inventory_management_system/compat/io.dart';
import '../models/tote.dart';

/// QR Code scanner widget using mobile_scanner
class QRScannerWidget extends StatefulWidget {
  final Function(Tote)? onQRScanned;

  const QRScannerWidget({
    super.key,
    this.onQRScanned,
  });

  @override
  State<QRScannerWidget> createState() => _QRScannerWidgetState();
}

class _QRScannerWidgetState extends State<QRScannerWidget> {
  final MobileScannerController _controller = MobileScannerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          if (Platform.isAndroid || Platform.isIOS)
            MobileScanner(
              controller: _controller,
              onDetect: (capture) {
                final List<Barcode> barcodes = capture.barcodes;
                for (final barcode in barcodes) {
                  if (barcode.rawValue != null) {
                    _handleQRCode(barcode.rawValue!);
                  }
                }
              },
            )
          else
            const Center(
              child: Text(
                'Camera scanner is only available on mobile devices.\nFor Windows, please use the manual entry or QR image upload.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
            ),
          // Overlay with scanning frame
          CustomPaint(
            painter: QRScannerOverlayPainter(),
            size: MediaQuery.of(context).size,
          ),
        ],
      ),
    );
  }

  void _handleQRCode(String qrData) {
    // Parse QR data (assuming format: "TOTE_ID:${toteId}")
    if (qrData.startsWith('TOTE_ID:')) {
      final toteId = qrData.substring(8);
      // TODO: Load tote from database and call onQRScanned
      // For now, create a dummy tote
      final tote = Tote(
        id: toteId,
        row: 1,
        col: 1,
      );
      
      if (widget.onQRScanned != null) {
        widget.onQRScanned!(tote);
      }
      
      Navigator.of(context).pop();
    }
  }
}

/// Overlay painter for QR scanner frame
class QRScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.5)
      ..style = PaintingStyle.fill;

    // Draw darkened overlay
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Draw scanning frame (center square)
    final frameSize = size.width * 0.7;
    final frameLeft = (size.width - frameSize) / 2;
    final frameTop = (size.height - frameSize) / 2;
    final frameRect = Rect.fromLTWH(frameLeft, frameTop, frameSize, frameSize);

    // Clear the frame area
    final clearPaint = Paint()
      ..color = Colors.transparent
      ..blendMode = BlendMode.clear;
    canvas.drawRect(frameRect, clearPaint);

    // Draw frame border (neon green)
    final borderPaint = Paint()
      ..color = const Color(0xFF00FF41)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawRect(frameRect, borderPaint);

    // Draw corner indicators
    final cornerLength = 30.0;
    final cornerPaint = Paint()
      ..color = const Color(0xFF00FF41)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    // Top-left
    canvas.drawLine(
      Offset(frameLeft, frameTop),
      Offset(frameLeft + cornerLength, frameTop),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(frameLeft, frameTop),
      Offset(frameLeft, frameTop + cornerLength),
      cornerPaint,
    );

    // Top-right
    canvas.drawLine(
      Offset(frameLeft + frameSize, frameTop),
      Offset(frameLeft + frameSize - cornerLength, frameTop),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(frameLeft + frameSize, frameTop),
      Offset(frameLeft + frameSize, frameTop + cornerLength),
      cornerPaint,
    );

    // Bottom-left
    canvas.drawLine(
      Offset(frameLeft, frameTop + frameSize),
      Offset(frameLeft + cornerLength, frameTop + frameSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(frameLeft, frameTop + frameSize),
      Offset(frameLeft, frameTop + frameSize - cornerLength),
      cornerPaint,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(frameLeft + frameSize, frameTop + frameSize),
      Offset(frameLeft + frameSize - cornerLength, frameTop + frameSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(frameLeft + frameSize, frameTop + frameSize),
      Offset(frameLeft + frameSize, frameTop + frameSize - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(QRScannerOverlayPainter oldDelegate) => false;
}

