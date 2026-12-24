import 'dart:convert';
import 'package:free_inventory_management_system/compat/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../models/tote.dart';
import '../models/inventory_state.dart';
import '../l10n/l10n.dart';

/// QR Code generator widget for displaying tote QR codes
/// Full JSON schema with toggleable fields per settings
class QRGeneratorWidget extends StatefulWidget {
  final Tote tote;
  final InventoryState? state;

  const QRGeneratorWidget({
    super.key,
    required this.tote,
    this.state,
  });

  @override
  State<QRGeneratorWidget> createState() => _QRGeneratorWidgetState();

  static String buildQrDataForTote(Tote tote, InventoryState? state) {
    final s = state;
    final Map<String, dynamic> data = {};
    data['id'] = tote.id;
    // Position: row/col (rack slot or -1 for floor). Robust: negative values valid for floor totes.
    if (s == null || s.qrExportPosition) {
      data['row'] = tote.row;
      data['col'] = tote.col;
    }
    // Floor totes (row < 0): always include orphanX/orphanZ when available for complete location
    if (tote.row < 0 && (tote.orphanX != null || tote.orphanZ != null)) {
      if (tote.orphanX != null) data['orphanX'] = tote.orphanX;
      if (tote.orphanZ != null) data['orphanZ'] = tote.orphanZ;
    } else if (s != null && s.qrExportWorldCoords) {
      if (tote.orphanX != null) data['orphanX'] = tote.orphanX;
      if (tote.orphanZ != null) data['orphanZ'] = tote.orphanZ;
    }
    if (s == null || s.qrExportColor) {
      data['bodyColor'] = tote.bodyColor.value;
      data['lidColor'] = tote.lidColor.value;
    }
    if (s == null || s.qrExportDescription) data['contents'] = tote.contents;
    if (s == null || s.qrExportItems || s.qrExportQuantity) {
      data['itemQuantities'] = tote.itemQuantities;
    }
    if (s == null || s.qrExportItems) data['displayAlias'] = s?.getDisplayName(tote) ?? tote.displayAlias;
    if (s == null || s.qrExportPosition) data['style'] = tote.style;
    if (s != null && s.qrExportPhotoPath && tote.photoPath != null) {
      data['photoPath'] = tote.photoPath;
    }
    return jsonEncode(data);
  }

  static String _buildQrData(QRGeneratorWidget w) => buildQrDataForTote(w.tote, w.state);

  static void _showCameraPreview(BuildContext context, QRGeneratorWidget w) {
    final qrData = _buildQrData(w);
    final pretty = const JsonEncoder.withIndent('  ').convert(jsonDecode(qrData));
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(ctx.l10n.qrCameraPreview, style: const TextStyle(color: Color(0xFF00FF41), fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              Text(ctx.l10n.qrHowScanned, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF00FF41), width: 3),
                    boxShadow: [BoxShadow(color: const Color(0xFF00FF41).withOpacity(0.3), blurRadius: 12)],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 124,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(ctx.l10n.qrContains, style: const TextStyle(color: Color(0xFF00FF41), fontSize: 12)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(8)),
                child: SelectableText(pretty, style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace')),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: const Icon(Icons.copy, size: 16, color: Color(0xFF00FF41)),
                label: Text(ctx.l10n.qrCopyJson, style: const TextStyle(color: Color(0xFF00FF41))),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: pretty));
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(ctx.l10n.qrCopied)));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

}

class _QRGeneratorWidgetState extends State<QRGeneratorWidget> {
  @override
  Widget build(BuildContext context) {
    final qrData = QRGeneratorWidget._buildQrData(widget);

    return Dialog(
      backgroundColor: Colors.black,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.qrToteTitle,
              style: const TextStyle(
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
              widget.tote.row < 0 ? context.l10n.qrFloor : (widget.state?.formatLocationDisplay(widget.tote.row, widget.tote.col) ?? context.l10n.qrRowCol(widget.tote.row + 1, widget.tote.col + 1)),
              style: const TextStyle(color: Colors.white70),
            ),
            if (widget.tote.contents.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  widget.tote.contents,
                  style: const TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.search, size: 24, color: Color(0xFF00FF41)),
                  tooltip: context.l10n.qrPreviewTooltip,
                  onPressed: () => QRGeneratorWidget._showCameraPreview(context, widget),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  icon: const Icon(Icons.share, size: 18, color: Color(0xFF00FF41)),
                  label: Text(context.l10n.qrExportPng, style: const TextStyle(color: Color(0xFF00FF41))),
                  onPressed: () async {
                    try {
                      final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
                      if (qrValidationResult.status == QrValidationStatus.valid) {
                        final painter = QrPainter.withQr(qr: qrValidationResult.qrCode!, gapless: true);
                        final picData = await painter.toImageData(256);
                        if (picData != null && context.mounted) {
                          final dir = await getTemporaryDirectory();
                          final label = widget.state?.getDisplayName(widget.tote) ?? widget.tote.displayAlias;
                          final f = File('${dir.path}/qr_$label.png');
                          await f.writeAsBytes(picData.buffer.asUint8List());
                          await Share.shareXFiles([XFile(f.path)], text: context.l10n.qrShareText(label));
                        }
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.qrExportError('$e'))));
                      }
                    }
                  },
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00FF41),
                    foregroundColor: Colors.black,
                  ),
                  child: Text(context.l10n.commonClose),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

