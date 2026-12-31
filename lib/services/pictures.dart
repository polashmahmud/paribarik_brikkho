import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../widgets/parts.dart';

/// A picture chosen from the computer, made small enough to send over a slow
/// line. Null when none was chosen, after saying why if it could not be read.
Future<Uint8List?> pickPicture(
  ScaffoldMessengerState messenger, {
  int side = 1800,
}) async {
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp'],
    );
    final file = files.firstOrNull;
    if (file == null) return null;
    return await compute(shrink, (await file.readAsBytes(), side));
  } catch (e) {
    debugPrint('picture: $e');
    showToast(messenger, 'ছবিটি খোলা যায়নি। JPG বা PNG ছবি দিন।');
    return null;
  }
}

/// As a JPEG, upright, with no side longer than the given one.
Uint8List shrink((Uint8List, int) job) {
  final (bytes, side) = job;
  final read = img.decodeImage(bytes);
  if (read == null) throw const FormatException('not a picture');
  // Phone cameras store the turn beside the picture.
  var pic = img.bakeOrientation(read);
  if (pic.width > side || pic.height > side) {
    pic = pic.width >= pic.height
        ? img.copyResize(
            pic,
            width: side,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            pic,
            height: side,
            interpolation: img.Interpolation.average,
          );
  }
  if (pic.hasAlpha) {
    // JPEG has no see-through; without this it would come out black.
    final paper = img.Image(width: pic.width, height: pic.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    pic = img.compositeImage(paper, pic);
  }
  return img.encodeJpg(pic, quality: 82);
}
