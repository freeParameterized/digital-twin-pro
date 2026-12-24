import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/services/database_service.dart';
import 'package:free_inventory_management_system/services/sorting/sort_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dtp_stack_');
    await DatabaseService().closeDatabase();
    DatabaseService().setProjectPath(dir.path);
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await DatabaseService().closeDatabase();
    await dir.delete(recursive: true);
  });

  InventoryState fresh() => InventoryState()
    ..gridRows = 5
    ..gridCols = 5
    ..enableAudio = false
    ..enableVibration = false
    ..autoUpdateQrLocationsOnMove = false;

  Future<void> seedFullRack({List<Tote> extra = const []}) async {
    final db = DatabaseService();
    for (int r = 0; r < 5; r++) {
      for (int c = 0; c < 5; c++) {
        await db.insertTote(Tote(id: 'R${r}C$c', row: r, col: c, createdAt: DateTime(2026, 11, 17)));
      }
    }
    for (final t in extra) {
      await db.insertTote(t);
    }
  }

  test('a startup fill during the load never stacks a blank bin on a real one', () async {
    await seedFullRack();
    final s = fresh();
    // main() does not await initialize(); the canvas fill runs meanwhile.
    final load = s.initialize();
    await s.fillAllEmptySlots();
    await load;
    final again = fresh();
    await again.initialize();
    expect(again.allTotes.length, 25, reason: 'no hidden extra bin in the database');
  });

  test('stacked slot: blank copies removed, the bin with data kept, data never deleted', () async {
    await seedFullRack(extra: [
      for (int i = 0; i < 5; i++) Tote(id: 'BLANK$i', row: 0, col: 0, createdAt: DateTime(2026, 11, 18, i)),
      Tote(id: 'REAL0000', row: 2, col: 2, contents: 'Brass inserts', itemQuantities: {'Inserts': '50'}),
    ]);
    // Free one slot so the bin with data that loses its slot has somewhere to go.
    await DatabaseService().deleteTote('R4C4');
    final s = fresh();
    await s.initialize();
    final ids = s.allTotes.map((t) => t.id).toSet();
    for (int i = 0; i < 5; i++) {
      expect(ids.contains('BLANK$i'), isFalse);
    }
    expect(ids.contains('R0C0'), isTrue, reason: 'oldest blank keeps the slot');
    expect(ids.contains('REAL0000'), isTrue);
    expect(ids.contains('R2C2'), isFalse, reason: 'blank loser in a slot with a real bin goes');
    final real = s.allTotes.firstWhere((t) => t.id == 'REAL0000');
    expect((real.row, real.col), (2, 2), reason: 'the bin with data keeps its slot');
    final slots = s.allTotes.where((t) => t.row >= 0).map((t) => (t.row, t.col)).toList();
    expect(slots.toSet().length, slots.length, reason: 'one bin per slot');
    await Future<void>.delayed(const Duration(milliseconds: 300)); // repair writes are fire-and-forget
    final reload = fresh();
    await reload.initialize();
    expect(reload.allTotes.length, s.allTotes.length, reason: 'repair is saved');
  });

  test('two bins with data in one slot: the extra moves to a free slot', () async {
    await seedFullRack(extra: [
      Tote(id: 'DATA_A00', row: 1, col: 1, contents: 'Cables', itemQuantities: {'USB': '3'}),
    ]);
    await DatabaseService().deleteTote('R4C4');
    await DatabaseService().updateTote(Tote(id: 'R1C1', row: 1, col: 1, contents: 'Gloves', itemQuantities: {'Gloves': '2'}));
    final s = fresh();
    await s.initialize();
    expect(s.allTotes.map((t) => t.id).toSet().containsAll({'DATA_A00', 'R1C1'}), isTrue);
    final slots = s.allTotes.where((t) => t.row >= 0).map((t) => (t.row, t.col)).toList();
    expect(slots.toSet().length, slots.length);
  });

  test('populate refuses a real rack but fills a sandbox with merge pairs', () async {
    await seedFullRack(extra: []);
    await DatabaseService().updateTote(Tote(id: 'R3C3', row: 3, col: 3, contents: 'Real stuff', itemQuantities: {'Thing': '1'}));
    final s = fresh();
    await s.initialize();
    expect(await s.populateRackWithTestData(), -1);
    expect(s.allTotes.any((t) => t.id == 'R3C3'), isTrue, reason: 'real bin untouched');

    final n = await s.populateRackWithTestData(sandbox: true);
    expect(n, 25);
    expect(s.allTotes.where((t) => t.category.isNotEmpty).length, greaterThanOrEqualTo(18));
    final sug = await SortService().suggest(s, includeMerges: true);
    // ignore: avoid_print
    print('test rack: ${sug.steps.length} steps, merges ${sug.steps.where((st) => st.id.startsWith('merge_')).length}');
    expect(sug.steps.where((st) => st.id.startsWith('merge_')), isNotEmpty, reason: 'PREVIEW SORT offers merges');
  });
}
