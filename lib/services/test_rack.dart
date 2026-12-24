import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../compat/io.dart';
import '../config/build_flags.dart';
import '../models/inventory_state.dart';
import 'debug_logger.dart';
import 'project_manager.dart';
import 'pc_backup_mirror.dart';

/// A separate "Test Rack" project for fake data, so trying the organizer
/// never touches the real inventory. Opening it remembers the real project;
/// [backToMyRack] reopens that one.
class TestRack {
  TestRack._();

  static const String projectName = 'Test Rack';
  static const String _folder = 'Test_Rack';
  static const String _kRealProject = 'dtp_real_project_path';

  static bool isOpen(ProjectManager pm) => pm.hasOpenProject && p.basename(pm.currentProjectDir!.path) == _folder;

  static Future<void> _saveCurrent(ProjectManager pm, InventoryState state) async {
    if (!pm.hasOpenProject) return;
    pm.syncMetadataFromState(state.getUiStateForConfig());
    await pm.saveProject();
    if (kHomeBuild) await PcBackupMirror.instance.mirror(pm.currentProjectDir);
  }

  /// Opens (creating if needed) the Test Rack and fills it with fresh fake
  /// bins. Returns how many bins were made, or -1 on failure.
  static Future<int> openAndFill(ProjectManager pm, InventoryState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!isOpen(pm)) {
        if (pm.hasOpenProject) await prefs.setString(_kRealProject, pm.currentProjectDir!.path);
        await _saveCurrent(pm, state);
        final grid = (state.gridRows, state.gridCols);
        final root = (await pm.defaultProjectsDir).path;
        final path = p.join(root, _folder);
        final ok = await File(p.join(path, 'project_config.json')).exists()
            ? await pm.openProject(path)
            : await pm.saveAs(projectName);
        if (!ok || !isOpen(pm)) return -1;
        // Same grid as the real rack, so the shots look like home.
        pm.updateMetadata('gridRows', grid.$1);
        pm.updateMetadata('gridCols', grid.$2);
        await state.loadFromProject(pm.currentProjectDir!.path, pm.projectMetadata);
      }
      final n = await state.populateRackWithTestData(sandbox: true);
      await _saveCurrent(pm, state);
      DebugLogger().log("TEST_RACK: open with $n fake bins");
      return n;
    } catch (e) {
      DebugLogger().log("TEST_RACK ERROR: $e");
      return -1;
    }
  }

  /// Reopens the project that was open before the Test Rack.
  static Future<bool> backToMyRack(ProjectManager pm, InventoryState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? path = prefs.getString(_kRealProject);
      if (path == null || !await Directory(path).exists()) {
        path = p.join((await pm.defaultProjectsDir).path, 'DefaultProject');
      }
      if (!await File(p.join(path, 'project_config.json')).exists()) return false;
      await _saveCurrent(pm, state);
      if (!await pm.openProject(path)) return false;
      await state.loadFromProject(path, pm.projectMetadata);
      DebugLogger().log("TEST_RACK: back to ${p.basename(path)}");
      return true;
    } catch (e) {
      DebugLogger().log("TEST_RACK ERROR (back): $e");
      return false;
    }
  }
}
