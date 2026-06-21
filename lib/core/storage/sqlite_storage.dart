import 'package:sqflite/sqflite.dart';

import '../models/password_entry.dart';

class SqliteStorage {
  static const _dbName = 'password_manager.db';
  static const _tableName = 'password_entries';

  Database? _db;

  Future<void> init() async {
    _db = await openDatabase(
      _dbName,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            username TEXT NOT NULL,
            encrypted_password TEXT NOT NULL,
            url TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Database get _database {
    if (_db == null) throw StateError('SqliteStorage not initialized');
    return _db!;
  }

  Future<List<PasswordEntry>> getAll() async {
    final rows = await _database.query(
      _tableName,
      orderBy: 'updated_at DESC',
    );
    return rows.map(PasswordEntry.fromMap).toList();
  }

  Future<void> insert(PasswordEntry entry) async {
    await _database.insert(
      _tableName,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> update(PasswordEntry entry) async {
    await _database.update(
      _tableName,
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  Future<void> delete(String id) async {
    await _database.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteAll() async {
    await _database.delete(_tableName);
  }
}
