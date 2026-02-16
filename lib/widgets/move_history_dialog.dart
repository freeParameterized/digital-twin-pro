import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/inventory_state.dart';

/// Move History Dialog — Industry-standard Icons.history
/// "What happened before this moment?" — Scrollable deep history of tote moves
class MoveHistoryDialog extends StatelessWidget {
  const MoveHistoryDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const MoveHistoryDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<InventoryState>(
      builder: (context, state, _) => _buildContent(context, state),
    );
  }

  Widget _buildContent(BuildContext context, InventoryState state) {
    final accent = state.accentColor;

    return Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: BoxConstraints(maxWidth: 400, maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.history, color: accent, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Move History", style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold)),
                        Text("What happened before this moment?", style: TextStyle(color: Colors.white54, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white24, height: 1),
            // Scrollable history
            Flexible(
              child: state.moveHistory.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        "No moves yet.\nDrag totes to see history here.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, fontSize: 14),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: state.moveHistory.length,
                      itemBuilder: (context, i) {
                        final e = state.moveHistory[i];
                        final timeStr = MoveHistoryDialog._formatTime(e.timestamp);
                        return ListTile(
                          leading: Icon(MoveHistoryDialog._iconForAction(e.action), color: accent, size: 20),
                          title: Text(
                            "${e.toteLabel}: ${e.from} → ${e.to}",
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                          subtitle: Text(timeStr, style: TextStyle(color: Colors.white38, fontSize: 10)),
                        );
                      },
                    ),
            ),
            const Divider(color: Colors.white24, height: 1),
            // Footer
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Back to Inventory", style: TextStyle(color: Colors.white70)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
                    child: const Text("Close"),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconForAction(String action) {
    switch (action) {
      case 'SWAP': return Icons.swap_horiz;
      case 'FLOOR': return Icons.download;
      default: return Icons.arrow_forward;
    }
  }

  static String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${dt.month}/${dt.day} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}";
  }
}
