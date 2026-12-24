import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/services/pc_backup_mirror.dart';

void main() {
  test('mirrors owner-only db + photos into readable pc_backup copies', () async {
    final dir = await Directory.systemTemp.createTemp('dtp_mirror_');
    addTearDown(() => dir.delete(recursive: true));
    final db = File('${dir.path}/inventory.db')..writeAsStringSync('db-v1');
    await Directory('${dir.path}/photos').create();
    final photo = File('${dir.path}/photos/1.jpg')..writeAsBytesSync([1, 2, 3]);
    await Process.run('chmod', ['600', db.path, photo.path]);

    await PcBackupMirror.instance.mirror(dir, force: true);
    final bdb = File('${dir.path}/pc_backup/inventory.db');
    final bph = File('${dir.path}/pc_backup/photos/1.jpg');
    expect(bdb.readAsStringSync(), 'db-v1');
    expect(bph.readAsBytesSync(), [1, 2, 3]);
    // Group-readable (adb shell reads via group ext_data_rw on the phone).
    expect(bdb.statSync().mode & 0x20, isNot(0), reason: 'g+r');

    // Changed db is re-copied; unchanged photo is left alone.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    db.writeAsStringSync('db-v2!');
    final photoTime = bph.statSync().modified;
    await PcBackupMirror.instance.mirror(dir, force: true);
    expect(bdb.readAsStringSync(), 'db-v2!');
    expect(bph.statSync().modified, photoTime);
  });
}
