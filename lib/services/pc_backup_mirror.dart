// Readable mirror of the open project for USB backups (personal build).
//
// SQLite and the camera create inventory.db and photos owner-only (0600), so
// `adb pull` cannot read them on a release build. Files written by Dart get
// the group-readable default (0660, group ext_data_rw = adb shell), so we
// re-write copies into <project>/pc_backup/. Incremental (size + mtime) and
// at most once a minute; never touches the originals.
import 'package:free_inventory_management_system/compat/io.dart';

import 'package:path/path.dart' as p;

import 'debug_logger.dart';

class PcBackupMirror {
  PcBackupMirror._();
  static final PcBackupMirror instance = PcBackupMirror._();

  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;

  Future<void> mirror(Directory? project, {bool force = false}) async {
    if (project == null || _busy) return;
    final now = DateTime.now();
    if (!force && now.difference(_last) < const Duration(minutes: 1)) return;
    _busy = true;
    _last = now;
    try {
      final out = Directory(p.join(project.path, 'pc_backup'));
      await out.create(recursive: true);
      var copied = 0;
      Future<void> copy(File src, String rel) async {
        if (!await src.exists()) return;
        final dst = File(p.join(out.path, rel));
        final s = await src.stat();
        if (await dst.exists()) {
          final d = await dst.stat();
          if (d.size == s.size && !d.modified.isBefore(s.modified)) return;
        }
        // Not File.copy: that keeps the 0600 mode. writeAsBytes creates 0660.
        await dst.writeAsBytes(await src.readAsBytes());
        copied++;
      }

      await copy(File(p.join(project.path, 'inventory.db')), 'inventory.db');
      await copy(File(p.join(project.path, 'project_config.json')), 'project_config.json');
      final photos = Directory(p.join(project.path, 'photos'));
      if (await photos.exists()) {
        await Directory(p.join(out.path, 'photos')).create(recursive: true);
        await for (final e in photos.list()) {
          if (e is File) await copy(e, p.join('photos', p.basename(e.path)));
        }
      }
      if (copied > 0) DebugLogger().log('PC BACKUP: mirrored $copied file(s) to ${out.path}');
    } catch (e) {
      DebugLogger().log('PC BACKUP failed: $e');
    } finally {
      _busy = false;
    }
  }
}
