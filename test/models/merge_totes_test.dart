import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/services/database_service.dart';

InventoryState stateWith(List<Tote> totes) {
  final s = InventoryState()
    ..enableAudio = false
    ..enableVibration = false
    ..autoUpdateQrLocationsOnMove = false;
  s.allTotes
    ..clear()
    ..addAll(totes);
  return s;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dtp_merge_');
    await DatabaseService().closeDatabase();
    DatabaseService().setProjectPath(dir.path);
  });
  tearDown(() async {
    await DatabaseService().closeDatabase();
    await dir.delete(recursive: true);
  });

  for (final donorFirst in [true, false]) {
    test('mergeTotes keeps every other tote intact (donor ${donorFirst ? 'before' : 'after'} survivor)', () async {
      final donor = Tote(id: 'DONOR000', row: 0, col: 1, itemQuantities: {'Hammer': '1', 'Nails': '10'});
      final survivor = Tote(id: 'SURVIV00', row: 2, col: 3, itemQuantities: {'Wrench': '3', 'Nails': '5'});
      final other = Tote(id: 'OTHER000', row: 4, col: 0, itemQuantities: {'Hats': '4'});
      final s = stateWith(donorFirst ? [donor, survivor, other] : [survivor, donor, other]);

      final merged = await s.mergeTotes(survivor, donor);

      expect(merged, isNotNull);
      final ids = s.allTotes.map((t) => t.id).toList();
      expect(ids.toSet(), {'SURVIV00', 'OTHER000'});
      expect(ids.length, 2, reason: 'no duplicate ids');
      final m = s.allTotes.firstWhere((t) => t.id == 'SURVIV00');
      expect(m.itemQuantities, {'Wrench': '3', 'Nails': '15', 'Hammer': '1'});
      expect((m.row, m.col), (2, 3));
      expect(s.allTotes.firstWhere((t) => t.id == 'OTHER000').itemQuantities, {'Hats': '4'});
    });
  }

  test('restoreTotes brings a merged-away tote back exactly', () async {
    final donor = Tote(id: 'DONOR000', row: 0, col: 1, itemQuantities: {'Hammer': '1'});
    final survivor = Tote(id: 'SURVIV00', row: 2, col: 3, itemQuantities: {'Wrench': '3'});
    final s = stateWith([donor, survivor]);
    final snap = [for (final t in s.allTotes) InventoryState.snapshotTote(t)];
    await s.mergeTotes(survivor, donor);
    await s.restoreTotes(snap);
    expect(s.allTotes.map((t) => t.id).toSet(), {'DONOR000', 'SURVIV00'});
    expect(s.allTotes.firstWhere((t) => t.id == 'SURVIV00').itemQuantities, {'Wrench': '3'});
    expect(s.allTotes.firstWhere((t) => t.id == 'DONOR000').itemQuantities, {'Hammer': '1'});
  });
}
