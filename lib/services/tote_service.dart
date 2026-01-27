import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../models/inventory_state.dart';
import '../models/tote.dart';

/// Service for tote docking and stream. Wraps [InventoryState] (SQLite-backed).
/// Stitch-before-dock prevents "Upstream Decapitation" (downstream totes vanishing).
class ToteService {
  ToteService(this._state) {
    _state.addListener(_onStateChanged);
  }

  final InventoryState _state;
  final StreamController<List<Tote>> _controller = StreamController<List<Tote>>.broadcast();

  void _onStateChanged() {
    if (!_controller.isClosed) {
      _controller.add(List.from(_state.allTotes));
    }
  }

  /// Stream of ALL totes in the room — docked and undocked. No "Invisibility Cloak": AR renders everything.
  Stream<List<Tote>> getAllTotesStream() {
    _controller.add(List.from(_state.allTotes));
    return _controller.stream;
  }

  /// Dock a tote to a rack slot. Stitches the linked list (B->D) before removing C so downstream totes don't vanish.
  /// [locationId] format: "row_col" (e.g. "2_3"). [position] stored for reference (app uses row/col for rack).
  Future<void> dockTote(Tote toteToDock, String locationId, v.Vector3 position) async {
    final parts = locationId.split('_');
    if (parts.length != 2) return;
    final row = int.tryParse(parts[0]);
    final col = int.tryParse(parts[1]);
    if (row == null || col == null) return;
    await _state.restoreOrphanedTote(toteToDock, row, col);
  }

  void dispose() {
    _state.removeListener(_onStateChanged);
    _controller.close();
  }
}
