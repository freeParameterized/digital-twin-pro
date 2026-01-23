import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../services/organization_service.dart';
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
    final orgService = OrganizationService();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
    );

    final plan = await orgService.generateOrganizationPlan(state.allTotes);
    
    if (!mounted) return;
    Navigator.pop(context); // Remove loading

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
                          icon: Icon(_expandAll ? Icons.unfold_less : Icons.unfold_more, color: const Color(0xFF00FF41)),
                          onPressed: () => setState(() => _expandAll = !_expandAll),
                          tooltip: _expandAll ? "Collapse All" : "Expand All",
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
                          onTap: () => widget.onToteSelected(t.id), // Triggers Camera Pan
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
              Text(t.style.toUpperCase(), style: const TextStyle(color: Color(0xFF00FF41), fontSize: 10, fontWeight: FontWeight.bold)),
              const Spacer(),
              const Text("X-RAY", style: TextStyle(color: Colors.white38, fontSize: 10)),
              Transform.scale(
                scale: 0.7,
                child: Switch(
                  value: t.isXrayMode,
                  onChanged: (v) { t.isXrayMode = v; state.updateTote(t); },
                  activeColor: const Color(0xFF00FF41),
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white10),
          
          // Description
          const Text("DETAILED DESCRIPTION", style: TextStyle(color: Colors.white38, fontSize: 9)),
          const SizedBox(height: 5),
          TextField(
            controller: TextEditingController(text: t.contents),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            maxLines: 3,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black38,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white10)),
            ),
            onChanged: (val) { t.contents = val; state.updateTote(t); },
          ),
          const SizedBox(height: 15),

          // Quantities Editor
          const Text("INVENTORY QUANTITIES", style: TextStyle(color: Colors.white38, fontSize: 9)),
          const SizedBox(height: 5),
          ...t.itemQuantities.entries.map((entry) => Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              children: [
                Expanded(child: Text(entry.key, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline, size: 18, color: Colors.redAccent),
                  onPressed: () {
                    if (t.itemQuantities[entry.key]! > 0) {
                      t.itemQuantities[entry.key] = t.itemQuantities[entry.key]! - 1;
                      state.updateTote(t);
                    }
                  },
                ),
                Text("${entry.value}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 18, color: Color(0xFF00FF41)),
                  onPressed: () {
                    t.itemQuantities[entry.key] = (t.itemQuantities[entry.key] ?? 0) + 1;
                    state.updateTote(t);
                  },
                ),
              ],
            ),
          )).toList(),
          
          // Add Item Action
          TextButton.icon(
            onPressed: () => _showAddItemDialog(context, t, state),
            icon: const Icon(Icons.add, size: 16, color: Color(0xFF00FF41)),
            label: const Text("ADD NEW ITEM", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11)),
          ),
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
        title: const Text("ADD ITEM", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: "Item name...", hintStyle: TextStyle(color: Colors.white24)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          TextButton(onPressed: () {
            if (controller.text.isNotEmpty) {
              t.itemQuantities[controller.text] = 1;
              state.updateTote(t);
            }
            Navigator.pop(ctx);
          }, child: const Text("ADD", style: TextStyle(color: Color(0xFF00FF41)))),
        ],
      ),
    );
  }
}
