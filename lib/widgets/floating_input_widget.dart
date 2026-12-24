import 'dart:ui';
import 'package:flutter/material.dart';
import '../l10n/l10n.dart';

/// FLOATING INPUT WIDGET
/// 
/// Solves keyboard overlap issue by positioning input at TOP of screen
/// using OverlayEntry - keyboard pushes nothing because input is already above it.
/// 
/// Features:
/// - Floats at SafeArea top + padding
/// - TextField + distinct Enter button
/// - Main game view remains visible (dimmed optional)
/// - Auto-dismiss on submit or cancel
class FloatingInputOverlay {
  static OverlayEntry? _currentEntry;
  static bool get isShowing => _currentEntry != null;
  
  /// Show floating input at top of screen
  /// 
  /// [context] - BuildContext for overlay insertion
  /// [onSubmit] - Callback with entered text
  /// [onCancel] - Optional cancel callback
  /// [hintText] - Placeholder text
  /// [accentColor] - Theme accent color for styling
  /// [initialValue] - Pre-fill text
  static void show({
    required BuildContext context,
    required Function(String) onSubmit,
    VoidCallback? onCancel,
    String? hintText,
    Color accentColor = const Color(0xFF00FF41),
    String initialValue = '',
    bool showDimmer = true,
  }) {
    // Dismiss any existing overlay first
    dismiss();
    
    final controller = TextEditingController(text: initialValue);
    final focusNode = FocusNode();
    
    _currentEntry = OverlayEntry(
      builder: (context) => _FloatingInputContent(
        controller: controller,
        focusNode: focusNode,
        hintText: hintText ?? context.l10n.inputEnterValue,
        accentColor: accentColor,
        showDimmer: showDimmer,
        onSubmit: (value) {
          dismiss();
          onSubmit(value);
        },
        onCancel: () {
          dismiss();
          onCancel?.call();
        },
      ),
    );
    
    Overlay.of(context).insert(_currentEntry!);
    
    // Auto-focus after frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusNode.requestFocus();
    });
  }
  
  /// Dismiss the floating input
  static void dismiss() {
    _currentEntry?.remove();
    _currentEntry = null;
  }
}

class _FloatingInputContent extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final Color accentColor;
  final bool showDimmer;
  final Function(String) onSubmit;
  final VoidCallback onCancel;
  
  const _FloatingInputContent({
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.accentColor,
    required this.showDimmer,
    required this.onSubmit,
    required this.onCancel,
  });
  
  @override
  State<_FloatingInputContent> createState() => _FloatingInputContentState();
}

