import 'dart:typed_data';

import 'api.dart';

/// Where files are kept on this device: a folder, or a browser's storage.
abstract interface class FileStore {
  /// Null when it is not here.
  Future<Uint8List?> read(String id);
  Future<void> write(String id, Uint8List bytes);
  Future<void> clear();
}

/// Relatives' photos, kept on this device after the first look so they
/// open with no internet.
class FileBox {
  final FileStore _kept;
  final Api _api;
  final _fetching = <String, Future<Uint8List>>{};

  /// The pictures seen last, so a list scrolled back shows them at once.
  final _recent = <String, Uint8List>{};

  FileBox(this._kept, this._api);

  Future<void> put(String id, Uint8List bytes) => _kept.write(id, bytes);

  Future<Uint8List> get(String id) async {
    if (_recent[id] case final bytes?) return bytes;
    final bytes =
        await _kept.read(id) ??
        await (_fetching[id] ??= _fetch(id).whenComplete(() {
          _fetching.remove(id);
        }));
    if (bytes.length < 1 << 20) {
      if (_recent.length >= 40) _recent.remove(_recent.keys.first);
      _recent[id] = bytes;
    }
    return bytes;
  }

  Future<Uint8List> _fetch(String id) async {
    final Uint8List bytes;
    try {
      bytes = await _api.download('tree/files/$id');
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      throw const ApiException(404, 'ছবিটি এখনো সার্ভারে আসেনি।');
    }
    await put(id, bytes);
    return bytes;
  }

  /// False when the file is no longer here to send.
  Future<bool> upload(String id) async {
    final bytes = await _kept.read(id);
    if (bytes == null) return false;
    await _api.upload('tree/files/$id', id, bytes);
    return true;
  }

  Future<void> clear() {
    _recent.clear();
    return _kept.clear();
  }
}
