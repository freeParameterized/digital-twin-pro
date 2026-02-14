import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../services/organization_service.dart';
import '../services/debug_logger.dart';
import '../services/sound_service.dart';
import 'floating_input_widget.dart';
import 'dart:io';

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
  bool _expandAll = false;
  String? _localExpandedId; // EXECUTIVE: Local expansion state (separate from pan trigger)
  
  // DATABASE MENU: Resizable height with grip
  double _sheetHeight = 0.35; // Default to ~2 items visible
  static const double _minSheetHeight = 0.20; // Min-height constraint
  static const double _maxSheetHeight = 0.85; // Max height

  void _runAIOrganizer() async {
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
        const SnackBar(content: Text("No items to organize! Add contents to totes first."), backgroundColor: Colors.orange),
      );
      return;
    }
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
    );

    final plan = await orgService.generateOrganizationPlan(totesWithContents);
    
    if (!mounted) return;
    Navigator.pop(context); // Remove loading
    
    DebugLogger().log("AI_ORG: Received ${plan.length} suggestions");

    _showPlanDialog(plan);
  }

  void _showPlanDialog(List<String> plan) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: Color(0xFF00FF41), width: 1)),
        title: const Text("AI Organization Plan", style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (plan.isEmpty)
                const Text("No organization steps identified.", style: TextStyle(color: Colors.white70))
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
                  Text("Powered by Google Gemini", style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11, fontStyle: FontStyle.italic)),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CLOSE", style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final state = Provider.of<InventoryState>(context);
    
    return Container(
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("WAREHOUSE DATABASE", style: TextStyle(color: Color(0xFF00FF41), fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.center_focus_strong, color: state.lastSelectedToteId != null ? const Color(0xFF00FF41) : Colors.white24),
                          onPressed: state.lastSelectedToteId != null ? () => widget.onToteSelected(state.lastSelectedToteId!) : null,
                          tooltip: "Pan to Last Selected",
                        ),
                        IconButton(
                          icon: Icon(state.isSelectToteMode ? Icons.ads_click : Icons.touch_app, color: const Color(0xFF00FF41)),
                          onPressed: () => state.toggleSelectToteMode(!state.isSelectToteMode),
                          tooltip: "Select Tote Mode",
                        ),
                        IconButton(
                          icon: Icon(_expandAll ? Icons.unfold_less : Icons.unfold_more, color: const Color(0xFF00FF41)),
                          onPressed: () {
                            setState(() => _expandAll = !_expandAll);
                            // Sync X-ray mode with Expand All state
                            for (final t in state.allTotes) {
                              final updated = t.copyWith(isXrayMode: _expandAll);
                              state.updateTote(updated);
                            }
                          },
                          tooltip: _expandAll ? "Collapse All" : "Expand All",
                        ),
                        // FLOOR FILTER: Toggle visibility of parked floor totes
                        IconButton(
                          icon: Icon(
                            state.showFloorTotesInDatabase ? Icons.layers : Icons.layers_clear,
                            color: state.showFloorTotesInDatabase ? const Color(0xFF00FF41) : Colors.white38,
                          ),
                          onPressed: () => state.toggleShowFloorTotes(),
                          tooltip: state.showFloorTotesInDatabase ? "Hide Floor Totes" : "Show Floor Totes",
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_box, color: Color(0xFF00FF41)),
                          onPressed: () async {
                            await state.addNewTote();
                            // The parent (DigitalTwinCanvas) needs to rebuild to see the new tote
                            // Since state.addNewTote() calls notifyListeners(), it should work.
                            // However, DigitalTwinCanvas relies on _buildRackGeometry.
                          },
                          tooltip: "Add New Smart Tote",
                        ),
                        IconButton(
                          icon: const Icon(Icons.auto_awesome, color: Color(0xFF00FF41)),
                          onPressed: _runAIOrganizer,
                          tooltip: "Magic Wand: AI Organizer",
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: "Search items or tote ID...",
                    hintStyle: const TextStyle(color: Colors.white24),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF00FF41)),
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
                  final inAlias = t.displayAlias.toLowerCase().contains(_searchQuery);
                  return inContents || inBullets || inId || inAlias || _searchQuery.isEmpty;
                }).toList();

                return ListView.builder(
                  itemCount: filteredTotes.length,
                  itemBuilder: (context, i) {
                    final t = filteredTotes[i];
                    // EXECUTIVE: Use local expansion OR widget prop OR expand-all
                    bool isExpanded = _expandAll || widget.activeToteId == t.id || _localExpandedId == t.id;
                    
                    // FIX: Use displayAlias if available, fallback to hex ID prefix
                    String displayName = t.displayAlias.isNotEmpty 
                      ? "TOTE ${t.displayAlias}" 
                      : "TOTE ${t.id.length > 10 ? t.id.substring(0, 10) : t.id}";
                    
                    return Column(
                      children: [
                        ListTile(
                          onTap: () {
                            SoundService().playImpact(state);
                            SoundService().triggerVibration(state, type: HapticFeedbackType.selection);
                            widget.onToteSelected(t.id); // Triggers Camera Pan
                          },
                          leading: Container(
                            width: 50, height: 50,
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: isExpanded ? const Color(0xFF00FF41) : Colors.white10),
                            ),
                            child: t.photoPath != null 
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(File(t.photoPath!), fit: BoxFit.cover),
                                )
                              : const Icon(Icons.inventory_2, color: Colors.yellow, size: 20),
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
                            t.contents.isEmpty ? "CONTENTS PENDING" : t.contents,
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
              // Style & Mode
              Row(
                children: [
                  const Text("STYLE: ", style: TextStyle(color: Colors.white38, fontSize: 10)),
                  Text(liveTote.style.toUpperCase(), style: const TextStyle(color: Color(0xFF00FF41), fontSize: 10, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  const Text("X-RAY", style: TextStyle(color: Colors.white38, fontSize: 10)),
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
                  const Expanded(child: Text("DETAILED DESCRIPTION", style: TextStyle(color: Colors.white38, fontSize: 9))),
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
                    liveTote.contents.isEmpty ? "(Tap to add description)" : liveTote.contents,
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
              const Text("INVENTORY QUANTITIES", style: TextStyle(color: Colors.white38, fontSize: 9)),
              const SizedBox(height: 5),
              // CRITICAL FIX: Re-fetch liveTote's itemQuantities each time
              if (liveTote.itemQuantities.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text("No items added yet", style: TextStyle(color: Colors.white24, fontSize: 11, fontStyle: FontStyle.italic)),
                ),
              ...liveTote.itemQuantities.entries.map((entry) {
                final itemKey = entry.key;
                final itemValue = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(child: Text(itemKey, style: const TextStyle(color: Colors.white70, fontSize: 12))),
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
                    ],
                  ),
                );
              }).toList(),
              
              // Add Item Action
              TextButton.icon(
                onPressed: () => _showAddItemDialog(context, liveTote, state),
                icon: const Icon(Icons.add, size: 16, color: Color(0xFF00FF41)),
                label: const Text("ADD NEW ITEM", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11)),
              ),
            ],
          ),
        );
      },
    );
  }
  
  void _showDescriptionEditDialog(BuildContext context, Tote t, InventoryState state) {
    final controller = TextEditingController(text: t.contents);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        scrollable: true,
        title: const Text("EDIT DESCRIPTION", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 8,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            hintText: "Enter detailed description...",
            hintStyle: TextStyle(color: Colors.white24),
            border: OutlineInputBorder(),
            fillColor: Colors.black26,
            filled: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          TextButton(onPressed: () async {
            final freshTote = state.allTotes.firstWhere((x) => x.id == t.id, orElse: () => t);
            final updated = freshTote.copyWith(contents: controller.text.trim());
            await state.updateTote(updated);
            Navigator.pop(ctx);
            DebugLogger().log("DATABASE: Description updated for ${freshTote.displayAlias}");
          }, child: const Text("SAVE", style: TextStyle(color: Color(0xFF00FF41)))),
        ],
      ),
    );
  }

  void _showAddItemDialog(BuildContext context, Tote t, InventoryState state) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        scrollable: true,
        title: const Text("ADD ITEM", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: "Item name (e.g. T-Shirts or ~5 Bolts)", 
            hintStyle: TextStyle(color: Colors.white24),
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) {
            _submitNewItem(ctx, controller, t, state);
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          TextButton(onPressed: () {
            _submitNewItem(ctx, controller, t, state);
          }, child: const Text("ADD", style: TextStyle(color: Color(0xFF00FF41)))),
        ],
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
      hintText: "Enter quantity for $itemName",
      initialValue: currentQty,
      accentColor: const Color(0xFF00FF41),
      onSubmit: (val) {
        _saveQuantity(context, itemName, val, t, state);
      },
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
