import 'package:flutter/material.dart';
import '../models/inventory_state.dart';

/// Shared tutorial dialog - used by Settings and FirstRun overlay
class TutorialDialog {
  static void show(BuildContext context, InventoryState state) {
    final page = [0]; // Mutable ref for StatefulBuilder
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: state.accentColor, width: 1),
          ),
          title: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.school, color: state.accentColor),
                const SizedBox(width: 10),
                Text(
                  page[0] == 0 ? "SUBSCRIPT NOTATION" : "PRO TIPS & TRICKS",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
          ),
          content: SingleChildScrollView(
            child: page[0] == 0
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTutorialItem("A1", "Letter = column, number = row (or vice versa per settings)", state.accentColor),
                      _buildTutorialItem("A3-4", "Slot A, contains Boxes 3 AND 4 (merged)", Colors.cyan),
                      const Divider(color: Colors.white24, height: 30),
                      const Text(
                        "VISUAL INDICATORS:",
                        style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(width: 12, height: 12, margin: const EdgeInsets.only(top: 2), decoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Orange dot = Contents changed (moved). Glowing subtly in corner.",
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(width: 12, height: 12, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(color: Colors.cyan.shade300, shape: BoxShape.circle)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Bluish-cyan dot = Combined/merged totes (multiple boxes in slot).",
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTipItem(Icons.waves, "APPROXIMATIONS (~)", "Use the yellow ~ button to toggle exact vs approximate quantities. Or say 'about 5' when using voice input."),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.mic, "VOICE INPUT", "Mic next to description and quantity: speak to fill fields. Pro mode: vocal quantities for multi-item inventory."),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.qr_code_2, "QR EXPORT", "Generate QR per tote in Database. Toggle fields in Settings > QR Code Export. Use ^/v carets above eye to select all for QR."),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.center_focus_strong, "PAN TO SELECTED", "In Database mode, use the target icon to snap the camera to your last selected box."),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.ads_click, "SELECT TOTE MODE", "Use this mode to quickly tap any box from a wide view to jump straight to its database entry."),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.auto_awesome, "AI ORGANIZER", "The magic wand analyzes your contents and suggests a physical movement plan to group similar items."),
                    ],
                  ),
          ),
          actions: [
            if (page[0] == 0)
              TextButton(
                onPressed: () => setDialogState(() => page[0] = 1),
                child: Text("NEXT", style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold)),
              )
            else
              TextButton(
                onPressed: () => setDialogState(() => page[0] = 0),
                child: const Text("BACK", style: TextStyle(color: Colors.white54)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(page[0] == 0 ? "GOT IT" : "FINISH", style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildTipItem(IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF00FF41), size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(desc, style: const TextStyle(color: Colors.white60, fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildTutorialItem(String notation, String description, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: color.withOpacity(0.5)),
            ),
            child: Text(notation, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontFamily: 'monospace', fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(description, style: const TextStyle(color: Colors.white70, fontSize: 12))),
        ],
      ),
    );
  }
}
