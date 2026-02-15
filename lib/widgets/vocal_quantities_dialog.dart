import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../services/gemini_service.dart';
import '../services/debug_logger.dart';

/// Vocal Quantities (Experimental): 10s voice input, Gemini parse, bubble UI
class VocalQuantitiesDialog extends StatefulWidget {
  final Tote tote;
  final InventoryState state;
  final VoidCallback onDone;

  const VocalQuantitiesDialog({
    super.key,
    required this.tote,
    required this.state,
    required this.onDone,
  });

  static Future<void> show(BuildContext context, Tote tote, InventoryState state, VoidCallback onDone) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => VocalQuantitiesDialog(tote: tote, state: state, onDone: onDone),
    );
  }

  @override
  State<VocalQuantitiesDialog> createState() => _VocalQuantitiesDialogState();
}

class _VocalQuantitiesDialogState extends State<VocalQuantitiesDialog> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  int _countdown = 10;
  bool _listening = false;
  String _recognizedText = '';
  bool _limitReached = false;
  Map<String, String> _parsedItems = {};
  bool _parsing = false;
  final List<Color> _bubbleColors = [
    const Color(0xFF00FF41),
    Colors.amber,
    Colors.blueAccent,
    Colors.purpleAccent,
    Colors.orangeAccent,
    Colors.tealAccent,
  ];

  @override
  void initState() {
    super.initState();
    _startListening();
  }

  Future<void> _startListening() async {
    final available = await _speech.initialize(
      onError: (e) => DebugLogger().log("VOICE: $e"),
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
    );
    if (!available || !mounted) return;
    setState(() {
      _listening = true;
      _countdown = 10;
      _recognizedText = '';
      _limitReached = false;
    });
    _runCountdown();
    await _speech.listen(
      onResult: (r) {
        if (r.finalResult && r.recognizedWords.isNotEmpty && mounted) {
          setState(() {
            _recognizedText = _recognizedText.isEmpty ? r.recognizedWords : '$_recognizedText ${r.recognizedWords}';
            if (_recognizedText.length > 500) _limitReached = true;
          });
        }
      },
      listenFor: const Duration(seconds: 10),
    );
  }

  void _runCountdown() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted || !_listening) return false;
      setState(() {
        _countdown--;
        if (_countdown <= 0) {
          _speech.stop();
          _listening = false;
          if (_recognizedText.trim().isNotEmpty) _parseAndShow();
        }
      });
      return _countdown > 0;
    });
  }

  Future<void> _parseAndShow() async {
    if (_recognizedText.trim().isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() => _parsing = true);
    try {
      final gemini = GeminiService();
      final jsonStr = await gemini.parseVocalQuantities(_recognizedText);
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>?;
      final items = decoded?['items'] as Map<String, dynamic>? ?? {};
      final Map<String, String> result = {};
      for (final e in items.entries) {
        final v = e.value;
        result[e.key] = v is int ? v.toString() : (v is String ? v : '0');
      }
      if (mounted) setState(() {
        _parsedItems = result;
        _parsing = false;
      });
    } catch (e) {
      DebugLogger().log("VocalQuantities parse error: $e");
      if (mounted) setState(() => _parsing = false);
    }
  }

  Future<void> _saveAndClose() async {
    if (_parsedItems.isEmpty) {
      Navigator.pop(context);
      widget.onDone();
      return;
    }
    final freshTote = widget.state.allTotes.firstWhere(
      (x) => x.id == widget.tote.id,
      orElse: () => widget.tote,
    );
    final newMap = Map<String, String>.from(freshTote.itemQuantities);
    for (final e in _parsedItems.entries) {
      newMap[e.key] = e.value;
    }
    final updated = freshTote.copyWith(itemQuantities: newMap);
    await widget.state.updateTote(updated);
    DebugLogger().log("VOCAL: Saved ${_parsedItems.length} items to ${freshTote.displayAlias}");
    if (mounted) {
      Navigator.pop(context);
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      title: const Text("VOCAL QUANTITIES", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_parsedItems.isEmpty) ...[
              if (_listening)
                Text("Listening... $_countdown s", style: const TextStyle(color: Colors.white70, fontSize: 14))
              else if (_parsing)
                const Text("Parsing...", style: TextStyle(color: Colors.white70, fontSize: 14))
              else
                Text(_recognizedText.isEmpty ? "Speak your inventory" : _recognizedText,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (_limitReached)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text("Keep it brief; limit reached", style: TextStyle(color: Colors.orange, fontSize: 11)),
                ),
            ] else ...[
              const Text("Edit quantities, then tap Done:", style: TextStyle(color: Colors.white38, fontSize: 10)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _parsedItems.entries.toList().asMap().entries.map((entry) {
                  final i = entry.key;
                  final e = entry.value;
                  final color = _bubbleColors[i % _bubbleColors.length];
                  return _BubbleChip(
                    itemName: e.key,
                    quantity: e.value,
                    color: color,
                    onQuantityChanged: (v) {
                      setState(() => _parsedItems[e.key] = v);
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (_parsedItems.isEmpty) ...[
          TextButton(onPressed: () { _speech.stop(); Navigator.pop(context); }, child: const Text("CANCEL")),
          if (!_listening && !_parsing)
            TextButton(
              onPressed: _recognizedText.trim().isEmpty ? null : _parseAndShow,
              child: const Text("PARSE", style: TextStyle(color: Color(0xFF00FF41))),
            )
          else if (_listening)
            const SizedBox.shrink()
          else
            const Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
        ] else ...[
          TextButton(onPressed: () => setState(() => _parsedItems = {}), child: const Text("BACK")),
          TextButton(
            onPressed: _saveAndClose,
            child: const Text("DONE", style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ],
    );
  }
}

class _BubbleChip extends StatefulWidget {
  final String itemName;
  final String quantity;
  final Color color;
  final ValueChanged<String> onQuantityChanged;

  const _BubbleChip({
    required this.itemName,
    required this.quantity,
    required this.color,
    required this.onQuantityChanged,
  });

  @override
  State<_BubbleChip> createState() => _BubbleChipState();
}

class _BubbleChipState extends State<_BubbleChip> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.quantity);
  }

  @override
  void didUpdateWidget(covariant _BubbleChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity) _controller.text = widget.quantity;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: widget.color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.itemName, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          SizedBox(
            width: 50,
            child: TextField(
              controller: _controller,
              onChanged: widget.onQuantityChanged,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
