import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:free_inventory_management_system/models/instruction_step.dart';
import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/services/database_service.dart';
import 'package:free_inventory_management_system/services/sorting/sort_service.dart';

InventoryState rack() {
  final s = InventoryState()
    ..gridRows = 4
    ..gridCols = 3
    ..enableAudio = false
    ..enableVibration = false
    ..autoUpdateQrLocationsOnMove = false;
  s.allTotes
    ..clear()
    ..addAll([
      Tote(id: 'TOOLS_A0', row: 0, col: 0, category: 'Tools', itemQuantities: {'Hammer': '1'}),
      Tote(id: 'TOOLS_B0', row: 1, col: 2, category: 'Tools', itemQuantities: {'Wrench': '1', 'Pliers': '2'}),
      Tote(id: 'HATS_000', row: 3, col: 1, category: 'Clothing', itemQuantities: {'Hats': '4'}),
      Tote(id: 'SCREWS00', row: 0, col: 2, category: 'Hardware', itemQuantities: {'Screws': '100'}),
      Tote(id: 'CABLES00', row: 2, col: 0, category: 'Electrical', itemQuantities: {'USB cable': '3'}),
    ]);
  return s;
}

/// Apply steps the way the canvas does and check the rack stays valid.
Future<void> applyAll(InventoryState s, List<InstructionStep> steps) async {
  for (final st in steps) {
    final src = s.allTotes.where((t) => t.id == st.sourceId).toList();
    expect(src, hasLength(1), reason: 'step ${st.id} source exists exactly once');
    if (st.actionType == ActionType.merge) {
      final sur = s.allTotes.firstWhere((t) => t.id == st.targetId);
      final m = await s.mergeTotes(sur, src.single);
      expect(m, isNotNull);
      if (st.hasDock) await s.moveTote(m!, st.dockRow!, st.dockCol!);
    } else {
      await s.moveTote(src.single, st.targetRow!, st.targetCol!);
    }
    final slots = [for (final t in s.allTotes) if (t.row >= 0) (t.row, t.col)];
    expect(slots.toSet().length, slots.length, reason: 'no two bins share a slot after ${st.id}');
  }
}

void main() {
  // The home edition always persists moves; use a throwaway database.
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dtp_sort_');
    await DatabaseService().closeDatabase();
    DatabaseService().setProjectPath(dir.path);
  });
  tearDown(() async {
    // Moves persist fire-and-forget; let those writes land before closing.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await DatabaseService().closeDatabase();
    await dir.delete(recursive: true);
  });

  test('preview sort merges like bins, docks the heavy merge low, then groups the rest', () async {
    final s = rack();
    final sug = await SortService().suggest(s, includeMerges: true);
    final merges = sug.steps.where((x) => x.actionType == ActionType.merge).toList();
    expect(merges, hasLength(1));
    final m = merges.single;
    expect(m.sourceId, 'TOOLS_A0', reason: 'fewer items = donor');
    expect(m.targetId, 'TOOLS_B0');
    expect(m.weightClass, WeightClass.heavy);
    expect(m.dockRow, 3, reason: 'Tools are heavy: bottom shelf');
    expect(sug.steps.first.actionType, ActionType.merge, reason: 'merges come first');
    expect(sug.steps.skip(1).every((x) => x.sourceId != 'TOOLS_A0'), isTrue);

    await applyAll(s, sug.steps);
    expect(s.allTotes.map((t) => t.id).toSet(), {'TOOLS_B0', 'HATS_000', 'SCREWS00', 'CABLES00'});
    expect(s.allTotes.firstWhere((t) => t.id == 'TOOLS_B0').itemQuantities.keys, containsAll(['Hammer', 'Wrench', 'Pliers']));
  });

  test('SORT ALL NOW (no merges) never removes a bin', () async {
    final s = rack();
    final sug = await SortService().suggest(s);
    expect(sug.steps.where((x) => x.actionType == ActionType.merge), isEmpty);
    await applyAll(s, sug.steps);
    expect(s.allTotes, hasLength(5));
  });
}
