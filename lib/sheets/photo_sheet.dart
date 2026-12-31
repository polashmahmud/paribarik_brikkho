import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../platform.dart';
import '../services/pictures.dart';
import '../widgets/parts.dart';

/// The longest side a face is kept at.
const _side = 1000;

/// A picture from the camera, the gallery or the computer, made small enough
/// to send over a slow line. Null when none was chosen.
Future<Uint8List?> choosePhoto(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  if (isDesktop) return pickPicture(messenger, side: _side);
  final from = await showAppSheet<ImageSource>(
    context,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          'ক্যামেরায় তুলুন',
          icon: LucideIcons.camera,
          kind: ButtonKind.soft,
          onTap: () => Navigator.pop(ctx, ImageSource.camera),
        ),
        const SizedBox(height: 8),
        AppButton(
          'গ্যালারি থেকে নিন',
          icon: LucideIcons.image,
          kind: ButtonKind.soft,
          onTap: () => Navigator.pop(ctx, ImageSource.gallery),
        ),
      ],
    ),
  );
  if (from == null) return null;
  try {
    final x = await ImagePicker().pickImage(
      source: from,
      maxWidth: _side.toDouble(),
      maxHeight: _side.toDouble(),
      imageQuality: 82,
    );
    return await x?.readAsBytes();
  } catch (e) {
    debugPrint('image: $e');
    showToast(messenger, 'ছবি নেওয়া যায়নি। ফোনের অনুমতি দেখুন।');
    return null;
  }
}
