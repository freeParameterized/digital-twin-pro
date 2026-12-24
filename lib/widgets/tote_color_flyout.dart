import 'package:flutter/material.dart';
import '../models/tote.dart';
import '../models/inventory_state.dart';
import '../l10n/l10n.dart';

/// Shared color palette (matches settings)
const List<Color> _colorPalette = [
  Color(0xFF212121),
  Color(0xFF5D4037),
  Colors.blueGrey,
  Colors.yellow,
  Colors.orange,
  Colors.redAccent,
  Color(0xFF00FF41),
  Colors.cyan,
];

/// Left-edge vertical flyout for per-tote body/lid color.
/// Dismiss: swipe left or tap collapse arrow.
/// Non-blocking: canvas remains pannable/clickable.
class ToteColorFlyout extends StatefulWidget {
  final Tote tote;
  final InventoryState state;
  final Function(Color body, Color lid) onColorsChanged;
  final VoidCallback onDismiss;
  /// When set, applies color to all these tote IDs (batch mode)
  final List<String>? batchToteIds;

  const ToteColorFlyout({
    super.key,
    required this.tote,
    required this.state,
    required this.onColorsChanged,
    required this.onDismiss,
    this.batchToteIds,
  });

  @override
  State<ToteColorFlyout> createState() => _ToteColorFlyoutState();
}

class _ToteColorFlyoutState extends State<ToteColorFlyout>
    with SingleTickerProviderStateMixin {
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(-1, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    _slideController.forward();
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  void _dismiss() async {
    await _slideController.reverse();
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          if (d.primaryVelocity != null && d.primaryVelocity! < -100) {
            _dismiss();
          }
        },
        child: SlideTransition(
          position: _slideAnimation,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 100,
              decoration: BoxDecoration(
                color: widget.state.cardColor.withOpacity(0.95),
                border: Border(
                  right: BorderSide(
                    color: widget.state.accentColor.withOpacity(0.3),
                    width: 1,
                  ),
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    // Collapse arrow (points left)
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _dismiss,
                        color: widget.state.accentColor,
                        tooltip: context.l10n.toteColorCollapse,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.batchToteIds != null
                          ? context.l10n.toteColorBatchCount(widget.batchToteIds!.length)
                          : widget.state.getDisplayName(widget.tote),
                      style: TextStyle(
                        color: widget.state.textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Body color
                    Text(
                      context.l10n.toteColorBody,
                      style: TextStyle(
                        color: widget.state.textColor.withOpacity(0.7),
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildVerticalSwatch(
                      current: widget.tote.bodyColor,
                      onSelect: (c) => widget.onColorsChanged(c, widget.tote.lidColor),
                    ),
                    if (widget.batchToteIds != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(context.l10n.toteColorAppliesAll, style: TextStyle(color: widget.state.textColor.withOpacity(0.5), fontSize: 9)),
                      ),
                    const SizedBox(height: 16),
                    // Lid color
                    Text(
                      context.l10n.toteColorLid,
                      style: TextStyle(
                        color: widget.state.textColor.withOpacity(0.7),
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildVerticalSwatch(
                      current: widget.tote.lidColor,
                      onSelect: (c) => widget.onColorsChanged(widget.tote.bodyColor, c),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalSwatch({
    required Color current,
    required Function(Color) onSelect,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: _colorPalette.map((c) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: GestureDetector(
            onTap: () => onSelect(c),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _colorEquals(current, c)
                      ? widget.state.accentColor
                      : Colors.white24,
                  width: 2,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  bool _colorEquals(Color a, Color b) =>
      a.red == b.red && a.green == b.green && a.blue == b.blue;
}
