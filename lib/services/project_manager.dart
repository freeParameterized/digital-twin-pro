import 'package:free_inventory_management_system/compat/io.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';
import '../l10n/l10n.dart';

/// PROJECT MANAGER: Treats folders as projects for organized data storage
/// 
/// Directory Structure:
/// ```
/// MyProject/
/// ├── project_config.json   (metadata, settings, timestamps)
/// ├── data/                  (CSV imports, inventory snapshots)
/// │   ├── inventory_export.csv
/// │   └── import_2024.csv
/// └── assets/                (images, screenshots, receipts)
///     └── tote_photo_001.jpg
/// ```
class ProjectManager extends ChangeNotifier {
  Directory? _currentProjectDir;
  Map<String, dynamic> _projectMetadata = {};
  List<String> _recentProjects = [];
  bool _isDirty = false; // Track unsaved changes
  
  // Getters
  Directory? get currentProjectDir => _currentProjectDir;
  Map<String, dynamic> get projectMetadata => _projectMetadata;
  List<String> get recentProjects => List.unmodifiable(_recentProjects);
  bool get hasOpenProject => _currentProjectDir != null;
  bool get isDirty => _isDirty;
  String get projectName => _projectMetadata['name'] ?? 'Untitled';
  
  /// Get default projects directory (Android-safe: app-private, no permission needed)
  Future<Directory> get defaultProjectsDir async {
    final prefs = await SharedPreferences.getInstance();
    final savedRoot = prefs.getString('lastProjectRoot');
    if (savedRoot != null && await Directory(savedRoot).exists()) {
      return Directory(savedRoot);
    }
    // Android: the app's own folder on shared storage, so projects and photos
    // can be copied to a PC over USB with no permissions.
    // Elsewhere, or if that folder is unavailable: app support directory.
    String base;
    try {
      final ext = Platform.isAndroid ? await getExternalStorageDirectory() : null;
      base = ext?.path ?? (await getApplicationSupportDirectory()).path;
    } catch (_) {
      base = (await getApplicationSupportDirectory()).path;
    }
    final projectsDir = Directory(p.join(base, 'DigitalTwinProjects'));
    if (!await projectsDir.exists()) {
      await projectsDir.create(recursive: true);
    }
    await prefs.setString('lastProjectRoot', projectsDir.path);
    return projectsDir;
  }

  /// Save last project root (when user picks folder via picker)
  Future<void> _saveLastProjectRoot(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastProjectRoot', p.dirname(path));
  }
  
  // ===========================================================================
  // SAVE AS: Create new project directory with structure
  // ===========================================================================
  
  /// Create a new project at specified location
  /// Returns true if successful
  Future<bool> saveAs(String projectName, {String? parentPath}) async {
    try {
      // Default to app's projects directory
      final parent = parentPath ?? (await defaultProjectsDir).path;
      
      // Sanitize project name for filesystem
      final safeName = _sanitizeFilename(projectName);
      final projectPath = p.join(parent, safeName);
      final dir = Directory(projectPath);
      
      // Check if already exists
      if (await dir.exists()) {
        // Generate unique name
        int counter = 1;
        String uniquePath = projectPath;
        while (await Directory(uniquePath).exists()) {
          uniquePath = '${projectPath}_$counter';
          counter++;
        }
        await Directory(uniquePath).create(recursive: true);
        _currentProjectDir = Directory(uniquePath);
      } else {
        await dir.create(recursive: true);
        _currentProjectDir = dir;
      }
      
      // Create subfolders (standardized structure)
      await Directory(p.join(_currentProjectDir!.path, 'data')).create();
      await Directory(p.join(_currentProjectDir!.path, 'assets')).create();
      await Directory(p.join(_currentProjectDir!.path, 'photos')).create();
      
      // Initialize metadata
      _projectMetadata = {
        'name': projectName,
        'version': '1.0.7',
        'created': DateTime.now().toIso8601String(),
        'lastModified': DateTime.now().toIso8601String(),
        'author': 'Digital Twin Pro User',
        'toteCount': 0,
        'description': '',
        'tags': <String>[],
      };
      
      await saveProject();
      await DatabaseService().closeDatabase();
      DatabaseService().setProjectPath(_currentProjectDir!.path);
      _addToRecentProjects(_currentProjectDir!.path);
      _isDirty = false;
      notifyListeners();
      
      return true;
    } catch (e) {
      debugPrint('ProjectManager.saveAs ERROR: $e');
      return false;
    }
  }
  
