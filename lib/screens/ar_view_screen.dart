import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:arcore_flutter_plugin/arcore_flutter_plugin.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../services/tote_service.dart';

/// Zone result for pan-end raycast (floor, trash, or invalid).
enum ZoneType { floor, trash, none }

/// AR View: Transient floor highlight, blue multi-select empty slots, bulletproof floor docking.
class ArViewScreen extends StatefulWidget {
  const ArViewScreen({super.key});

  @override
  State<ArViewScreen> createState() => _ArViewScreenState();
}

class _ArViewScreenState extends State<ArViewScreen> {
  ArCoreController? arCoreController;

  // ----- 1. Transient Floor Highlight (breathing reticle) -----
  ArCoreNode? floorNode;
  v.Vector3? _lastFloorHitPosition;

  // ----- 2. Blue Multi-Select & Smart Plus Button -----
  final Set<String> _selectedEmptySlotIds = {};
  String? _lastSelectedSlotId;
  final Map<String, ArCoreNode> _emptySlotNodes = {};
  bool _showPlusButton = false;
  Offset? _plusButtonPosition;

  @override
  void dispose() {
    arCoreController?.dispose();
    super.dispose();
  }

  void _onArCoreViewCreated(ArCoreController controller) {
    arCoreController = controller;

    controller.onPlaneTap = _onPlaneTap;
    controller.onNodeTap = _onNodeTap;
  }

  /// Called when a plane is tapped. Creates/updates floor cursor and runs proximity highlight.
  void _onPlaneTap(List<ArCoreHitTestResult> hits) {
    if (hits.isEmpty) return;
    final hit = hits.first;
    _lastFloorHitPosition = hit.translation;
    if (_lastFloorHitPosition == null) return;

    if (floorNode == null) {
      _createFloorNode();
      if (floorNode == null) return;
      arCoreController?.addArCoreNode(floorNode!);
    }
    _updateFloorHighlight(hit);
  }

  void _createFloorNode() {
    final mat = ArCoreMaterial(
      color: Colors.yellowAccent.withOpacity(0.3),
      metallic: 1.0,
      roughness: 0.0,
    );
    final cube = ArCoreCube(
      materials: [mat],
      size: v.Vector3(0.3, 0.02, 0.3),
    );
    floorNode = ArCoreNode(
      name: 'floor_cursor',
      shape: cube,
      position: _lastFloorHitPosition ?? v.Vector3.zero(),
    );
  }

  /// 1. Transient Floor Highlight: proximity-based fade. Only visible near valid drop zone.
  /// < 0.5m = solid, 0.5m–2.0m = linear fade to 0, > 2.0m = invisible.
  void _updateFloorHighlight(ArCoreHitTestResult hit) {
    if (floorNode == null || arCoreController == null) return;

    final hitPosition = hit.translation;
    final distance = hit.distance;

    double opacity = 0.0;
    if (distance < 0.5) {
      opacity = 1.0;
    } else if (distance < 2.0) {
      opacity = 1.0 - ((distance - 0.5) / 1.5);
    }
    // else > 2.0m: opacity stays 0.0 (invisible)

    final shape = floorNode!.shape;
    if (shape != null && shape.materials.value.isNotEmpty) {
      shape.materials.value = [
        ArCoreMaterial(
          color: Colors.yellowAccent.withOpacity(opacity * 0.6),
          metallic: 1.0,
          roughness: 0.0,
        ),
      ];
    }
    floorNode!.position!.value = hitPosition;
  }

