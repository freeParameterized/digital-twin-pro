import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/inventory_state.dart';
import 'tutorial_dialog.dart';
import '../l10n/l10n.dart';

const String _kFirstRunComplete = 'first_run_tutorial_complete';

/// First-run feature walkthrough. Interactive like AI Organizer. "Don't show again" default checked.
class FirstRunTutorialOverlay extends StatefulWidget {
  final Widget child;
  final InventoryState state;
  final bool hasToteSelected;
  final bool hasAnyTotes;

  final VoidCallback? onClosed;
  final VoidCallback? onStep0Demo;
  final void Function(int step)? onStepChanged;
  final bool isDbOpen;

  const FirstRunTutorialOverlay({
    super.key,
    required this.child,
    required this.state,
    this.hasToteSelected = false,
    this.hasAnyTotes = false,
    this.onClosed,
    this.onStep0Demo,
    this.onStepChanged,
    this.isDbOpen = false,
  });

  static Future<bool> isFirstRun() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_kFirstRunComplete) ?? false);
  }

  static Future<void> markComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFirstRunComplete, true);
  }

  /// Reset so tutorial shows again (e.g. from Settings)
  static Future<void> resetForRetest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFirstRunComplete, false);
  }

  @override
  State<FirstRunTutorialOverlay> createState() => _FirstRunTutorialOverlayState();
}

