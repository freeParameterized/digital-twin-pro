import 'package:flutter/material.dart';
import '../models/inventory_state.dart';
import '../l10n/l10n.dart';

/// Shared tutorial dialog - used by Settings and FirstRun overlay
class TutorialDialog {
  static void show(BuildContext context, InventoryState state) {
    final page = [0]; // Mutable ref for StatefulBuilder
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l = context.l10n;
          return AlertDialog(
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
                Flexible(
                  child: Text(
                  page[0] == 0 ? l.tutorialSubscriptTitle : l.tutorialProTipsTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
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
                      _buildTutorialItem("A1", l.tutorialNotationA1, state.accentColor),
                      _buildTutorialItem("A3-4", l.tutorialNotationA34, Colors.cyan),
                      const Divider(color: Colors.white24, height: 30),
                      Text(
                        l.tutorialVisualIndicators,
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
                              l.tutorialOrangeDot,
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
                              l.tutorialCyanDot,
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
                      _buildTipItem(Icons.waves, l.tutorialTipApproxTitle, l.tutorialTipApproxBody),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.mic, l.tutorialTipVoiceTitle, l.tutorialTipVoiceBody),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.qr_code_2, l.tutorialTipQrTitle, l.tutorialTipQrBody),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.center_focus_strong, l.tutorialTipPanTitle, l.tutorialTipPanBody),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.ads_click, l.tutorialTipSelectTitle, l.tutorialTipSelectBody),
                      const SizedBox(height: 15),
                      _buildTipItem(Icons.auto_awesome, l.tutorialTipAiTitle, l.tutorialTipAiBody),
                    ],
                  ),
          ),
          actions: [
            if (page[0] == 0)
              TextButton(
                onPressed: () => setDialogState(() => page[0] = 1),
                child: Text(l.tutorialNext, style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold)),
              )
            else
              TextButton(
                onPressed: () => setDialogState(() => page[0] = 0),
                child: Text(l.tutorialBack, style: TextStyle(color: Colors.white54)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(page[0] == 0 ? l.tutorialGotIt : l.tutorialFinish, style: TextStyle(color: state.accentColor, fontWeight: FontWeight.bold)),
            ),
          ],
        );
        },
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