  /// Save full project: config, ensure DB at project path, copy photos to photos/
  Future<bool> saveFullProject(List<String> photoPaths) async {
    if (_currentProjectDir == null) return false;
    try {
      await saveProject();
      DatabaseService().setProjectPath(_currentProjectDir!.path);
      final photosDir = Directory(p.join(_currentProjectDir!.path, 'photos'));
      if (!await photosDir.exists()) await photosDir.create(recursive: true);
      for (final src in photoPaths) {
        if (src.isEmpty) continue;
        try {
          final f = File(src);
          if (await f.exists()) {
            final name = p.basename(src);
            await f.copy(p.join(photosDir.path, name));
          }
        } catch (_) {}
      }
      _isDirty = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ProjectManager.saveFullProject ERROR: $e');
      return false;
    }
  }
  
  /// Let user choose location via file picker
  Future<bool> saveAsWithPicker(String projectName) async {
    try {
      final selectedDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: l10nNow.projectPickLocation,
      );
      
      if (selectedDir == null) return false;
      
      final ok = await saveAs(projectName, parentPath: selectedDir);
      if (ok) await _saveLastProjectRoot(_currentProjectDir!.path);
      return ok;
    } catch (e) {
      debugPrint('ProjectManager.saveAsWithPicker ERROR: $e');
      return false;
    }
  }
  
  // ===========================================================================
  // SAVE: Update existing project config
  // ===========================================================================
  
  /// Save current project state to config file
  Future<bool> saveProject() async {
    if (_currentProjectDir == null) return false;
    
    try {
      final configFile = File(p.join(_currentProjectDir!.path, 'project_config.json'));
      _projectMetadata['lastModified'] = DateTime.now().toIso8601String();
      
      final encoder = const JsonEncoder.withIndent('  ');
      await configFile.writeAsString(encoder.convert(_projectMetadata));
      
      _isDirty = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ProjectManager.saveProject ERROR: $e');
      return false;
    }
  }
  
  /// Update metadata field and mark dirty
  void updateMetadata(String key, dynamic value) {
    _projectMetadata[key] = value;
    _isDirty = true;
    notifyListeners();
  }

  /// Sync UI state from InventoryState into project metadata (call before saveProject)
  void syncMetadataFromState(Map<String, dynamic> uiState) {
    for (final e in uiState.entries) {
      _projectMetadata[e.key] = e.value;
    }
  }
  
  // ===========================================================================
  // OPEN: Load existing project from folder
  // ===========================================================================
  
  /// Open project from specified path. Sets project-scoped DB and ensures folders exist.
  Future<bool> openProject(String path) async {
    try {
      final dir = Directory(path);
      final configFile = File(p.join(path, 'project_config.json'));
      
      if (!await configFile.exists()) {
        throw Exception('Not a valid project folder - missing project_config.json');
      }
      
      final content = await configFile.readAsString();
      _projectMetadata = Map<String, dynamic>.from(jsonDecode(content));
      _currentProjectDir = dir;
      
      // Ensure subfolders exist (standardized structure)
      await Directory(p.join(path, 'data')).create(recursive: true);
      await Directory(p.join(path, 'assets')).create(recursive: true);
      await Directory(p.join(path, 'photos')).create(recursive: true);
      
      // Project-scoped database
      await DatabaseService().closeDatabase();
      DatabaseService().setProjectPath(path);
      
      await _saveLastProjectRoot(path);
      _addToRecentProjects(path);
      _isDirty = false;
      notifyListeners();
      
      return true;
    } catch (e) {
      debugPrint('ProjectManager.openProject ERROR: $e');
      return false;
    }
  }
  
  /// Open project via file picker
  Future<bool> openWithPicker() async {
    try {
      final selectedDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: l10nNow.projectPickFolder,
      );
      
      if (selectedDir == null) return false;
      
      return await openProject(selectedDir);
    } catch (e) {
      debugPrint('ProjectManager.openWithPicker ERROR: $e');
      return false;
    }
  }
  
  // ===========================================================================
  // IMPORT CSV: Copy external CSV into project /data folder
  // ===========================================================================
  
  /// Import CSV file into project data folder
  /// Returns path to imported file, or null on failure
  Future<String?> importCsv(File externalCsv) async {
    if (_currentProjectDir == null) return null;
    
    try {
      final fileName = p.basename(externalCsv.path);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueName = '${p.basenameWithoutExtension(fileName)}_$timestamp.csv';
      final destinationPath = p.join(_currentProjectDir!.path, 'data', uniqueName);
      
      // Copy file
      await externalCsv.copy(destinationPath);
      
      // Update metadata
      List<String> imports = List<String>.from(_projectMetadata['dataImports'] ?? []);
      imports.add(uniqueName);
      _projectMetadata['dataImports'] = imports;
      _projectMetadata['lastImport'] = DateTime.now().toIso8601String();
      
      _isDirty = true;
      notifyListeners();
      
      return destinationPath;
    } catch (e) {
      debugPrint('ProjectManager.importCsv ERROR: $e');
      return null;
    }
  }
  
  /// Pick and import CSV via file picker
  Future<String?> importCsvWithPicker() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'CSV'],
        dialogTitle: l10nNow.projectPickCsv,
      );
      
      if (result == null || result.files.isEmpty) return null;
      
      final filePath = result.files.single.path;
      if (filePath == null) return null;
      
      return await importCsv(File(filePath));
    } catch (e) {
      debugPrint('ProjectManager.importCsvWithPicker ERROR: $e');
      return null;
    }
  }
  
  /// Parse CSV file and return as List of Maps
  Future<List<Map<String, dynamic>>> parseCsv(String csvPath) async {
    try {
      final file = File(csvPath);
      final content = await file.readAsString();
      
      final rows = const CsvToListConverter().convert(content, eol: '\n');
      if (rows.isEmpty) return [];
      
      // First row is headers
      final headers = rows[0].map((h) => h.toString()).toList();
      
      // Convert remaining rows to maps
      return rows.skip(1).map((row) {
        final map = <String, dynamic>{};
        for (int i = 0; i < headers.length && i < row.length; i++) {
          map[headers[i]] = row[i];
        }
        return map;
      }).toList();
    } catch (e) {
      debugPrint('ProjectManager.parseCsv ERROR: $e');
      return [];
    }
  }
  
  /// List all CSV files in project data folder
  Future<List<File>> listDataFiles() async {
    if (_currentProjectDir == null) return [];
    
    try {
      final dataDir = Directory(p.join(_currentProjectDir!.path, 'data'));
      if (!await dataDir.exists()) return [];
      
      return await dataDir
          .list()
          .where((e) => e is File && e.path.toLowerCase().endsWith('.csv'))
          .cast<File>()
          .toList();
    } catch (e) {
      debugPrint('ProjectManager.listDataFiles ERROR: $e');
      return [];
    }
  }
  
  // ===========================================================================
  // ASSET MANAGEMENT
  // ===========================================================================
  
  /// Import asset (image, etc) into project assets folder
  Future<String?> importAsset(File externalFile, {String? customName}) async {
    if (_currentProjectDir == null) return null;
    
    try {
      final ext = p.extension(externalFile.path);
      final baseName = customName ?? p.basenameWithoutExtension(externalFile.path);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueName = '${baseName}_$timestamp$ext';
      final destinationPath = p.join(_currentProjectDir!.path, 'assets', uniqueName);
      
      await externalFile.copy(destinationPath);
      
      _isDirty = true;
      notifyListeners();
      
      return destinationPath;
    } catch (e) {
      debugPrint('ProjectManager.importAsset ERROR: $e');
      return null;
    }
  }
  
  /// List all files in project assets folder
  Future<List<File>> listAssets() async {
    if (_currentProjectDir == null) return [];
    
    try {
      final assetsDir = Directory(p.join(_currentProjectDir!.path, 'assets'));
      if (!await assetsDir.exists()) return [];
      
      return await assetsDir
          .list()
          .where((e) => e is File)
          .cast<File>()
          .toList();
    } catch (e) {
      debugPrint('ProjectManager.listAssets ERROR: $e');
      return [];
    }
  }
  
  // ===========================================================================
  // EXPORT
  // ===========================================================================
  
  /// Export inventory data to CSV in project data folder
  Future<String?> exportToCsv(List<Map<String, dynamic>> data, String filename) async {
    if (_currentProjectDir == null) return null;
    
    try {
      if (data.isEmpty) return null;
      
      // Get headers from first row
      final headers = data.first.keys.toList();
      
      // Build CSV rows
      final rows = <List<dynamic>>[headers];
      for (var item in data) {
        rows.add(headers.map((h) => item[h] ?? '').toList());
      }
      
      final csvContent = const ListToCsvConverter().convert(rows);
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final safeName = _sanitizeFilename(filename);
      final exportPath = p.join(_currentProjectDir!.path, 'data', '${safeName}_$timestamp.csv');
      
      await File(exportPath).writeAsString(csvContent);
      
      return exportPath;
    } catch (e) {
      debugPrint('ProjectManager.exportToCsv ERROR: $e');
      return null;
    }
  }
  
  /// Export inventory data to JSON in project data folder
  Future<String?> exportToJson(List<Map<String, dynamic>> data, String filename) async {
    if (_currentProjectDir == null) return null;
    
    try {
      if (data.isEmpty) return null;
      
      final encoder = const JsonEncoder.withIndent('  ');
      final jsonContent = encoder.convert(data);
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final safeName = _sanitizeFilename(filename);
      final exportPath = p.join(_currentProjectDir!.path, 'data', '${safeName}_$timestamp.json');
      
      await File(exportPath).writeAsString(jsonContent);
      
      return exportPath;
    } catch (e) {
      debugPrint('ProjectManager.exportToJson ERROR: $e');
      return null;
    }
  }
  
  /// Export inventory data to FODS (Flat OpenDocument Spreadsheet) - LibreOffice compatible
  /// This is an open-source, liability-free Excel-style format
  Future<String?> exportToOds(List<Map<String, dynamic>> data, String filename) async {
    if (_currentProjectDir == null) return null;
    
    try {
      if (data.isEmpty) return null;
      
      // Get headers from first row
      final headers = data.first.keys.toList();
      
      // Build FODS XML content
      final buffer = StringBuffer();
      buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
      buffer.writeln('<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"');
      buffer.writeln('  xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"');
      buffer.writeln('  xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"');
      buffer.writeln('  xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"');
      buffer.writeln('  xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"');
      buffer.writeln('  office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.spreadsheet">');
      
      // Styles for header row (bold)
      buffer.writeln('  <office:automatic-styles>');
      buffer.writeln('    <style:style style:name="ce1" style:family="table-cell">');
      buffer.writeln('      <style:text-properties fo:font-weight="bold"/>');
      buffer.writeln('    </style:style>');
      buffer.writeln('  </office:automatic-styles>');
      
      buffer.writeln('  <office:body>');
      buffer.writeln('    <office:spreadsheet>');
      buffer.writeln('      <table:table table:name="Inventory">');
      
      // Column definitions
      for (int i = 0; i < headers.length; i++) {
        buffer.writeln('        <table:table-column/>');
      }
      
      // Header row (bold)
      buffer.writeln('        <table:table-row>');
      for (var header in headers) {
        final escaped = _escapeXml(header.toString());
        buffer.writeln('          <table:table-cell table:style-name="ce1" office:value-type="string">');
        buffer.writeln('            <text:p>$escaped</text:p>');
        buffer.writeln('          </table:table-cell>');
      }
      buffer.writeln('        </table:table-row>');
      
      // Data rows
      for (var item in data) {
        buffer.writeln('        <table:table-row>');
        for (var header in headers) {
          final value = item[header];
          final escaped = _escapeXml(value?.toString() ?? '');
          
          // Check if numeric for proper typing
          if (value is num) {
            buffer.writeln('          <table:table-cell office:value-type="float" office:value="$value">');
            buffer.writeln('            <text:p>$value</text:p>');
            buffer.writeln('          </table:table-cell>');
          } else {
            buffer.writeln('          <table:table-cell office:value-type="string">');
            buffer.writeln('            <text:p>$escaped</text:p>');
            buffer.writeln('          </table:table-cell>');
          }
        }
        buffer.writeln('        </table:table-row>');
      }
      
      buffer.writeln('      </table:table>');
      buffer.writeln('    </office:spreadsheet>');
      buffer.writeln('  </office:body>');
      buffer.writeln('</office:document>');
      
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final safeName = _sanitizeFilename(filename);
      final exportPath = p.join(_currentProjectDir!.path, 'data', '${safeName}_$timestamp.fods');
      
      await File(exportPath).writeAsString(buffer.toString());
      
      return exportPath;
    } catch (e) {
      debugPrint('ProjectManager.exportToOds ERROR: $e');
      return null;
    }
  }
  
  /// Escape special XML characters
  String _escapeXml(String text) {
    return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
  }

  /// Automatically load the last project or create/load a default one
  Future<bool> autoLoadProject() async {
    try {
      await loadRecentProjects();
      
      // 1. Try last project
      if (_recentProjects.isNotEmpty) {
        final lastPath = _recentProjects.first;
        if (await Directory(lastPath).exists()) {
          return await openProject(lastPath);
        }
      }
      
      // 2. Try default project in Documents
      final defaultDir = await defaultProjectsDir;
      final defaultProjectPath = p.join(defaultDir.path, 'DefaultProject');
      
      if (await Directory(defaultProjectPath).exists()) {
        return await openProject(defaultProjectPath);
      } else {
        // Create default project template
        return await saveAs('DefaultProject');
      }
    } catch (e) {
      debugPrint('ProjectManager.autoLoadProject ERROR: $e');
      return false;
    }
  }

  // ===========================================================================
  // RECENT PROJECTS
  // ===========================================================================
  
  void _addToRecentProjects(String path) {
    _recentProjects.remove(path); // Remove if exists
    _recentProjects.insert(0, path); // Add to front
    if (_recentProjects.length > 10) {
      _recentProjects = _recentProjects.sublist(0, 10);
    }
    // Persist now: Android kills apps without a "close project", and the
    // next launch must reopen this one.
    saveRecentProjects();
  }
  
  /// Load recent projects list from persistent storage
  Future<void> loadRecentProjects() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final recentsFile = File(p.join(appDir.path, 'recent_projects.json'));
      
      if (await recentsFile.exists()) {
        final content = await recentsFile.readAsString();
        final list = jsonDecode(content) as List;
        _recentProjects = list.cast<String>();
        
        // Verify projects still exist
        _recentProjects = await Future.wait(
          _recentProjects.map((path) async {
            final exists = await Directory(path).exists();
            return exists ? path : null;
          }),
        ).then((list) => list.whereType<String>().toList());
        
        notifyListeners();
      }
    } catch (e) {
      debugPrint('ProjectManager.loadRecentProjects ERROR: $e');
    }
  }
  
  /// Save recent projects list
  Future<void> saveRecentProjects() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final recentsFile = File(p.join(appDir.path, 'recent_projects.json'));
      await recentsFile.writeAsString(jsonEncode(_recentProjects));
    } catch (e) {
      debugPrint('ProjectManager.saveRecentProjects ERROR: $e');
    }
  }
  
  // ===========================================================================
  // CLOSE PROJECT
  // ===========================================================================
  
  /// Close current project (optionally save first)
  Future<void> closeProject({bool save = true}) async {
    if (save && _isDirty) {
      await saveProject();
    }
    await saveRecentProjects();
    await DatabaseService().closeDatabase();
    DatabaseService().setProjectPath(null);
    
    _currentProjectDir = null;
    _projectMetadata = {};
    _isDirty = false;
    notifyListeners();
  }
  
  // ===========================================================================
  // HELPERS
  // ===========================================================================
  
  /// Sanitize string for use as filename
  String _sanitizeFilename(String name) {
    return name
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
  }
}
