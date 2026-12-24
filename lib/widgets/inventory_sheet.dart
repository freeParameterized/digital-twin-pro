import 'package:flutter/material.dart';
import 'package:free_inventory_management_system/compat/local_image.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../config/guest_demo.dart';
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../services/auth_service.dart';
import '../services/organization_service.dart';
import '../services/debug_logger.dart';
import '../services/sound_service.dart';
import '../l10n/l10n.dart';
import 'floating_input_widget.dart';
import 'tote_color_flyout.dart';
import 'vocal_quantities_dialog.dart';
import 'qr_generator_widget.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:free_inventory_management_system/compat/io.dart';

class InventorySheet extends StatefulWidget {
  final String? activeToteId;
  final Function(String) onToteSelected;

  const InventorySheet({
    super.key,
    this.activeToteId,
    required this.onToteSelected,
  });

  @override
  State<InventorySheet> createState() => _InventorySheetState();
}

class _InventorySheetState extends State<InventorySheet> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _expandAll = false;
  bool _isListening = false;
  final stt.SpeechToText _speech = stt.SpeechToText();
  String? _localExpandedId; // EXECUTIVE: Local expansion state (separate from pan trigger)
  Tote? _colorFlyoutTote; // Per-tote color flyout
  
  // DATABASE MENU: Resizable height with grip
  double _sheetHeight = 0.35; // Default to ~2 items visible
  static const double _minSheetHeight = 0.20; // Min-height constraint
  static const double _maxSheetHeight = 0.85; // Max height

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _startVoiceSearch() async {
    if (_isListening) return;
    final available = await _speech.initialize(
      onError: (e) => DebugLogger().log("VOICE: $e"),
      onStatus: (s) {
        DebugLogger().log("VOICE status: $s");
        if (s == 'done' || s == 'notListening') {
          if (mounted) setState(() => _isListening = false);
        }
      },
    );
    if (!available || !mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sheetVoiceUnavailable)),
      );
      return;
    }
    setState(() => _isListening = true);
    await _speech.listen(
      onResult: (result) {
        if (mounted && result.finalResult && result.recognizedWords.isNotEmpty) {
          setState(() {
            _searchQuery = result.recognizedWords.toLowerCase();
            _searchController.text = result.recognizedWords;
          });
          _speech.stop();
        }
      },
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 3),
      localeId: await speechLocaleForApp(_speech),
    );
  }

  void _runAIOrganizer() async {
    if (GuestDemo.aiBlockedFor(Provider.of<AuthService>(context, listen: false))) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF121A24),
          title: Text(context.l10n.sheetWandTitle, style: TextStyle(color: Color(0xFFFFD700))),
          content: Text(GuestDemo.aiBlocked, style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.commonOk)),
          ],
        ),
      );
      return;
    }
    final state = Provider.of<InventoryState>(context, listen: false);
    SoundService().playImpact(state);
    SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
    
    final orgService = OrganizationService();
    
    // FILTER: Only send totes that have actual contents to organize
    final totesWithContents = state.allTotes.where((t) => 
      t.contents.isNotEmpty || t.itemQuantities.isNotEmpty
    ).toList();
    
    DebugLogger().log("AI_ORG: Starting. ${totesWithContents.length} totes have content (out of ${state.allTotes.length} total)");
    
    if (totesWithContents.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sheetNothingToOrganize), backgroundColor: Colors.orange),
      );
      return;
    }
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
    );

    try {
      final plan = await orgService.generateOrganizationPlan(totesWithContents, state: state);
      if (!mounted) return;
      Navigator.pop(context);
      DebugLogger().log("AI_ORG: Received ${plan.length} suggestions");
      _showPlanDialog(plan);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is StateError ? GuestDemo.aiBlocked : context.l10n.sheetAiError(e.toString())),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  void _showPlanDialog(List<String> plan) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: Color(0xFF00FF41), width: 1)),
        title: Text(context.l10n.sheetPlanTitle, style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (plan.isEmpty)
                Text(context.l10n.sheetPlanEmpty, style: TextStyle(color: Colors.white70))
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: plan.length,
                    itemBuilder: (c, i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("• ", style: TextStyle(color: Color(0xFF00FF41), fontSize: 16)),
                          Expanded(child: Text(plan[i], style: const TextStyle(color: Colors.white, fontSize: 13))),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              const Divider(color: Colors.white10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.star, color: Color(0xFF00FF41), size: 14),
                  const SizedBox(width: 8),
                  Text(context.l10n.sheetPoweredByGemini, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11, fontStyle: FontStyle.italic)),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.sheetClose, style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  static const List<Color> _batchColorPalette = [
    Color(0xFF212121),
    Color(0xFF5D4037),
    Colors.blueGrey,
    Colors.yellow,
    Colors.orange,
    Colors.redAccent,
    Color(0xFF00FF41),
    Colors.cyan,
  ];

  void _showBatchColorSheet(InventoryState state) {
    Color bodyColor = state.defaultBodyColor;
    Color lidColor = state.defaultLidColor;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.sheetBatchColorTitle,
                    style: TextStyle(color: state.textColor, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Text(context.l10n.sheetBody, style: TextStyle(color: state.textColor.withOpacity(0.7), fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _batchColorPalette.map((c) {
                      return GestureDetector(
                        onTap: () => setModalState(() => bodyColor = c),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (bodyColor.red == c.red && bodyColor.green == c.green && bodyColor.blue == c.blue)
                                  ? state.accentColor
                                  : Colors.white24,
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(context.l10n.sheetLid, style: TextStyle(color: state.textColor.withOpacity(0.7), fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _batchColorPalette.map((c) {
                      return GestureDetector(
                        onTap: () => setModalState(() => lidColor = c),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (lidColor.red == c.red && lidColor.green == c.green && lidColor.blue == c.blue)
                                  ? state.accentColor
                                  : Colors.white24,
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      for (final t in state.allTotes) {
                        await state.updateTote(t.copyWith(bodyColor: bodyColor, lidColor: lidColor));
                      }
                      if (mounted) {
                        Navigator.pop(ctx);
                        setState(() {});
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: state.accentColor,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(context.l10n.sheetApplyAll(state.allTotes.length)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final state = Provider.of<InventoryState>(context);
    
    return Stack(
      children: [
        Container(
      height: screenHeight * _sheetHeight,
      constraints: BoxConstraints(
        minHeight: screenHeight * _minSheetHeight,
        maxHeight: screenHeight * _maxSheetHeight,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // GRIP RESIZER: Draggable handle for incremental resize
          GestureDetector(
            onVerticalDragUpdate: (details) {
              setState(() {
                // Calculate new height based on drag
                double delta = -details.delta.dy / screenHeight;
                _sheetHeight = (_sheetHeight + delta).clamp(_minSheetHeight, _maxSheetHeight);
              });
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: Colors.transparent,
              child: Center(
                child: Container(
                  width: 50, height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF00FF41).withOpacity(0.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          
          // Header & Search
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.hardEdge,
                  child: Builder(
                    builder: (context) {
                      final iconStyle = IconButton.styleFrom(
                        padding: const EdgeInsets.all(8),
                        minimumSize: const Size(36, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      );
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                              Text(context.l10n.sheetDatabaseTitle, style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                              const SizedBox(width: 4),
                              IconButton(
                                style: iconStyle,
                                icon: Icon(Icons.center_focus_strong, size: 20, color: state.lastSelectedToteId != null ? const Color(0xFF00FF41) : Colors.white24),
                                onPressed: state.lastSelectedToteId != null ? () => widget.onToteSelected(state.lastSelectedToteId!) : null,
                                tooltip: context.l10n.sheetPanLast,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: Icon(state.isSelectToteMode ? Icons.ads_click : Icons.touch_app, size: 20, color: const Color(0xFF00FF41)),
                                onPressed: () => state.toggleSelectToteMode(!state.isSelectToteMode),
                                tooltip: context.l10n.sheetSelectMode,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: Icon(_expandAll ? Icons.unfold_less : Icons.unfold_more, size: 20, color: const Color(0xFF00FF41)),
                                onPressed: () {
                                  setState(() => _expandAll = !_expandAll);
                                  for (final t in state.allTotes) {
                                    final updated = t.copyWith(isXrayMode: _expandAll);
                                    state.updateTote(updated);
                                  }
                                },
                                tooltip: _expandAll ? context.l10n.sheetCollapseAll : context.l10n.sheetExpandAll,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: Icon(
                                  state.showFloorTotesInDatabase ? Icons.layers : Icons.layers_clear,
                                  size: 20,
                                  color: state.showFloorTotesInDatabase ? const Color(0xFF00FF41) : Colors.white38,
                                ),
                                onPressed: () => state.toggleShowFloorTotes(),
                                tooltip: state.showFloorTotesInDatabase ? context.l10n.sheetHideFloor : context.l10n.sheetShowFloor,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: const Icon(Icons.add_box, size: 20, color: Color(0xFF00FF41)),
                                onPressed: () async => await state.addNewTote(),
                                tooltip: context.l10n.sheetAddSmart,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: const Icon(Icons.auto_awesome, size: 20, color: Color(0xFF00FF41)),
                                onPressed: _runAIOrganizer,
                                tooltip: context.l10n.sheetMagicWand,
                              ),
                              IconButton(
                                style: iconStyle,
                                icon: const Icon(Icons.palette, size: 20, color: Color(0xFF00FF41)),
                                onPressed: () => _showBatchColorSheet(state),
                                tooltip: context.l10n.sheetBatchColorTip,
                              ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: context.l10n.sheetSearchHint,
                    hintStyle: const TextStyle(color: Colors.white24),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF00FF41)),
                    suffixIcon: IconButton(
                      icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? state.accentColor : Colors.white38),
                      onPressed: _isListening ? null : _startVoiceSearch,
                      tooltip: context.l10n.sheetVoiceSearch,
                    ),
                    filled: true,
                    fillColor: Colors.black26,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Consumer<InventoryState>(
              builder: (context, state, _) {
                final filteredTotes = state.allTotes.where((t) {
                  // FLOOR FILTER: Hide floor totes if toggle is off
                  if (!state.showFloorTotesInDatabase && t.row < 0) {
                    return false;
                  }
                  
                  // Search filter
                  final inContents = t.contents.toLowerCase().contains(_searchQuery);
                  final inBullets = t.bullets.any((b) => b.toLowerCase().contains(_searchQuery));
                  final inId = t.id.toLowerCase().contains(_searchQuery);
                  final inLabel = state.getDisplayName(t).toLowerCase().contains(_searchQuery);
                  return inContents || inBullets || inId || inLabel || _searchQuery.isEmpty;
                }).toList();

                return ListView.builder(
                  itemCount: filteredTotes.length,
                  itemBuilder: (context, i) {
                    final t = filteredTotes[i];
                    // EXECUTIVE: Use local expansion OR widget prop OR expand-all
                    bool isExpanded = _expandAll || widget.activeToteId == t.id || _localExpandedId == t.id;
                    
                    // Ground truth: use getDisplayName for convention-based slot labels
                    String displayName = context.l10n.sheetToteName(state.getDisplayName(t));
                    
                    return Column(
                      children: [
                        ListTile(
                          onTap: () {
                            SoundService().playImpact(state);
                            SoundService().triggerVibration(state, type: HapticFeedbackType.selection);
                            widget.onToteSelected(t.id); // Triggers Camera Pan
                          },
                          leading: GestureDetector(
                            onTap: () {
                              if (t.dbIconDisplayMode == 'qr') {
                                showDialog(context: context, builder: (ctx) => QRGeneratorWidget(tote: t, state: state));
                              } else {
                                widget.onToteSelected(t.id);
                                setState(() { _localExpandedId = t.id; _expandAll = false; });
                              }
                            },
                            child: Container(
                              width: 50, height: 50,
                              decoration: BoxDecoration(
                                color: (t.dbIconDisplayMode == 'qr' || t.photoPath != null) ? Colors.black : t.bodyColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: isExpanded ? state.accentColor : t.bodyColor, width: 2),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: t.dbIconDisplayMode == 'qr'
                                  ? Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: QrImageView(
                                        data: QRGeneratorWidget.buildQrDataForTote(t, state),
                                        version: QrVersions.auto,
                                        backgroundColor: Colors.white,
                                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                                        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                                      ),
                                    )
                                  : t.photoPath != null
                                    ? localFileImage(t.photoPath!, fit: BoxFit.cover)
                                    : null,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Text(displayName, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                              // LIVING INVENTORY: Show emojis in DB view
                              if (state.showInteractiveEmojis && t.emojis.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(t.emojis, style: const TextStyle(fontSize: 14)),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            t.contents.isEmpty ? context.l10n.sheetContentsPending : t.contents,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          // EXECUTIVE FIX: Expand Arrow (Data Entry Only) - doesn't trigger pan
                          trailing: IconButton(
                            icon: isExpanded 
                              ? const Icon(Icons.expand_less, color: Color(0xFF00FF41)) 
                              : const Icon(Icons.expand_more, color: Colors.white24),
                            onPressed: () {
                              // Toggle expansion LOCALLY without triggering camera pan
                              setState(() {
                                _expandAll = false; // Reset expand all when manually toggling
                                if (_localExpandedId == t.id) {
                                  _localExpandedId = null; // Collapse
                                } else {
                                  _localExpandedId = t.id; // Expand this one
                                }
                              });
                            },
                          ),
                        ),
                        if (isExpanded)
                          _buildExpandedPanel(context, t, state),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    if (_colorFlyoutTote != null)
      ToteColorFlyout(
        tote: state.allTotes.firstWhere((x) => x.id == _colorFlyoutTote!.id, orElse: () => _colorFlyoutTote!),
        state: state,
        onColorsChanged: (body, lid) async {
          final fresh = state.allTotes.firstWhere(
            (x) => x.id == _colorFlyoutTote!.id,
            orElse: () => _colorFlyoutTote!,
          );
          await state.updateTote(fresh.copyWith(bodyColor: body, lidColor: lid));
          setState(() => _colorFlyoutTote = fresh.copyWith(bodyColor: body, lidColor: lid));
        },
        onDismiss: () => setState(() => _colorFlyoutTote = null),
      ),
    ],
    );
  }

  Widget _buildExpandedPanel(BuildContext context, Tote t, InventoryState state) {
    // CRITICAL FIX: Get the LIVE tote reference from state, not the stale `t`
    
    return StatefulBuilder(
      builder: (context, setLocalState) {
        // Re-fetch live tote on EVERY rebuild to ensure fresh data
        final liveTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
        final descController = TextEditingController(text: liveTote.contents);
        
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          color: Colors.black26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Label & Move history
              Row(
                children: [
                  Text(context.l10n.sheetLabel, style: TextStyle(color: Colors.white38, fontSize: 10)),
                  Text(state.getDisplayName(liveTote), style: const TextStyle(color: Color(0xFF00FF41), fontSize: 10, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  // Photo / QR toggle (gray = inactive, accent = active)
                  GestureDetector(
                    onTap: () async {
                      await state.updateTote(liveTote.copyWith(dbIconDisplayMode: 'photo'));
                      setLocalState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: (liveTote.dbIconDisplayMode != 'qr') ? state.accentColor.withOpacity(0.2) : Colors.white12,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: (liveTote.dbIconDisplayMode != 'qr') ? state.accentColor : Colors.white24, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.photo, size: 12, color: (liveTote.dbIconDisplayMode != 'qr') ? state.accentColor : Colors.white38),
                          const SizedBox(width: 2),
                          Text(context.l10n.sheetPhoto, style: TextStyle(color: (liveTote.dbIconDisplayMode != 'qr') ? state.accentColor : Colors.white38, fontSize: 9)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () async {
                      await state.updateTote(liveTote.copyWith(dbIconDisplayMode: 'qr'));
                      setLocalState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: (liveTote.dbIconDisplayMode == 'qr') ? state.accentColor.withOpacity(0.2) : Colors.white12,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: (liveTote.dbIconDisplayMode == 'qr') ? state.accentColor : Colors.white24, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_2, size: 12, color: (liveTote.dbIconDisplayMode == 'qr') ? state.accentColor : Colors.white38),
                          const SizedBox(width: 2),
                          Text(context.l10n.sheetQr, style: TextStyle(color: (liveTote.dbIconDisplayMode == 'qr') ? state.accentColor : Colors.white38, fontSize: 9)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _colorFlyoutTote = liveTote),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: liveTote.bodyColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: liveTote.lidColor, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.palette, size: 14, color: liveTote.lidColor),
                          const SizedBox(width: 4),
                          Text(context.l10n.sheetColor, style: TextStyle(color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Style & Mode
              Row(
                children: [
                  Text(context.l10n.sheetStyle, style: TextStyle(color: Colors.white38, fontSize: 10)),
                  Text(liveTote.style.toUpperCase(), style: const TextStyle(color: Color(0xFF00FF41), fontSize: 10, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text(context.l10n.sheetXray, style: TextStyle(color: Colors.white38, fontSize: 10)),
                  Transform.scale(
                    scale: 0.7,
                    child: Switch(
                      value: liveTote.isXrayMode,
                      onChanged: (v) async { 
                        // Re-fetch before updating to avoid stale reference
                        final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
                        final updated = freshTote.copyWith(isXrayMode: v);
                        await state.updateTote(updated);
                        setLocalState(() {}); // Force local rebuild
                        DebugLogger().log("DATABASE: X-Ray ${v ? 'ON' : 'OFF'} for ${freshTote.displayAlias}");
                      },
                      activeColor: const Color(0xFF00FF41),
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white10),
              
              // Description with EDIT button (avoids keyboard covering issue)
              Row(
                children: [
                  Expanded(child: Text(context.l10n.sheetDetailedDesc, style: TextStyle(color: Colors.white38, fontSize: 9))),
                  IconButton(
                    icon: const Icon(Icons.edit, size: 16, color: Color(0xFF00FF41)),
                    onPressed: () => _showDescriptionEditDialog(context, liveTote, state),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              GestureDetector(
                onTap: () => _showDescriptionEditDialog(context, liveTote, state),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Text(
                    liveTote.contents.isEmpty ? context.l10n.sheetTapAddDesc : liveTote.contents,
                    style: TextStyle(
                      color: liveTote.contents.isEmpty ? Colors.white24 : Colors.white70, 
                      fontSize: 12,
                    ),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: 15),

              // Quantities Editor
              Text(context.l10n.sheetQuantities, style: TextStyle(color: Colors.white38, fontSize: 9)),
              const SizedBox(height: 5),
              // CRITICAL FIX: Re-fetch liveTote's itemQuantities each time
              if (liveTote.itemQuantities.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(context.l10n.sheetNoItems, style: TextStyle(color: Colors.white24, fontSize: 11, fontStyle: FontStyle.italic)),
                ),
              ...liveTote.itemQuantities.entries.map((entry) {
                final itemKey = entry.key;
                final itemValue = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(child: Text(itemKey, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                      // Yellow tilde (~) toggle: exact <-> approximate
                      GestureDetector(
                        onTap: () async {
                          final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
                          String current = freshTote.itemQuantities[itemKey] ?? itemValue;
                          String newValue = current.startsWith('~') ? current.substring(1) : '~$current';
                          Map<String, String> newMap = Map.from(freshTote.itemQuantities);
                          newMap[itemKey] = newValue;
                          final updated = freshTote.copyWith(itemQuantities: newMap);
                          await state.updateTote(updated);
                          setLocalState(() {});
                        },
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(color: Colors.amber, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: const Text('~', style: TextStyle(color: Colors.black87, fontSize: 14, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 18, color: Colors.redAccent),
                        onPressed: () async {
                          // DECREMENT - Re-fetch fresh tote
                          final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
                          String current = freshTote.itemQuantities[itemKey] ?? itemValue;
                          String newValue = "0";
                          if (current.startsWith('~')) {
                            int val = int.tryParse(current.substring(1)) ?? 0;
                            newValue = val > 0 ? "~${val - 1}" : "~0";
                          } else {
                            int val = int.tryParse(current) ?? 0;
                            newValue = val > 0 ? "${val - 1}" : "0";
                          }
                          
                          Map<String, String> newMap = Map.from(freshTote.itemQuantities);
                          newMap[itemKey] = newValue;
                          final updated = freshTote.copyWith(itemQuantities: newMap);
                          await state.updateTote(updated);
                          setLocalState(() {}); // Force local rebuild
                          DebugLogger().log("DATABASE: Dec $itemKey to $newValue in ${freshTote.displayAlias}");
                        },
                      ),
                      GestureDetector(
                        onTap: () => _showQuantityEditDialog(context, liveTote, itemKey, itemValue, state),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(itemValue, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, size: 18, color: Color(0xFF00FF41)),
                        onPressed: () async {
                          // INCREMENT - Re-fetch fresh tote
                          final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
                          String current = freshTote.itemQuantities[itemKey] ?? itemValue;
                          String newValue = "1";
                          if (current.startsWith('~')) {
                            int val = int.tryParse(current.substring(1)) ?? 0;
                            newValue = "~${val + 1}";
                          } else {
                            int val = int.tryParse(current) ?? 0;
                            newValue = "${val + 1}";
                          }
                          
                          Map<String, String> newMap = Map.from(freshTote.itemQuantities);
                          newMap[itemKey] = newValue;
                          final updated = freshTote.copyWith(itemQuantities: newMap);
                          await state.updateTote(updated);
                          setLocalState(() {}); // Force local rebuild
                          DebugLogger().log("DATABASE: Inc $itemKey to $newValue in ${freshTote.displayAlias}");
                        },
                      ),
                      // Small mic for voice quantity input
                      IconButton(
                        icon: const Icon(Icons.mic, size: 14, color: Colors.white54),
                        onPressed: () => _showQuantityVoiceDialog(context, liveTote, itemKey, itemValue, state, () => setLocalState(() {})),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        tooltip: context.l10n.sheetVoiceQuantityTip,
                      ),
                    ],
                  ),
                );
              }).toList(),
              
              // Add Item Action with mic (like Edit Tote)
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () => _showAddItemDialog(context, liveTote, state),
                    icon: const Icon(Icons.add, size: 16, color: Color(0xFF00FF41)),
                    label: Text(context.l10n.sheetAddNewItem, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11)),
                  ),
                  IconButton(
                    icon: Icon(Icons.mic, size: 18, color: state.accentColor),
                    onPressed: () => _showAddItemDialog(context, liveTote, state),
                    tooltip: context.l10n.sheetVoiceAddItem,
                  ),
                ],
              ),
              // Vocal Quantities (Experimental) - Pro only
              _VocalQuantitiesButton(tote: liveTote, state: state, setLocalState: () => setLocalState(() {})),
              const SizedBox(height: 8),
              // Generate QR code per tote
              TextButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => QRGeneratorWidget(tote: liveTote, state: state),
                ),
                icon: const Icon(Icons.qr_code_2, size: 16, color: Color(0xFF00FF41)),
                label: Text(context.l10n.sheetGenerateQr, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11)),
              ),
            ],
          ),
        );
      },
    );
  }
  
  void _showDescriptionEditDialog(BuildContext context, Tote t, InventoryState state) {
    final controller = TextEditingController(text: t.contents);
    bool descMicListening = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          scrollable: true,
          title: Text(context.l10n.sheetEditDescTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 8,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: context.l10n.sheetDescHint,
              hintStyle: const TextStyle(color: Colors.white24),
              border: const OutlineInputBorder(),
              fillColor: Colors.black26,
              filled: true,
              suffixIcon: IconButton(
                icon: Icon(descMicListening ? Icons.mic : Icons.mic_none, color: descMicListening ? state.accentColor : Colors.white54),
                onPressed: descMicListening ? null : () async {
                  final available = await _speech.initialize(onError: (e) => DebugLogger().log("VOICE: $e"), onStatus: (s) { if (s == 'done' || s == 'notListening') setDialogState(() => descMicListening = false); });
                  if (!available) return;
                  setDialogState(() => descMicListening = true);
                  await _speech.listen(
                    onResult: (r) {
                      if (r.finalResult && r.recognizedWords.isNotEmpty) {
                        controller.text = controller.text.isEmpty ? r.recognizedWords : '${controller.text} ${r.recognizedWords}';
                        setDialogState(() {});
                      }
                    },
                    listenFor: const Duration(seconds: 10),
                    localeId: await speechLocaleForApp(_speech),
                  );
                },
                tooltip: context.l10n.sheetVoiceInput,
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () { _speech.stop(); Navigator.pop(ctx); }, child: Text(context.l10n.sheetCancel)),
            TextButton(onPressed: () async {
              _speech.stop();
              final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
              final updated = freshTote.copyWith(contents: controller.text.trim());
              await state.updateTote(updated);
              Navigator.pop(ctx);
              DebugLogger().log("DATABASE: Description updated for ${freshTote.displayAlias}");
            }, child: Text(context.l10n.sheetSave, style: TextStyle(color: Color(0xFF00FF41)))),
          ],
        ),
      ),
    );
  }

  void _showAddItemDialog(BuildContext context, Tote t, InventoryState state) {
    final controller = TextEditingController();
    bool addItemMicListening = false;
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setAddState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          scrollable: true,
          title: Text(context.l10n.sheetAddItemTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: context.l10n.sheetItemHint, 
              hintStyle: const TextStyle(color: Colors.white24),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(addItemMicListening ? Icons.mic : Icons.mic_none, color: addItemMicListening ? state.accentColor : Colors.white54),
                onPressed: addItemMicListening ? null : () async {
                  final available = await _speech.initialize(onError: (e) => DebugLogger().log("VOICE: $e"), onStatus: (s) { if (s == 'done' || s == 'notListening') setAddState(() => addItemMicListening = false); });
                  if (!available) return;
                  setAddState(() => addItemMicListening = true);
                  await _speech.listen(
                    onResult: (r) {
                      if (r.finalResult && r.recognizedWords.isNotEmpty) {
                        controller.text = controller.text.isEmpty ? r.recognizedWords : '${controller.text} ${r.recognizedWords}';
                        setAddState(() {});
                      }
                    },
                    listenFor: const Duration(seconds: 10),
                    localeId: await speechLocaleForApp(_speech),
                  );
                },
                tooltip: context.l10n.sheetVoiceInput,
              ),
            ),
            onSubmitted: (_) {
              _submitNewItem(ctx, controller, t, state);
            },
          ),
          actions: [
            TextButton(onPressed: () { _speech.stop(); Navigator.pop(ctx); }, child: Text(context.l10n.sheetCancel)),
            TextButton(onPressed: () {
              _speech.stop();
              _submitNewItem(ctx, controller, t, state);
            }, child: Text(context.l10n.sheetAdd, style: TextStyle(color: Color(0xFF00FF41)))),
          ],
        ),
      ),
    );
  }
  
  void _submitNewItem(BuildContext ctx, TextEditingController controller, Tote liveT, InventoryState state) async {
    if (controller.text.isNotEmpty) {
      String input = controller.text.trim();
      String itemName = input;
      String qty = "1";
      
      final qtyMatch = RegExp(r'^([~]?\d+)\s+(.+)$').firstMatch(input);
      if (qtyMatch != null) {
        qty = qtyMatch.group(1)!;
        itemName = qtyMatch.group(2)!;
      }
      
      final freshTote = state.allTotes.firstWhere((x) => x.id == liveT.id, orElse: () => liveT);
      Map<String, String> newMap = Map.from(freshTote.itemQuantities);
      newMap[itemName] = qty;
      final updated = freshTote.copyWith(itemQuantities: newMap);
      
      await state.updateTote(updated);
      DebugLogger().log("DATABASE: Added $itemName (Qty $qty) to ${freshTote.displayAlias}");
    }
    if (ctx.mounted) Navigator.pop(ctx);
  }

  void _showQuantityEditDialog(BuildContext context, Tote t, String itemName, String currentQty, InventoryState state) {
    FloatingInputOverlay.show(
      context: context,
      hintText: context.l10n.sheetQtyHint(itemName),
      initialValue: currentQty,
      accentColor: const Color(0xFF00FF41),
      onSubmit: (val) {
        _saveQuantity(context, itemName, val, t, state);
      },
    );
  }

  void _showQuantityVoiceDialog(BuildContext context, Tote t, String itemKey, String currentQty, InventoryState state, VoidCallback setLocalState) {
    String? resultText;
    bool listening = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: Text(context.l10n.sheetVoiceQtyTitle(itemKey), style: const TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(listening ? context.l10n.sheetListening : (resultText ?? context.l10n.sheetTapMic), style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(onPressed: () { _speech.stop(); Navigator.pop(ctx); }, child: Text(context.l10n.sheetCancel)),
            TextButton(
              onPressed: listening ? null : () async {
                final available = await _speech.initialize(onError: (e) => DebugLogger().log("VOICE: $e"), onStatus: (s) { if (s == 'done' || s == 'notListening') setDialogState(() => listening = false); });
                if (!available) return;
                setDialogState(() => listening = true);
                await _speech.listen(
                  onResult: (r) {
                    if (r.finalResult && r.recognizedWords.isNotEmpty) {
                      resultText = r.recognizedWords;
                      final newVal = spokenQuantity(resultText!, spanish: AppLanguage.instance.isSpanish);
                      if (newVal != null) {
                        _speech.stop();
                        if (ctx.mounted) Navigator.pop(ctx);
                        _saveQuantity(context, itemKey, newVal, t, state);
                        setLocalState();
                      }
                      setDialogState(() {});
                    }
                  },
                  listenFor: const Duration(seconds: 5),
                  localeId: await speechLocaleForApp(_speech),
                );
              },
              child: Text(context.l10n.sheetListen, style: TextStyle(color: Color(0xFF00FF41))),
            ),
          ],
        ),
      ),
    );
  }

  void _saveQuantity(BuildContext ctx, String itemName, String val, Tote t, InventoryState state) async {
    SoundService().playImpact(state);
    SoundService().triggerVibration(state, type: HapticFeedbackType.medium);
    
    final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
    Map<String, String> newMap = Map.from(freshTote.itemQuantities);
    String newVal = val.trim();
    newMap[itemName] = newVal;
    final updated = freshTote.copyWith(itemQuantities: newMap);
    await state.updateTote(updated);
    if (ctx.mounted) Navigator.pop(ctx);
    DebugLogger().log("DATABASE: Updated $itemName to $newVal in ${freshTote.displayAlias}");
  }
}

class _VocalQuantitiesButton extends StatefulWidget {
  final Tote tote;
  final InventoryState state;
  final VoidCallback setLocalState;

  const _VocalQuantitiesButton({required this.tote, required this.state, required this.setLocalState});

  @override
  State<_VocalQuantitiesButton> createState() => _VocalQuantitiesButtonState();
}

class _VocalQuantitiesButtonState extends State<_VocalQuantitiesButton> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.state.isProMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: enabled
              ? () async {
                  await VocalQuantitiesDialog.show(context, widget.tote, widget.state, widget.setLocalState);
                }
              : null,
          icon: Icon(Icons.mic, size: 16, color: enabled ? const Color(0xFF00FF41) : Colors.white24),
          label: Text(
            context.l10n.sheetVocalButton,
            style: TextStyle(color: enabled ? const Color(0xFF00FF41) : Colors.white24, fontSize: 11),
          ),
        ),
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Text(_expanded ? context.l10n.sheetLess : context.l10n.sheetMore, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 14, color: Colors.white38),
            ],
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              context.l10n.sheetVocalHelp,
              style: const TextStyle(color: Colors.white38, fontSize: 10),
            ),
          ),
      ],
    );
  }
}
