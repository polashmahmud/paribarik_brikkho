import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';

import '../util/fmt.dart';
import '../util/tree_file.dart';
import 'pictures.dart';

String get _name => 'paribarik-brikkho-${todayStr()}.json';

/// Null when no file was chosen.
Future<TreeFile?> pickTreeFile() async {
  // Any file: a phone may not know a .json that came by message as one.
  final file = (await FilePicker.pickFiles()).firstOrNull;
  if (file == null) return null;
  return compute(readTreeFile, await file.readAsBytes());
}

/// Whether it was kept; false when they thought better of it.
Future<bool> saveTreeFile(Uint8List bytes) async =>
    await FilePicker.saveFile(
          fileName: _name,
          bytes: bytes,
          mimeType: 'application/json',
          dialogTitle: 'ফাইলটি কোথায় রাখবেন?',
        ) !=
        null ||
    kIsWeb;

Future<void> shareTreeFile(Uint8List bytes) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/json', name: _name)],
    fileNameOverrides: [_name],
  ),
);

/// A photo out of a file, small enough for the server; null if it is not a
/// picture. Meant for [compute].
Uint8List? photoFromFile(String base64) {
  try {
    final bytes = base64Decode(base64);
    // One this app wrote is fine as it is; pressing it again would blur it.
    if (bytes.length <= 1 << 20 &&
        img.JpegDecoder().startDecode(bytes) != null) {
      return bytes;
    }
    return shrink((bytes, 1800));
  } catch (_) {
    return null;
  }
}
