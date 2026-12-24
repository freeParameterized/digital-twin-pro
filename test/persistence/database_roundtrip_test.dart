import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/services/database_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dtp_db_');
    await DatabaseService().closeDatabase();
    DatabaseService().setProjectPath(dir.path);
  });
  tearDown(() async {
    await DatabaseService().closeDatabase();
    await dir.delete(recursive: true);
  });

  test('a tote survives insert, update and reopen with every field', () async {
    final db = DatabaseService();
    final t = Tote(row: 1, col: 2, contents: 'Hammer, Nails', itemQuantities: {'Hammer': '1', 'Nails': '~40'}, emojis: '🛠️', photoPath: '/x/a.jpg', photoGallery: ['/x/b.jpg']);
    await db.insertTote(t);
    await db.updateTote(t.copyWith(row: 0, col: 0, nextToteId: 'next', isDocked: false));
    await db.closeDatabase();
    db.setProjectPath(dir.path);
    final all = await db.getAllTotes();
    expect(all.length, 1);
    final back = all.single;
    expect(back.id, t.id);
    expect((back.row, back.col), (0, 0));
    expect(back.itemQuantities, {'Hammer': '1', 'Nails': '~40'});
    expect(back.photoGallery, ['/x/b.jpg']);
    expect(back.nextToteId, 'next');
    expect(back.isDocked, isFalse);
  });

  test('an old version-10 project database is migrated and keeps its rows', () async {
    final path = '${dir.path}/inventory.db';
    final old = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(version: 10, onCreate: (db, v) async {
      await db.execute('''CREATE TABLE totes(id TEXT PRIMARY KEY, displayAlias TEXT, row INTEGER, col INTEGER, orphanX REAL, orphanZ REAL,
        lidColor INTEGER, bodyColor INTEGER, style TEXT, isXrayMode INTEGER, contents TEXT, bullets TEXT, photoPath TEXT, photoGallery TEXT,
        qrData TEXT, dbIconDisplayMode TEXT, createdAt TEXT, updatedAt TEXT, itemQuantities TEXT, aiFeedback INTEGER, emojis TEXT)''');
    }));
    final now = DateTime.now().toIso8601String();
    await old.insert('totes', {'id': '0xOLD', 'displayAlias': 'A1', 'row': 2, 'col': 3, 'lidColor': 0xFFFFEB3B, 'bodyColor': 0xFF212121,
      'contents': 'Old stuff', 'createdAt': now, 'updatedAt': now, 'itemQuantities': '{"Box":"2"}'});
    await old.close();

    final db = DatabaseService();
    final before = await db.getAllTotes();
    expect(before.single.id, '0xOLD');
    expect(before.single.itemQuantities, {'Box': '2'});
    await db.updateTote(before.single.copyWith(row: 0, category: 'Tools'));
    await db.closeDatabase();
    db.setProjectPath(dir.path);
    final after = (await db.getAllTotes()).single;
    expect(after.row, 0);
    expect(after.category, 'Tools');
  });
}
