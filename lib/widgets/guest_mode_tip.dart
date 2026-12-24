import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/guest_demo.dart';
import '../l10n/l10n.dart';

/// Pulsing light-bulb tip. Optional: fill test data, or [More] for demo limits.
class GuestModeTip extends StatelessWidget {
  final bool expanded;
  final bool showMore;
  final VoidCallback onBulbTap;
  final VoidCallback onFillTestData;
  final VoidCallback onMore;
  final VoidCallback onDismiss;

  const GuestModeTip({
    super.key,
    required this.expanded,
    required this.showMore,
    required this.onBulbTap,
    required this.onFillTestData,
    required this.onMore,
    required this.onDismiss,
  });

  Future<void> _contactSupport() async {
    final uri = Uri(
      scheme: 'mailto',
      path: GuestDemo.supportEmail,
      query: 'subject=Digital Twin Pro demo feature request',
    );
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      right: 12,
      child: expanded ? _card(context) : _GuestTipBulb(onTap: onBulbTap),
    );
  }

  Widget _card(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
          decoration: BoxDecoration(
            color: const Color(0xF0121A24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFFD54F), width: 1.4),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.lightbulb, color: Color(0xFFFFD54F), size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.l10n.guestTipTitle,
                      style: TextStyle(
                        color: Color(0xFFFFD54F),
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.guestTipDismiss,
                    onPressed: onDismiss,
                    icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                  ),
                ],
              ),
              Text(
                context.l10n.guestTipBody,
                style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
              ),
              if (showMore) ...[
                const SizedBox(height: 10),
                Text(
                  context.l10n.guestTipMoreBody,
                  style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.35),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _contactSupport,
                  child: Text(context.l10n.guestTipContact(GuestDemo.supportEmail)),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onFillTestData,
                    icon: const Icon(Icons.science, size: 18),
                    label: Text(context.l10n.guestTipFill),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD54F),
                      foregroundColor: Colors.black,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: onMore,
                    child: Text(showMore ? context.l10n.guestTipLess : context.l10n.guestTipMore),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuestTipBulb extends StatefulWidget {
  final VoidCallback onTap;
  const _GuestTipBulb({required this.onTap});

  @override
  State<_GuestTipBulb> createState() => _GuestTipBulbState();
}

class _GuestTipBulbState extends State<_GuestTipBulb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: Tween(begin: 0.92, end: 1.1).animate(
              CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
            ),
            child: InkWell(
              onTap: widget.onTap,
              customBorder: const CircleBorder(),
              child: Tooltip(
                message: context.l10n.guestTipBulb,
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, child) {
                    final glow = 8 + (_pulse.value * 14);
                    return Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD54F),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFD54F).withOpacity(0.35 + _pulse.value * 0.4),
                            blurRadius: glow,
                            spreadRadius: 2 + _pulse.value * 3,
                          ),
                        ],
                      ),
                      child: child,
                    );
                  },
                  child: const Icon(Icons.lightbulb, color: Color(0xFF1A1A1A), size: 28),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.65),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFD54F), width: 1),
            ),
            child: Text(
              context.l10n.guestTipTap,
              style: TextStyle(
                color: Color(0xFFFFD54F),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