  /// 2. Blue Selection: "Forcefield" overlay. Plugin can't repaint materials — spawn a new node on top.
  void _handleEmptySlotTap(String slotId, ArCoreNode slotNode) {
    final highlightName = '${slotId}_blue_highlight';
    setState(() {
      if (_selectedEmptySlotIds.contains(slotId)) {
        _selectedEmptySlotIds.remove(slotId);
        arCoreController?.removeNode(nodeName: highlightName);
        if (_lastSelectedSlotId == slotId) {
          _lastSelectedSlotId =
              _selectedEmptySlotIds.isNotEmpty ? _selectedEmptySlotIds.last : null;
        }
      } else {
        _selectedEmptySlotIds.add(slotId);
        final overlayNode = ArCoreNode(
          name: highlightName,
          position: v.Vector3.zero(),
          shape: ArCoreCube(
            materials: [
              ArCoreMaterial(color: Colors.indigo.withOpacity(0.8), metallic: 0.5, roughness: 0.5),
            ],
            size: v.Vector3(0.32, 0.32, 0.32),
          ),
        );
        arCoreController?.addArCoreNode(overlayNode, parentNodeName: slotNode.name);
        _lastSelectedSlotId = slotId;
      }
      _updatePlusButtonPosition(_lastSelectedSlotId);
    });
  }

  /// Legacy node-swap path; kept if overlay is not used for a given slot.
  void _swapSlotNodeVisual(String slotId, ArCoreNode oldNode) {
    final isSelected = _selectedEmptySlotIds.contains(slotId);
    final name = 'slot_$slotId';
    final position = oldNode.position?.value ?? v.Vector3.zero();
    arCoreController?.removeNode(nodeName: name);
    _emptySlotNodes.remove(slotId);
    final color = isSelected
        ? Colors.indigo.withOpacity(0.6)
        : Colors.yellow.withOpacity(0.3);
    final mat = ArCoreMaterial(color: color, metallic: 0.5, roughness: 0.5);
    final cube = ArCoreCube(materials: [mat], size: v.Vector3(0.2, 0.2, 0.2));
    final newNode = ArCoreNode(name: name, shape: cube, position: position);
    arCoreController?.addArCoreNode(newNode);
    _emptySlotNodes[slotId] = newNode;
  }

  void _updateSlotVisual(ArCoreNode node, {required bool isSelected}) {
    final color = isSelected
        ? Colors.indigo.withOpacity(0.6)
        : Colors.yellow.withOpacity(0.3);
    final shape = node.shape;
    if (shape != null) {
      shape.materials.value = [
        ArCoreMaterial(color: color, metallic: 0.5, roughness: 0.5),
      ];
    }
  }

  void _updatePlusButtonPosition(String? slotId) {
    if (slotId == null) {
      _showPlusButton = false;
      _plusButtonPosition = null;
      return;
    }
    final node = _emptySlotNodes[slotId];
    if (node == null || node.position == null) {
      _showPlusButton = false;
      return;
    }
    // Position plus button in overlay from 3D slot center (simplified: center of screen for demo).
    _plusButtonPosition = Offset(
      MediaQuery.sizeOf(context).width * 0.5,
      MediaQuery.sizeOf(context).height * 0.4,
    );
    _showPlusButton = true;
  }

  void _removePlusButton() {
    setState(() {
      _showPlusButton = false;
      _plusButtonPosition = null;
    });
  }

  void _onPlusButtonTapped() {
    final state = context.read<InventoryState>();
    for (final id in _selectedEmptySlotIds) {
      _instantiateBoxInSlot(id, state);
    }
    setState(() {
      for (final id in _selectedEmptySlotIds) {
        final name = 'slot_$id';
        arCoreController?.removeNode(nodeName: name);
        _emptySlotNodes.remove(id);
      }
      _selectedEmptySlotIds.clear();
      _lastSelectedSlotId = null;
      _removePlusButton();
    });
  }

  void _instantiateBoxInSlot(String slotId, InventoryState state) {
    final parts = slotId.split('_');
    if (parts.length != 2) return;
    final r = int.tryParse(parts[0]);
    final c = int.tryParse(parts[1]);
    if (r == null || c == null) return;
    state.addNewToteToSlot(r, c);
  }

  void _onNodeTap(String nodeName) {
    if (nodeName.startsWith('slot_')) {
      final slotId = nodeName.substring(5);
      final node = _emptySlotNodes[slotId];
      if (node != null) _handleEmptySlotTap(slotId, node);
    }
  }

