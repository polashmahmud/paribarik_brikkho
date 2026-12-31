import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// One stored record with its sync state.
class Row {
  final String id;
  final Map<String, dynamic> data;

  /// Milliseconds; the later edit wins when two devices disagree.
  final int updatedAt;
  final bool deleted;

  /// Not yet accepted by the server.
  final bool dirty;

  /// Why the server refused it. It is not sent again until it is edited.
  final String? error;

  const Row({
    required this.id,
    required this.data,
    required this.updatedAt,
    this.deleted = false,
    this.dirty = false,
    this.error,
  });

  Row synced() =>
      Row(id: id, data: data, updatedAt: updatedAt, deleted: deleted);

  Row refused(String why) => Row(
    id: id,
    data: data,
    updatedAt: updatedAt,
    deleted: deleted,
    dirty: true,
    error: why,
  );
}

/// This device's copy of everything, so the app works with no internet.
class LocalDb {
  final Database _db;

  LocalDb._(this._db);

  static Future<LocalDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final file =
        path ?? p.join(await f.getDatabasesPath(), 'paribarik_brikkho.db');
    final db = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE rows (
              type TEXT NOT NULL,
              id TEXT NOT NULL,
              data TEXT NOT NULL,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL,
              dirty INTEGER NOT NULL,
              error TEXT,
              PRIMARY KEY (type, id)
            )''');
          await db.execute('CREATE TABLE meta (k TEXT PRIMARY KEY, v TEXT)');
        },
      ),
    );
    return LocalDb._(db);
  }

  Future<Map<String, Map<String, Row>>> loadRows() async {
    final out = <String, Map<String, Row>>{};
    for (final r in await _db.query('rows')) {
      final id = r['id'] as String;
      (out[r['type'] as String] ??= {})[id] = Row(
        id: id,
        data: jsonDecode(r['data'] as String) as Map<String, dynamic>,
        updatedAt: r['updated_at'] as int,
        deleted: r['deleted'] == 1,
        dirty: r['dirty'] == 1,
        error: r['error'] as String?,
      );
    }
    return out;
  }

  Future<Map<String, String>> loadMeta() async => {
    for (final r in await _db.query('meta')) r['k'] as String: r['v'] as String,
  };

  /// Writes rows and settings together or not at all, so a sync cut short
  /// never leaves the cursor ahead of the data.
  Future<void> save({
    Iterable<(String, Row)> rows = const [],
    Map<String, String> meta = const {},
  }) => _db.transaction((tx) async {
    final batch = tx.batch();
    for (final (type, r) in rows) {
      batch.insert('rows', {
        'type': type,
        'id': r.id,
        'data': jsonEncode(r.data),
        'updated_at': r.updatedAt,
        'deleted': r.deleted ? 1 : 0,
        'dirty': r.dirty ? 1 : 0,
        'error': r.error,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final MapEntry(:key, :value) in meta.entries) {
      batch.insert('meta', {
        'k': key,
        'v': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  });

  Future<void> forget(String key) =>
      _db.delete('meta', where: 'k = ?', whereArgs: [key]);

  Future<void> clear() => _db.transaction((tx) async {
    await tx.delete('rows');
    await tx.delete('meta');
  });

  Future<void> close() => _db.close();
}
