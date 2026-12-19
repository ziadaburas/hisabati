import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:path/path.dart';
import '../models/entry_model.dart';

class DatabaseService {
  static Database? _database;
  static const String _tableName = 'entries';

  static void initForWeb() {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'hisabati.db');
    return await openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await _createEntriesTable(db, _tableName);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE $_tableName ADD COLUMN rowNumber INTEGER DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          const tempTable = '${_tableName}_v3';
          await _createEntriesTable(db, tempTable);
          await db.execute('''
            INSERT OR REPLACE INTO $tempTable (
              id, amount, isCredit, date, note, customerName,
              itemName, quantity, paymentType,
              createdAt, syncStatus, isActive, rowNumber,
              updatedBy, updatedAt, apiVersion, extraFields, userId
            )
            SELECT
              id, amount, isCredit, date, note, customerName,
              '', 1, '',
              createdAt, syncStatus, isActive, rowNumber,
              '', createdAt, 1, '', userId
            FROM $_tableName
          ''');
          await db.execute('DROP TABLE $_tableName');
          await db.execute('ALTER TABLE $tempTable RENAME TO $_tableName');
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_userId ON $_tableName (userId)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_syncStatus ON $_tableName (syncStatus)',
          );
          return;
        }
        if (oldVersion < 4) {
          await db.execute(
            "ALTER TABLE $_tableName ADD COLUMN itemName TEXT DEFAULT ''",
          );
          await db.execute(
            'ALTER TABLE $_tableName ADD COLUMN quantity INTEGER DEFAULT 1',
          );
          await db.execute(
            "ALTER TABLE $_tableName ADD COLUMN paymentType TEXT DEFAULT ''",
          );
        }
        if (oldVersion < 5) {
          await db.execute(
            'ALTER TABLE $_tableName ADD COLUMN apiVersion INTEGER DEFAULT 1',
          );
          await db.execute(
            "ALTER TABLE $_tableName ADD COLUMN extraFields TEXT DEFAULT ''",
          );
        }
      },
    );
  }

  Future<void> _createEntriesTable(Database db, String tableName) async {
    await db.execute('''
      CREATE TABLE $tableName (
        id TEXT NOT NULL,
        amount REAL NOT NULL,
        isCredit INTEGER NOT NULL,
        date TEXT NOT NULL,
        note TEXT DEFAULT '',
        customerName TEXT DEFAULT '',
        itemName TEXT DEFAULT '',
        quantity INTEGER DEFAULT 1,
        paymentType TEXT DEFAULT '',
        createdAt TEXT NOT NULL,
        syncStatus INTEGER DEFAULT 1,
        isActive INTEGER DEFAULT 1,
        rowNumber INTEGER DEFAULT 0,
        updatedBy TEXT DEFAULT '',
        updatedAt TEXT DEFAULT '',
        apiVersion INTEGER DEFAULT 2,
        extraFields TEXT DEFAULT '',
        userId TEXT NOT NULL,
        PRIMARY KEY (id, userId)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_userId ON $tableName (userId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_syncStatus ON $tableName (syncStatus)',
    );
  }

  // Insert entry
  Future<void> insertEntry(String userId, EntryModel entry) async {
    final db = await database;
    await db.insert(
      _tableName,
      {...entry.toMap(), 'userId': userId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get all visible entries for workspace
  Future<List<EntryModel>> getEntries(String userId) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'userId = ? AND syncStatus != ? AND isActive = ?',
      whereArgs: [userId, 2, 1],
      orderBy: 'date DESC, createdAt DESC',
    );
    return maps.map((m) => EntryModel.fromMap(m)).toList();
  }

  // Update entry
  Future<void> updateEntry(String userId, EntryModel entry) async {
    final db = await database;
    await db.update(
      _tableName,
      {...entry.toMap(), 'userId': userId},
      where: 'id = ? AND userId = ?',
      whereArgs: [entry.id, userId],
    );
  }

  // Soft delete (mark as deleted for sync)
  Future<void> softDeleteEntry(String userId, String entryId) async {
    final db = await database;
    await db.update(
      _tableName,
      {'syncStatus': 2},
      where: 'id = ? AND userId = ?',
      whereArgs: [entryId, userId],
    );
  }

  // Hard delete
  Future<void> hardDeleteEntry(String userId, String entryId) async {
    final db = await database;
    await db.delete(
      _tableName,
      where: 'id = ? AND userId = ?',
      whereArgs: [entryId, userId],
    );
  }

  // Get pending entries (not synced)
  Future<List<EntryModel>> getPendingEntries(String userId) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'userId = ? AND syncStatus = ?',
      whereArgs: [userId, 1],
    );
    return maps.map((m) => EntryModel.fromMap(m)).toList();
  }

  Future<List<EntryModel>> getNewPendingEntries(String userId) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'userId = ? AND syncStatus = ? AND rowNumber = ?',
      whereArgs: [userId, 1, 0],
    );
    return maps.map((m) => EntryModel.fromMap(m)).toList();
  }

  Future<List<EntryModel>> getEditPendingEntries(String userId) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'userId = ? AND syncStatus = ? AND rowNumber > ?',
      whereArgs: [userId, 1, 0],
    );
    return maps.map((m) => EntryModel.fromMap(m)).toList();
  }

  // Get deleted entries (pending deletion from cloud)
  Future<List<EntryModel>> getDeletedEntries(String userId) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'userId = ? AND syncStatus = ?',
      whereArgs: [userId, 2],
    );
    return maps.map((m) => EntryModel.fromMap(m)).toList();
  }

  // Mark entry as synced
  Future<void> markAsSynced(String userId, String entryId, {int? rowNumber}) async {
    final db = await database;
    final updates = <String, dynamic>{'syncStatus': 0};
    if (rowNumber != null) {
      updates['rowNumber'] = rowNumber;
    }
    await db.update(
      _tableName,
      updates,
      where: 'id = ? AND userId = ?',
      whereArgs: [entryId, userId],
    );
  }

  /// دمج القيود القادمة من السحابة مع قاعدة البيانات المحلية دون فقدان التغييرات المعلقة محلياً
  Future<void> reconcileWithCloud(
    String userId,
    List<EntryModel> cloudEntries,
  ) async {
    final db = await database;

    await db.transaction((txn) async {
      // 1. جلب معرفات القيود المعلقة محلياً (تعديل أو إضافة أو حذف لم يُرفع بعد)
      final pendingRows = await txn.query(
        _tableName,
        columns: ['id'],
        where: 'userId = ? AND syncStatus != 0',
        whereArgs: [userId],
      );
      final pendingIds = pendingRows.map((r) => r['id'] as String).toSet();

      // 2. حذف القيود المتزامنة محلياً التي لم تعد موجودة في السحابة (حُذفت من مستخدم آخر)
      final cloudIds = cloudEntries.map((e) => e.id).toList();
      if (cloudIds.isNotEmpty) {
        final placeholders = List.filled(cloudIds.length, '?').join(',');
        await txn.delete(
          _tableName,
          where: 'userId = ? AND syncStatus = 0 AND id NOT IN ($placeholders)',
          whereArgs: [userId, ...cloudIds],
        );
      } else {
        await txn.delete(
          _tableName,
          where: 'userId = ? AND syncStatus = 0',
          whereArgs: [userId],
        );
      }

      // 3. إدراج أو تحديث القيود القادمة من السحابة (ما لم يكن للقيد تعديل محلي معلق)
      for (final entry in cloudEntries) {
        if (pendingIds.contains(entry.id)) continue;
        await txn.insert(
          _tableName,
          {...entry.copyWith(syncStatus: 0, isActive: 1).toMap(), 'userId': userId},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  // Replace all synced entries (alias for reconcileWithCloud)
  Future<void> replaceAllEntries(
    String userId,
    List<EntryModel> cloudEntries,
  ) async {
    await reconcileWithCloud(userId, cloudEntries);
  }

  // Count pending changes
  Future<int> countPendingChanges(String userId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM $_tableName WHERE userId = ? AND syncStatus != 0',
      [userId],
    );
    return (result.first['count'] as int?) ?? 0;
  }

  // Clear workspace data
  Future<void> clearUserData(String userId) async {
    final db = await database;
    await db.delete(
      _tableName,
      where: 'userId = ?',
      whereArgs: [userId],
    );
  }
}
