import 'dart:typed_data';

import 'package:paribarik_brikkho/services/pictures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('a large picture is made smaller and becomes a JPEG', () {
    final out = shrink((
      img.encodePng(img.Image(width: 400, height: 200)),
      100,
    ));
    expect(out.sublist(0, 2), [0xFF, 0xD8]);
    final pic = img.decodeJpg(out)!;
    expect((pic.width, pic.height), (100, 50));
  });

  test('a small one keeps its size, and see-through turns white', () {
    final clear = img.Image(width: 40, height: 60, numChannels: 4);
    final pic = img.decodeJpg(shrink((img.encodePng(clear), 100)))!;
    expect((pic.width, pic.height), (40, 60));
    expect(pic.getPixel(20, 30).r, greaterThan(250));
  });

  test('what is not a picture is refused', () {
    expect(
      () => shrink((Uint8List.fromList([1, 2, 3]), 100)),
      throwsA(anything),
    );
  });
}