class _FloatingInputContentState extends State<_FloatingInputContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  
  @override
  void initState() {
    super.initState();
    
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    
    _animController.forward();
  }
  
  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }
  
  void _handleSubmit() {
    final value = widget.controller.text.trim();
    if (value.isNotEmpty) {
      widget.onSubmit(value);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final topPadding = mediaQuery.padding.top;
    
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Dimmer background (tap to cancel)
          if (widget.showDimmer)
            FadeTransition(
              opacity: _fadeAnim,
              child: GestureDetector(
                onTap: widget.onCancel,
                child: Container(
                  color: Colors.black.withOpacity(0.5),
                ),
              ),
            ),
          
          // Floating input at top
          Positioned(
            top: topPadding + 20,
            left: 16,
            right: 16,
            child: SlideTransition(
              position: _slideAnim,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E1E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: widget.accentColor.withOpacity(0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.accentColor.withOpacity(0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      // Cancel button
                      IconButton(
                        onPressed: widget.onCancel,
                        icon: const Icon(Icons.close),
                        color: Colors.white54,
                        iconSize: 24,
                      ),
                      
                      // Text field (expanded)
                      Expanded(
                        child: TextField(
                          controller: widget.controller,
                          focusNode: widget.focusNode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                          ),
                          decoration: InputDecoration(
                            hintText: widget.hintText,
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.3),
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handleSubmit(),
                        ),
                      ),
                      
                      const SizedBox(width: 8),
                      
                      // Submit button (distinct "Enter")
                      Container(
                        decoration: BoxDecoration(
                          color: widget.accentColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          onPressed: _handleSubmit,
                          icon: const Icon(Icons.arrow_forward),
                          color: Colors.black,
                          iconSize: 28,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// FLOATING NUMBER INPUT
/// 
/// Specialized floating input for numeric entry with +/- buttons
class FloatingNumberInput {
  static OverlayEntry? _currentEntry;
  
  static void show({
    required BuildContext context,
    required Function(int) onSubmit,
    VoidCallback? onCancel,
    String? label,
    int initialValue = 1,
    int minValue = 0,
    int maxValue = 999,
    Color accentColor = const Color(0xFF00FF41),
  }) {
    _currentEntry?.remove();
    
    _currentEntry = OverlayEntry(
      builder: (context) => _FloatingNumberContent(
        label: label ?? context.l10n.inputQuantity,
        initialValue: initialValue,
        minValue: minValue,
        maxValue: maxValue,
        accentColor: accentColor,
        onSubmit: (value) {
          _currentEntry?.remove();
          _currentEntry = null;
          onSubmit(value);
        },
        onCancel: () {
          _currentEntry?.remove();
          _currentEntry = null;
          onCancel?.call();
        },
      ),
    );
    
    Overlay.of(context).insert(_currentEntry!);
  }
  
  static void dismiss() {
    _currentEntry?.remove();
    _currentEntry = null;
  }
}

class _FloatingNumberContent extends StatefulWidget {
  final String label;
  final int initialValue;
  final int minValue;
  final int maxValue;
  final Color accentColor;
  final Function(int) onSubmit;
  final VoidCallback onCancel;
  
  const _FloatingNumberContent({
    required this.label,
    required this.initialValue,
    required this.minValue,
    required this.maxValue,
    required this.accentColor,
    required this.onSubmit,
    required this.onCancel,
  });
  
  @override
  State<_FloatingNumberContent> createState() => _FloatingNumberContentState();
}

class _FloatingNumberContentState extends State<_FloatingNumberContent> {
  late int _value;
  
  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }
  
  void _increment() {
    setState(() {
      _value = (_value + 1).clamp(widget.minValue, widget.maxValue);
    });
  }
  
  void _decrement() {
    setState(() {
      _value = (_value - 1).clamp(widget.minValue, widget.maxValue);
    });
  }
  
  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Dimmer
          GestureDetector(
            onTap: widget.onCancel,
            child: Container(color: Colors.black.withOpacity(0.5)),
          ),
          
          // Floating number picker
          Positioned(
            top: topPadding + 20,
            left: 32,
            right: 32,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.accentColor.withOpacity(0.5),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.accentColor.withOpacity(0.2),
                    blurRadius: 20,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Label
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 14,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Number controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Minus button
                      _buildCircleButton(
                        icon: Icons.remove,
                        onPressed: _decrement,
                        enabled: _value > widget.minValue,
                      ),
                      
                      // Value display
                      Container(
                        width: 100,
                        alignment: Alignment.center,
                        child: Text(
                          '$_value',
                          style: TextStyle(
                            color: widget.accentColor,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      
                      // Plus button
                      _buildCircleButton(
                        icon: Icons.add,
                        onPressed: _increment,
                        enabled: _value < widget.maxValue,
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: widget.onCancel,
                          child: Text(
                            context.l10n.inputCancelCaps,
                            style: const TextStyle(color: Colors.white54),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => widget.onSubmit(_value),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.accentColor,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            context.l10n.inputConfirmCaps,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onPressed,
    required bool enabled,
  }) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: enabled 
            ? widget.accentColor.withOpacity(0.2)
            : Colors.white.withOpacity(0.05),
      ),
      child: IconButton(
        onPressed: enabled ? onPressed : null,
        icon: Icon(icon),
        iconSize: 32,
        color: enabled ? widget.accentColor : Colors.white24,
      ),
    );
  }
}

/// GEMINI FLASH PREVIEW OVERLAY
/// 
/// Long-press "peek" mechanic - shows preview while held, dismisses on release
/// Uses a scroll icon trigger with instant flash effect
class GeminiFlashPreview {
  static OverlayEntry? _currentEntry;
  
  /// Show preview overlay (call on long press start)
  static void show({
    required BuildContext context,
    required Widget previewContent,
    Color backdropColor = const Color(0x99000000),
  }) {
    _currentEntry?.remove();
    
    _currentEntry = OverlayEntry(
      builder: (context) => _FlashPreviewContent(
        content: previewContent,
        backdropColor: backdropColor,
      ),
    );
    
    Overlay.of(context).insert(_currentEntry!);
  }
  
  /// Dismiss preview (call on long press end/cancel)
  static void dismiss() {
    _currentEntry?.remove();
    _currentEntry = null;
  }
  
  /// Check if preview is currently showing
  static bool get isShowing => _currentEntry != null;
}

class _FlashPreviewContent extends StatefulWidget {
  final Widget content;
  final Color backdropColor;
  
  const _FlashPreviewContent({
    required this.content,
    required this.backdropColor,
  });
  
  @override
  State<_FlashPreviewContent> createState() => _FlashPreviewContentState();
}

class _FlashPreviewContentState extends State<_FlashPreviewContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    )..forward();
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Stack(
        children: [
          // Backdrop with blur — tap to dismiss
          GestureDetector(
            onTap: () => GeminiFlashPreview.dismiss(),
            child: Container(
              color: widget.backdropColor,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          
          // Preview content centered
          Center(
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.9, end: 1.0).animate(
                CurvedAnimation(parent: _controller, curve: Curves.easeOut),
              ),
              child: widget.content,
            ),
          ),
          
          // Instruction text at bottom
          Positioned(
            bottom: 50,
            left: 0,
            right: 0,
            child: FadeTransition(
              opacity: _controller,
              child: Text(
                context.l10n.inputTapDismiss,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// SCROLL ICON BUTTON with Short-Press Preview
/// 
/// Material unfold_more icon (two ^s) — tap to show preview, tap backdrop to dismiss
class ScrollPreviewButton extends StatelessWidget {
  final Widget previewContent;
  final Color accentColor;
  final double size;
  
  const ScrollPreviewButton({
    super.key,
    required this.previewContent,
    this.accentColor = const Color(0xFF00FF41),
    this.size = 48,
  });
  
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        GeminiFlashPreview.show(
          context: context,
          previewContent: previewContent,
        );
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: accentColor.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withOpacity(0.3)),
        ),
        child: Icon(
          Icons.unfold_more, // Scroll/script icon
          color: accentColor,
          size: size * 0.6,
        ),
      ),
    );
  }
}