  /// 3. Airtight floor drop: mutate existing tote only. No new ID, no generic box.
  /// orphanToteWithPosition does copyWith(row:-1,col:-1,orphanX,orphanZ) and preserves
  /// photoPath, photoGallery, contents, createdDate. AR view uses state.allTotes (all totes).
  void _handleFloorDrop(String toteId, v.Vector3 floorPosition) {
    final state = context.read<InventoryState>();
    final index = state.allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) return;
    final existingTote = state.allTotes[index];

    state.orphanToteWithPosition(
      existingTote,
      orphanX: floorPosition.x,
      orphanZ: floorPosition.z,
    );

    _moveExistingNodeToFloor(toteId, floorPosition);
  }

  /// 3. Bulletproof Floor Docking: ZoneType + data-first move (no tote recreation).
  /// Call this from your pan/drag-end handler when the user releases a tote.
  void _onTotePanEnd(String toteId, Offset screenPosition) {
    final hitType = _raycastForZones(screenPosition);

    if (hitType == ZoneType.floor) {
      final floorPos = _getFloorHitPosition(screenPosition);
      _handleFloorDrop(toteId, floorPos);
    } else if (hitType == ZoneType.trash) {
      _deleteTote(toteId);
    } else {
      _animateNodeBackToParent(toteId);
    }
  }

  ZoneType _raycastForZones(Offset screenPosition) {
    final size = MediaQuery.sizeOf(context);
    if (size.height <= 0) return ZoneType.none;
    final normalizedY = screenPosition.dy / size.height;
    if (normalizedY > 0.85) return ZoneType.trash;
    if (_lastFloorHitPosition != null && normalizedY > 0.2 && normalizedY < 0.8) {
      return ZoneType.floor;
    }
    return ZoneType.none;
  }

  v.Vector3 _getFloorHitPosition(Offset screenPosition) {
    return _lastFloorHitPosition ?? v.Vector3.zero();
  }

  /// Move the existing tote's AR node to floor position (no new node created).
  void _moveExistingNodeToFloor(String toteId, v.Vector3 worldPos) {
    final name = 'tote_$toteId';
    final node = _emptySlotNodes[name];
    if (node != null && node.position != null) {
      node.position!.value = worldPos;
    }
  }

  void _moveNodeToWorld(String toteId, v.Vector3 worldPos) {
    _moveExistingNodeToFloor(toteId, worldPos);
  }

  void _deleteTote(String toteId) {
    context.read<InventoryState>().deleteTote(toteId);
    arCoreController?.removeNode(nodeName: 'tote_$toteId');
  }

  void _animateNodeBackToParent(String toteId) {
    // Snap tote node back to its parent/original slot position.
    final state = context.read<InventoryState>();
    final index = state.allTotes.indexWhere((t) => t.id == toteId);
    if (index == -1) return;
    // Optional: animate AR node back to slot; state already reflects current position.
  }

  @override
  Widget build(BuildContext context) {
    final toteService = Provider.of<ToteService>(context, listen: false);
    // AR-First: Show EVERYTHING in the room. Never use getAvailableTotesStream() — that would cull docked boxes.
    return Scaffold(
      body: StreamBuilder<List<Tote>>(
        stream: toteService.getAllTotesStream(),
        builder: (context, snapshot) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ArCoreView(
                onArCoreViewCreated: _onArCoreViewCreated,
                enableTapRecognizer: true,
                enableUpdateListener: false,
                enablePlaneRenderer: false,
              ),
              if (_showPlusButton && _plusButtonPosition != null)
                Positioned(
                  left: _plusButtonPosition!.dx - 28,
                  top: _plusButtonPosition!.dy - 28,
                  child: Material(
                    color: Colors.indigo,
                    shape: const CircleBorder(),
                    elevation: 4,
                    child: InkWell(
                      onTap: _onPlusButtonTapped,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(Icons.add, color: Colors.white, size: 32),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
