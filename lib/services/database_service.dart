import 'package:free_inventory_management_system/compat/io.dart';
import 'package:flutter/foundation.dart';
import 'package:csv/csv.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import '../models/tote.dart';
import '../l10n/l10n.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  String? _projectPath;

  /// Set project path for project-scoped database. When set, DB lives at {path}/inventory.db
  void setProjectPath(String? path) {
    if (_projectPath != path) {
      _projectPath = path;
      _database = null; // Force reinit on next access
    }
  }

  /// Close database (call before switching projects)
  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final String dbPath = _projectPath != null
        ? join(_projectPath!, 'inventory.db')
        : join(await getDatabasesPath(), 'digital_twin_pro_v5.db');
    return await openDatabase(
      dbPath, 
      version: 11, // 11: columns Tote.toMap() always wrote but the table never had (every save failed), + category
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE totes ADD COLUMN itemQuantities TEXT');
          await db.execute('ALTER TABLE totes ADD COLUMN aiFeedback INTEGER');
        }
        if (oldVersion < 4) {
          await db.execute('ALTER TABLE totes ADD COLUMN bullets TEXT');
        }
        if (oldVersion < 5) {
          await db.execute('ALTER TABLE totes ADD COLUMN style TEXT');
          await db.execute('ALTER TABLE totes ADD COLUMN isXrayMode INTEGER');
        }
        // CRITICAL FIX: Add missing displayAlias column (Platinum Refactor)
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE totes ADD COLUMN displayAlias TEXT');
        }
        // LIVING INVENTORY: Add emojis column
        if (oldVersion < 7) {
          await db.execute('ALTER TABLE totes ADD COLUMN emojis TEXT');
        }
        // FLOOR ORPHAN: Add orphanX/orphanZ for parked floor position
        if (oldVersion < 8) {
          await db.execute('ALTER TABLE totes ADD COLUMN orphanX REAL');
          await db.execute('ALTER TABLE totes ADD COLUMN orphanZ REAL');
        }
        // FIX "EATING/CRASH" BUG: Add photoGallery column
        if (oldVersion < 9) {
          await db.execute('ALTER TABLE totes ADD COLUMN photoGallery TEXT');
          debugPrint('DB MIGRATION: Added photoGallery column (version 9)');
        }
        if (oldVersion < 10) {
          await db.execute('ALTER TABLE totes ADD COLUMN dbIconDisplayMode TEXT');
          debugPrint('DB MIGRATION: Added dbIconDisplayMode column (version 10)');
        }
        if (oldVersion < 11) {
          await _addMissingColumns(db);
          debugPrint('DB MIGRATION: Added orphanY/nextToteId/isDocked/category (version 11)');
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE totes(
            id TEXT PRIMARY KEY,
            displayAlias TEXT,
            row INTEGER,
            col INTEGER,
            orphanX REAL,
            orphanZ REAL,
            lidColor INTEGER,
            bodyColor INTEGER,
            style TEXT,
            isXrayMode INTEGER,
            contents TEXT, 
            bullets TEXT,
            photoPath TEXT,
            photoGallery TEXT,
            qrData TEXT,
            dbIconDisplayMode TEXT,
            createdAt TEXT,
            updatedAt TEXT,
            itemQuantities TEXT,
            aiFeedback INTEGER,
            emojis TEXT,
            orphanY REAL,
            nextToteId TEXT,
            isDocked INTEGER,
            category TEXT
          )
        ''');
      },
      onOpen: (db) async {
        // Belt and braces: a DB created by an older build at version 11 with a
        // different column set still gets everything Tote.toMap() writes.
        await _addMissingColumns(db);
      },
    );
  }

  static const Map<String, String> _requiredColumns = {
    'orphanY': 'REAL',
    'nextToteId': 'TEXT',
    'isDocked': 'INTEGER',
    'category': 'TEXT',
    'photoGallery': 'TEXT',
    'dbIconDisplayMode': 'TEXT',
    'emojis': 'TEXT',
    'orphanX': 'REAL',
    'orphanZ': 'REAL',
    'displayAlias': 'TEXT',
    'itemQuantities': 'TEXT',
    'aiFeedback': 'INTEGER',
    'bullets': 'TEXT',
    'style': 'TEXT',
    'isXrayMode': 'INTEGER',
  };

  static Future<void> _addMissingColumns(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(totes)');
    final have = info.map((r) => r['name'].toString()).toSet();
    for (final e in _requiredColumns.entries) {
      if (!have.contains(e.key)) {
        await db.execute('ALTER TABLE totes ADD COLUMN ${e.key} ${e.value}');
      }
    }
  }

  Future<void> insertTote(Tote tote) async {
    final db = await database;
    await db.insert('totes', tote.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateTote(Tote tote) async {
    final db = await database;
    await db.update('totes', tote.toMap(), where: 'id = ?', whereArgs: [tote.id]);
  }

  Future<List<Tote>> getAllTotes() async {
    final db = await database;
    final maps = await db.query('totes');
    return maps.map((e) => Tote.fromMap(e)).toList();
  }

  Future<void> deleteTote(String id) async {
    final db = await database;
    await db.delete('totes', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> exportInventoryToCSV() async {
    final db = await database;
    final totes = await db.query('totes');
    
    List<List<dynamic>> rows = [];
    rows.add(["Tote ID", "Row", "Col", "Style", "X-Ray", "Contents", "Quantities", "Feedback", "Updated At"]);
    
    for (var row in totes) {
      rows.add([
        row['id'], row['row'], row['col'], row['style'], row['isXrayMode'] == 1 ? "YES" : "NO",
        row['contents'], row['itemQuantities'],
        row['aiFeedback'] == 1 ? "Pos" : (row['aiFeedback'] == 0 ? "Neg" : "N/A"),
        row['updatedAt']
      ]);
    }

    String csvData = const ListToCsvConverter().convert(rows);
    final directory = await getApplicationDocumentsDirectory();
    final path = "${directory.path}/inventory_export_" + DateTime.now().millisecondsSinceEpoch.toString() + ".csv";
    await File(path).writeAsString(csvData);
    await Share.shareXFiles([XFile(path)], text: l10nNow.exportShareText);
  }
}
