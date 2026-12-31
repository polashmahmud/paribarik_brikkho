import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

/// Keeps a PNG: in the gallery on a phone, where the person says elsewhere.
/// Gives what to tell them, or null when they thought better of it.
Future<String?> savePicture(Uint8List png, String name) async {
  final phone =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (phone) {
    try {
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      await Gal.putImageBytes(png, name: name);
      return 'কার্ডটি গ্যালারিতে রাখা হলো';
    } on GalException catch (e) {
      debugPrint('gallery: $e');
      return e.type == GalExceptionType.permissionDenied
          ? 'গ্যালারিতে রাখার অনুমতি দিন'
          : 'কার্ডটি রাখা গেল না';
    }
  }
  final to = await FilePicker.saveFile(
    fileName: '$name.png',
    bytes: png,
    mimeType: 'image/png',
    dialogTitle: 'কার্ডটি কোথায় রাখবেন?',
  );
  return kIsWeb
      ? 'কার্ডটি ডাউনলোড হয়েছে'
      : to == null
      ? null
      : 'কার্ডটি রাখা হলো';
}

Future<void> sharePicture(Uint8List png, String name) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: '$name.png')],
        fileNameOverrides: ['$name.png'],
      ),
    );

Future<void> shareText(String text) =>
    SharePlus.instance.share(ShareParams(text: text));