class _FirstRunTutorialOverlayState extends State<FirstRunTutorialOverlay>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  bool _visible = true;
  bool _dontShowAgain = true; // Default CHECKED
  late AnimationController _pulseController;

  static const int _stepCount = 5;

  static List<_StepData> _steps(AppLocalizations l) => [
    _StepData(icon: Icons.touch_app, title: l.firstRunStep0Title, desc: l.firstRunStep0Desc),
    _StepData(icon: Icons.collections, title: l.firstRunStep1Title, desc: l.firstRunStep1Desc),
    _StepData(icon: Icons.camera_alt, title: l.firstRunStep2Title, desc: l.firstRunStep2Desc),
    _StepData(icon: Icons.inventory, title: l.firstRunStep3Title, desc: l.firstRunStep3Desc),
    _StepData(icon: Icons.auto_awesome, title: l.firstRunStep4Title, desc: l.firstRunStep4Desc),
  ];

  @override
  void initState() {
    super.initState();
    // Run add-inventory demo when step 0 shows (pan to A1, yellow slot, add tote)
    if (widget.onStep0Demo != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 400), () {
          widget.onStep0Demo?.call();
        });
      });
    }
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    setState(() => _visible = false);
    if (_dontShowAgain) {
      await FirstRunTutorialOverlay.markComplete();
    }
    widget.onClosed?.call();
  }

  void _skip() => _close();

  void _next() {
    // Fast-exit from Database step (step 3) and final step
    if (_step == _stepCount - 1 || _step == 3) {
      _close();
      return;
    }

    final nextStep = _step + 1;
    setState(() => _step = nextStep);
    widget.onStepChanged?.call(nextStep);
  }

  void _help() {
    TutorialDialog.show(context, widget.state);
  }

  Offset _getSpotlightCenter(Size size) {
    switch (_step) {
      case 0: return Offset(size.width * 0.5, size.height * 0.45);
      case 1: return Offset(size.width - 60, size.height - 120);
      case 2: return Offset(size.width - 60, size.height - 180);
      case 3: return Offset(size.width * 0.5, size.height - 200);
      case 4: return Offset(80, size.height - 95); // Align with AI Organizer (Gemini) FAB
      default: return Offset(size.width * 0.5, size.height * 0.5);
    }
  }

  bool _isInSpotlight(Offset globalPos, Size size) {
    final center = _getSpotlightCenter(size);
    const radius = 90.0;
    final dx = globalPos.dx - center.dx;
    final dy = globalPos.dy - center.dy;
    return (dx * dx + dy * dy) <= (radius * radius);
  }

  bool _isInStepCard(Offset globalPos, Size size) {
    final isDatabaseStep = _step == 3;
    final top = isDatabaseStep ? size.height * 0.35 : 100 + MediaQuery.of(context).padding.top;
    final rect = Rect.fromLTWH(16, top, size.width - 32, 120);
    return rect.contains(globalPos);
  }

  bool _isInHeader(Offset globalPos, Size size) {
    final padding = MediaQuery.of(context).padding;
    final rect = Rect.fromLTWH(16, padding.top + 12, size.width - 32, 80);
    return rect.contains(globalPos);
  }

  bool _isInBottomControls(Offset globalPos, Size size) {
    final padding = MediaQuery.of(context).padding;
    final bottom = padding.bottom + 24;
    final rect = Rect.fromLTWH(16, size.height - bottom - 140, size.width - 32, 140);
    return rect.contains(globalPos);
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return widget.child;

    final accent = widget.state.accentColor;

    final size = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;
    // Spotlight position per step: center for icon visibility
    final spotlightCenter = _getSpotlightCenter(size);
    final stepCardTop = padding.top + 100;
    final isDatabaseStep = _step == 3;

    return Material(
      type: MaterialType.transparency,
      child: SizedBox.expand(
        child: Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                ignoring: isDatabaseStep && widget.isDbOpen,
                child: isDatabaseStep && widget.isDbOpen
                    ? const ColoredBox(color: Color(0x80000000))
                    : CustomPaint(
                        painter: _TutorialDimPainter(
                          dimOpacity: 0.78,
                          spotlightCenter: spotlightCenter,
                          spotlightRadius: 90,
                          accentColor: accent,
                          step: _step,
                        ),
                      ),
              ),
            ),
          // Header (compact, top)
          Positioned(
            top: padding.top + 12,
            left: 16,
            right: 16,
            child: _buildHeader(accent),
          ),
          // Step card - moved up to show icons below; for Database step, closer to middle
          Positioned(
            top: isDatabaseStep ? size.height * 0.35 : stepCardTop,
            left: 16,
            right: 16,
            child: _buildStepCard(accent),
          ),
          // Don't show again + controls - compact at bottom
          Positioned(
            bottom: padding.bottom + 24,
            left: 16,
            right: 16,
            child: _buildBottomControls(accent),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildHeader(Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (_, __) => Icon(
              Icons.school,
              color: accent.withOpacity(0.7 + _pulseController.value * 0.3),
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.firstRunHeader,
                  style: TextStyle(
                    color: accent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  context.l10n.firstRunStepOf(_step + 1, _stepCount),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.firstRunSeeHelp,
                  style: TextStyle(
                    color: accent.withOpacity(0.7),
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _skip,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close, color: Colors.white70, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepCard(Color accent) {
    final data = _steps(context.l10n)[_step];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(_step),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent, width: 2),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(0.2),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(data.icon, color: accent, size: 40),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    data.title,
                    style: TextStyle(
                      color: accent,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.desc,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControls(Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Don't show this again - default CHECKED
          GestureDetector(
            onTap: () => setState(() => _dontShowAgain = !_dontShowAgain),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _dontShowAgain,
                    onChanged: (v) => setState(() => _dontShowAgain = v ?? true),
                    activeColor: accent,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  context.l10n.firstRunDontShow,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: _help,
                child: Text(context.l10n.firstRunHelp, style: TextStyle(color: accent, fontSize: 12)),
              ),
              TextButton(
                onPressed: _skip,
                child: Text(context.l10n.firstRunSkip, style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
              ElevatedButton(
                onPressed: _next,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: Text(
                  _step == 3
                      ? context.l10n.firstRunFinish
                      : (_step < _stepCount - 1 ? context.l10n.firstRunNext : context.l10n.firstRunGotIt),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepData {
  final IconData icon;
  final String title;
  final String desc;
  const _StepData({required this.icon, required this.title, required this.desc});
}

/// Dim overlay with circular spotlight cutout and soft glow.
/// Step 3 (Database): rectangular gradient - darken above, emphasize database area below.
class _TutorialDimPainter extends CustomPainter {
  final double dimOpacity;
  final Offset spotlightCenter;
  final double spotlightRadius;
  final Color accentColor;
  final int step;

  _TutorialDimPainter({
    required this.dimOpacity,
    required this.spotlightCenter,
    required this.spotlightRadius,
    required this.accentColor,
    this.step = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (step == 3) {
      // Database step: rectangular gradient - darken top, lighter at bottom (database area)
      final rect = Rect.fromLTWH(0, 0, size.width, size.height);
      final gradientPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.85),
            Colors.black.withOpacity(0.6),
            Colors.black.withOpacity(0.35),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect);
      canvas.drawRect(rect, gradientPaint);
      return;
    }
    // Default: circular spotlight cutout
    final dimPaint = Paint()..color = Colors.black.withOpacity(dimOpacity);
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: spotlightCenter, radius: spotlightRadius));
    path.fillType = PathFillType.evenOdd;
    canvas.drawPath(path, dimPaint);
    // Soft glow ring around spotlight (semi-elliptical aura)
    final glowRect = Rect.fromCircle(center: spotlightCenter, radius: spotlightRadius * 1.4);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.8,
        colors: [
          Colors.transparent,
          accentColor.withOpacity(0.12),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(glowRect);
    canvas.drawOval(glowRect, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _TutorialDimPainter old) =>
      old.spotlightCenter != spotlightCenter || old.dimOpacity != dimOpacity || old.step != step;
}
