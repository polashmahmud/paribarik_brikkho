import 'dart:typed_data';

import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'files.dart';
import 'local_db.dart';

/// Where a browser keeps the app's data: SQLite over IndexedDB. It needs
/// `web/sqlite3.wasm` and `web/sqflite_sw.js`; see the README.
Future<(LocalDb, FileStore)> openDevice() async {
  final files = await databaseFactoryFfiWeb.openDatabase(
    'paribarik_brikkho_files.db',
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE files (id TEXT PRIMARY KEY, bytes BLOB NOT NULL)',
      ),
    ),
  );
  return (
    await LocalDb.open(
      factory: databaseFactoryFfiWeb,
      path: 'paribarik_brikkho.db',
    ),
    _TableStore(files),
  );
}

class _TableStore implements FileStore {
  final Database _db;

  _TableStore(this._db);

  @override
  Future<Uint8List?> read(String id) async {
    final rows = await _db.query('files', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.first['bytes'] as Uint8List;
  }

  @override
  Future<void> write(String id, Uint8List bytes) => _db.insert('files', {
    'id': id,
    'bytes': bytes,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> clear() => _db.delete('files');
}
