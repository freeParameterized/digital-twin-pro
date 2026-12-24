import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../config/guest_demo.dart';
import '../services/ai/ai_service.dart';
import '../services/ai/claude_client.dart';
import '../services/debug_logger.dart';
import '../l10n/l10n.dart';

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
    final localeId = await _pickLocale();
    if (!mounted) return;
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
      localeId: localeId,
    );
  }

  Future<String?> _pickLocale() => speechLocaleForApp(_speech);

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
      final result = await AiService.instance.parseSpoken(_recognizedText);
      if (mounted) setState(() {
        _parsedItems = result;
        _parsing = false;
      });
    } on AiUnavailable catch (e) {
      DebugLogger().log("VocalQuantities: no AI ($e)");
      if (mounted) {
        setState(() => _parsing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // The exception says what is missing (AI off, or no key), in the
            // app's language.
            content: Text(e.message),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } on ClaudeException catch (e) {
      DebugLogger().log("VocalQuantities Claude error: $e");
      if (mounted) {
        setState(() => _parsing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage), backgroundColor: Colors.orange, duration: const Duration(seconds: 6)),
        );
      }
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
      title: Text(context.l10n.voiceTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_parsedItems.isEmpty) ...[
              if (_listening)
                Text(context.l10n.voiceListening(_countdown), style: const TextStyle(color: Colors.white70, fontSize: 14))
              else if (_parsing)
                Text(context.l10n.voiceParsing, style: TextStyle(color: Colors.white70, fontSize: 14))
              else
                Text(_recognizedText.isEmpty ? context.l10n.voiceSpeakPrompt : _recognizedText,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (_limitReached)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(context.l10n.voiceLimit, style: TextStyle(color: Colors.orange, fontSize: 11)),
                ),
            ] else ...[
              Text(context.l10n.voiceEditHint, style: TextStyle(color: Colors.white38, fontSize: 10)),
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
          TextButton(onPressed: () { _speech.stop(); Navigator.pop(context); }, child: Text(context.l10n.voiceCancel)),
          if (!_listening && !_parsing)
            TextButton(
              onPressed: _recognizedText.trim().isEmpty ? null : _parseAndShow,
              child: Text(context.l10n.voiceParse, style: TextStyle(color: Color(0xFF00FF41))),
            )
          else if (_listening)
            const SizedBox.shrink()
          else
            const Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
        ] else ...[
          TextButton(onPressed: () => setState(() => _parsedItems = {}), child: Text(context.l10n.voiceBack)),
          TextButton(
            onPressed: _saveAndClose,
            child: Text(context.l10n.voiceDone, style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ],
    );
  }
}

/// Speech recognition follows the app language: Spanish when the app is in
/// Spanish (es_US, or the first Spanish locale the device offers), English
/// otherwise (en_US when available, else the device default).
Future<String?> speechLocaleForApp(stt.SpeechToText speech) async {
  final spanish = AppLanguage.instance.isSpanish;
  try {
    final locales = await speech.locales();
    String norm(String id) => id.replaceAll('-', '_');
    final ids = locales.map((l) => l.localeId).toList();
    if (spanish) {
      for (final id in ids) {
        if (norm(id) == 'es_US') return id;
      }
      for (final id in ids) {
        if (norm(id).toLowerCase().startsWith('es')) return id;
      }
      return 'es_US';
    }
    for (final id in ids) {
      if (norm(id) == 'en_US') return id;
    }
  } catch (e) {
    DebugLogger().log("VOICE: locales failed ($e)");
    if (spanish) return 'es_US';
  }
  return null;
}

const Map<String, int> _esUnits = {
  'cero': 0, 'un': 1, 'uno': 1, 'una': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5,
  'seis': 6, 'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10, 'once': 11, 'doce': 12,
  'trece': 13, 'catorce': 14, 'quince': 15, 'dieciseis': 16, 'diecisiete': 17,
  'dieciocho': 18, 'diecinueve': 19, 'veinte': 20, 'veintiun': 21, 'veintiuno': 21,
  'veintiuna': 21, 'veintidos': 22, 'veintitres': 23, 'veinticuatro': 24,
  'veinticinco': 25, 'veintiseis': 26, 'veintisiete': 27, 'veintiocho': 28,
  'veintinueve': 29,
};
const Map<String, int> _esTens = {
  'treinta': 30, 'cuarenta': 40, 'cincuenta': 50, 'sesenta': 60, 'setenta': 70,
  'ochenta': 80, 'noventa': 90,
};
const Map<String, int> _esHundreds = {
  'cien': 100, 'ciento': 100, 'doscientos': 200, 'trescientos': 300,
  'cuatrocientos': 400, 'quinientos': 500, 'seiscientos': 600,
  'setecientos': 700, 'ochocientos': 800, 'novecientos': 900,
};

String _stripAccents(String s) => s
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

/// First Spanish number words in [text] ("treinta y cinco" -> 35), 0 to 999.
/// Returns null when the text has none.
int? parseSpanishNumberWords(String text) {
  final tokens = _stripAccents(text.toLowerCase()).split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toList();
  var total = 0;
  var found = false;
  for (var i = 0; i < tokens.length; i++) {
    final w = tokens[i];
    if (_esHundreds.containsKey(w)) {
      total += _esHundreds[w]!;
      found = true;
    } else if (_esTens.containsKey(w)) {
      total += _esTens[w]!;
      found = true;
    } else if (_esUnits.containsKey(w)) {
      // "un martillo" is an article only when nothing numeric came before
      // and it is not the whole phrase; still treated as 1, which is the count.
      total += _esUnits[w]!;
      found = true;
    } else if (w == 'y' && found && i + 1 < tokens.length && _esUnits.containsKey(tokens[i + 1])) {
      continue;
    } else if (found) {
      break;
    }
  }
  return found ? total : null;
}

/// Turns a spoken phrase into a stored quantity ("about 5" -> "~5").
/// English keeps its original rule (digits plus about/approximately/roughly);
/// Spanish adds unos/unas/como/aproximadamente/más o menos/alrededor and
/// Spanish number words as a fallback when the recognizer gives no digits.
String? spokenQuantity(String spoken, {required bool spanish}) {
  final lower = spoken.toLowerCase();
  final isApprox = lower.contains('about') ||
      lower.contains('approximately') ||
      lower.contains('roughly') ||
      (spanish && RegExp(r'\b(unos|unas|como|aproximadamente|alrededor|casi|mas o menos)\b').hasMatch(_stripAccents(lower)));
  final numMatch = RegExp(r'\d+').firstMatch(spoken);
  String? number = numMatch?.group(0);
  if (number == null && spanish) {
    final n = parseSpanishNumberWords(spoken);
    if (n != null) number = '$n';
  }
  if (number == null) return null;
  return isApprox ? '~$number' : number;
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
