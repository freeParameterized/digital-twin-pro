import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/tote.dart';
import '../models/inventory_state.dart';

/// QR Code generator widget for displaying tote QR codes
/// Full JSON schema with toggleable fields per settings
class QRGeneratorWidget extends StatelessWidget {
  final Tote tote;
  final InventoryState? state;

  const QRGeneratorWidget({
    super.key,
    required this.tote,
    this.state,
  });

  static String buildQrDataForTote(Tote tote, InventoryState? state) {
    final s = state;
    final Map<String, dynamic> data = {};
    data['id'] = tote.id;
    if (s == null || s.qrExportPosition) {
      data['row'] = tote.row;
      data['col'] = tote.col;
    }
    if (s == null || s.qrExportColor) {
      data['bodyColor'] = tote.bodyColor.value;
      data['lidColor'] = tote.lidColor.value;
    }
    if (s == null || s.qrExportDescription) data['contents'] = tote.contents;
    if (s == null || s.qrExportItems || s.qrExportQuantity) {
      data['itemQuantities'] = tote.itemQuantities;
    }
    if (s == null || s.qrExportItems) data['displayAlias'] = tote.displayAlias;
    if (s == null || s.qrExportPosition) data['style'] = tote.style;
    if (s != null && s.qrExportWorldCoords) {
      if (tote.orphanX != null) data['orphanX'] = tote.orphanX;
      if (tote.orphanZ != null) data['orphanZ'] = tote.orphanZ;
    }
    if (s != null && s.qrExportPhotoPath && tote.photoPath != null) {
      data['photoPath'] = tote.photoPath;
    }
    return jsonEncode(data);
  }

  String _buildQrData() => buildQrDataForTote(tote, state);

  @override
  Widget build(BuildContext context) {
    final qrData = _buildQrData();

    return Dialog(
      backgroundColor: Colors.black,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tote QR Code',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 200.0,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Row: ${tote.row}, Col: ${tote.col}',
              style: const TextStyle(color: Colors.white70),
            ),
            if (tote.contents.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  tote.contents,
                  style: const TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00FF41),
                foregroundColor: Colors.black,
              ),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

