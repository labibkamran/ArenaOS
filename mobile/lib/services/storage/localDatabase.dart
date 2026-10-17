// SQLite persistence for cached screens, app settings and the offline action queue
import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/syncModel.dart';

class LocalDatabase {
  LocalDatabase._(this._db);

  final Database _db;

  static Future<LocalDatabase> open() async {
    final path = p.join(await getDatabasesPath(), 'nascon_app.db');
    final db = await openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute('CREATE TABLE cache (key TEXT PRIMARY KEY, body TEXT NOT NULL, saved_at TEXT NOT NULL)');
      await db.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      await db.execute(
        'CREATE TABLE queue (action_id TEXT PRIMARY KEY, type TEXT NOT NULL, queued_at TEXT NOT NULL, base_version INTEGER NOT NULL, '
        'payload TEXT NOT NULL, description TEXT NOT NULL, status TEXT NOT NULL, error_code TEXT)',
      );
    });
    return LocalDatabase._(db);
  }

  Future<String?> readSetting(String key) async {
    final rows = await _db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> writeSetting(String key, String value) =>
      _db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Object?> readCache(String key) async {
    final rows = await _db.query('cache', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : jsonDecode(rows.first['body'] as String);
  }

  Future<void> writeCache(String key, Object body) => _db.insert(
        'cache',
        {'key': key, 'body': jsonEncode(body), 'saved_at': DateTime.now().toUtc().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> saveAction(QueuedAction action) => _db.insert(
        'queue',
        {
          'action_id': action.actionId,
          'type': action.type,
          'queued_at': action.queuedAt,
          'base_version': action.baseVersion,
          'payload': jsonEncode(action.payload),
          'description': action.description,
          'status': action.status.name,
          'error_code': action.errorCode,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<List<QueuedAction>> loadActions() async {
    final rows = await _db.query('queue', orderBy: 'queued_at ASC');
    return [
      for (final row in rows)
        QueuedAction(
          actionId: row['action_id'] as String,
          type: row['type'] as String,
          queuedAt: row['queued_at'] as String,
          baseVersion: row['base_version'] as int,
          payload: Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map),
          description: row['description'] as String,
          status: ActionStatus.values.byName(row['status'] as String),
          errorCode: row['error_code'] as String?,
        ),
    ];
  }

  Future<void> deleteFinishedActions() => _db.delete('queue', where: 'status != ?', whereArgs: [ActionStatus.pending.name]);
}
