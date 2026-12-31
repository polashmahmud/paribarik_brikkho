import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show databaseFactoryFfi;

import '../platform.dart';
import 'files.dart';
import 'local_db.dart';

/// Where a phone or Windows keeps the app's data.
Future<(LocalDb, FileStore)> openDevice() async {
  final dir = await getApplicationSupportDirectory();
  return (
    // On Windows in %APPDATA%\Polash Mahmud\Paribarik Brikkho, with the files.
    isWindows
        ? await LocalDb.open(
            factory: databaseFactoryFfi,
            path: p.join(dir.path, 'paribarik_brikkho.db'),
          )
        : await LocalDb.open(),
    FolderStore(Directory(p.join(dir.path, 'files'))),
  );
}

class FolderStore implements FileStore {
  final Directory _dir;

  FolderStore(this._dir);

  File _at(String id) => File(p.join(_dir.path, id));

  @override
  Future<Uint8List?> read(String id) async =>
      await _at(id).exists() ? await _at(id).readAsBytes() : null;

  @override
  Future<void> write(String id, Uint8List bytes) async {
    await _dir.create(recursive: true);
    // Under another name first, so that a half-written file is never used.
    final part = File('${_at(id).path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(_at(id).path);
  }

  @override
  Future<void> clear() async {
    if (await _dir.exists()) await _dir.delete(recursive: true);
  }
}
