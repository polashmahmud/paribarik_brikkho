import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/services/tree_files.dart';
import 'package:paribarik_brikkho/util/tree_edit.dart';
import 'package:paribarik_brikkho/util/tree_file.dart';
import 'package:share_plus/share_plus.dart' show XFile;

import 'support/driver.dart';
import 'support/fakes.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// Written by the family app; its own test makes the same file.
Uint8List _fromFamilyApp() =>
    File('test/fixtures/family_tree_export.json').readAsBytesSync();

Uint8List _file(List<Map<String, Object?>> people, {Object? self}) =>
    utf8.encode(
      jsonEncode({
        'app': 'paribarik-brikkho',
        'version': 1,
        'self': self,
        'people': people,
      }),
    );

TreeMerge _merge(List<Map<String, Object?>> people, [List<Relative>? now]) =>
    mergeTreeFile(now ?? const [], readTreeFile(_file(people)), 10);

Relative _named(TreeMerge m, String name) =>
    m.edit.people.values.singleWhere((p) => p.name == name);

base class _Picked extends PlatformFile {
  final Uint8List bytes;
  _Picked(this.bytes);

  @override
  String get name => 'tree.json';
  @override
  Uri get uri => Uri.parse('content://tree.json');
  @override
  XFile get xFile => XFile.fromData(bytes);
  @override
  int? lengthSync() => bytes.length;
  @override
  Future<int> length() async => bytes.length;
  @override
  Future<Uint8List> readAsBytes() async => bytes;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

class _Picker extends FilePickerPlatform {
  Uint8List? give;
  Uint8List? kept;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => [if (give case final b?) _Picked(b)];

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    kept = bytes;
    return Uri.parse('content://kept');
  }
}

void main() {
  setUpAll(loadFonts);

  group('reading', () {
    test('the family app’s file comes in whole', () {
      final m = mergeTreeFile(const [], readTreeFile(_fromFamilyApp()), 10);
      expect(m.added, 4);
      expect(m.filled, 0);
      final me = _named(m, 'আরিফ হাসান');
      expect(m.self, me.id);
      expect(m.edit[me.fatherId]!.name, 'হাসান আলী');
      expect(m.edit[me.fatherId]!.approx, isTrue);
      expect(m.edit[me.motherId]!.placeholder, isTrue);
      expect(m.edit[me.spouses.single.id]!.birthDay, '12-24');
      expect(me.spouses.single.year, 2018);
      expect(m.edit[me.bonds.single]!.name, 'কামাল');
      expect(me.social, {'facebook': 'arif.hasan', 'imo': '01711234567'});
      expect(me.phones, ['01711-234567']);
      expect(m.photos, {me.id: 'rme'});
      // The server takes nothing else for an id.
      for (final p in m.edit.people.values) {
        expect(p.id, matches(_uuid));
      }
    });

    test('says what is wrong with a file it cannot use', () {
      void refuses(Uint8List bytes, String why) => expect(
        () => readTreeFile(bytes),
        throwsA(
          isA<TreeFileException>().having(
            (e) => e.message,
            'why',
            contains(why),
          ),
        ),
      );
      refuses(Uint8List.fromList([0xff, 0xd8, 0xff]), 'ফাইল নয়');
      refuses(utf8.encode('{"app":"other","people":[]}'), 'ফাইল নয়');
      refuses(_file([]), 'কোনো মানুষ নেই');
      refuses(
        utf8.encode('{"app":"paribarik-brikkho","version":2,"people":[]}'),
        'আপডেট',
      );
    });

    test('odd values are left out, not passed to the server', () {
      final p = readTreeFile(
        _file([
          {
            'id': 'a',
            'name': 'ক' * 150,
            'gender': 'x',
            'birth': '2001-02-31',
            'birth_day': '13-40',
            'birth_year': 99,
            'phones': [for (var i = 0; i < 12; i++) '0$i', 5],
            'social': {'facebook': 'f', 'myspace': 'm'},
            'spouses': 'none',
            'note': 7,
          },
          {'name': 'আইডি নেই'},
          {'id': 'b'},
        ]),
      ).people;
      expect(p, hasLength(2));
      expect(p.first.name, hasLength(100));
      expect(p.first.gender, 'm');
      expect(p.first.birth, isNull);
      expect(p.first.birthDay, isNull);
      expect(p.first.birthYear, isNull);
      expect(p.first.phones, hasLength(10));
      expect(p.first.social, {'facebook': 'f'});
      expect(p.last.name, 'নাম নেই');
    });
  });

  group('merging', () {
    test('a file brought in twice adds nobody', () {
      final file = readTreeFile(_fromFamilyApp());
      final once = mergeTreeFile(const [], file, 10);
      final people = [...once.edit.people.values];
      for (final MapEntry(key: id, value: photo) in once.photos.entries) {
        once.edit[id]!.photoId = photo;
      }
      expect(mergeTreeFile(people, file, 10).isEmpty, isTrue);
      // In another tree they are other rows on the server.
      final there = mergeTreeFile(const [], file, 20);
      expect(
        there.edit.people.keys.toSet().intersection(
          once.edit.people.keys.toSet(),
        ),
        isEmpty,
      );
    });

    test('fills in what is empty and keeps what is written', () {
      final now = [
        Relative(id: 'a', name: 'করিম', job: 'কৃষক', phones: ['1']),
        Relative(id: 'c', name: 'পলাশ'),
      ];
      final m = _merge([
        {
          'id': 'a',
          'name': 'অন্য',
          'job': 'নেতা',
          'place': 'ঢাকা',
          'phones': ['2'],
        },
        {'id': 'c', 'name': 'পলাশ', 'father_id': 'a'},
      ], now);
      final a = m.edit['a']!;
      expect(
        (a.name, a.job, a.place, a.phones.single),
        ('করিম', 'কৃষক', 'ঢাকা', '1'),
      );
      expect(m.edit['c']!.fatherId, 'a');
      expect((m.added, m.filled), (0, 2));
    });

    test('an unnamed parent here gets the name from the file', () {
      final m = _merge(
        [
          {'id': 'f', 'name': 'করিম'},
        ],
        [
          Relative(id: 'f', placeholder: true),
          Relative(id: 'c', name: 'পলাশ', fatherId: 'f'),
        ],
      );
      expect(m.edit['f']!.name, 'করিম');
      expect(m.edit['f']!.placeholder, isFalse);
    });

    test('an unnamed parent nobody needs stays out', () {
      final m = _merge(
        [
          {'id': 'x', 'placeholder': true},
          {'id': 'c', 'name': 'পলাশ', 'father_id': 'x'},
        ],
        [
          Relative(id: 'c', name: 'পলাশ', fatherId: 'f'),
          Relative(id: 'f', name: 'করিম'),
        ],
      );
      expect(m.isEmpty, isTrue);
      expect(m.edit.people, hasLength(2));
    });

    test('links that make no family are dropped', () {
      final m = _merge([
        {'id': 'a', 'name': 'ক', 'father_id': 'b', 'mother_id': 'c'},
        {'id': 'b', 'name': 'খ', 'father_id': 'a'},
        {
          'id': 'c',
          'name': 'গ',
          'father_id': 'c',
          'spouses': [
            {'id': 'nobody'},
            {'id': 'a'},
          ],
          'bonds': ['c', 'nobody'],
        },
      ]);
      final a = _named(m, 'ক'), b = _named(m, 'খ'), c = _named(m, 'গ');
      expect(a.fatherId, b.id);
      expect(b.fatherId, isNull);
      // A mother who is not a woman, a father who is oneself.
      expect(a.motherId, isNull);
      expect(c.fatherId, isNull);
      expect(c.spouses, isEmpty);
      expect(c.bonds, isEmpty);
    });

    test('a marriage told by one side is kept on both', () {
      final m = _merge([
        {'id': 'a', 'name': 'ক', 'gender': 'm'},
        {
          'id': 'b',
          'name': 'খ',
          'gender': 'f',
          'spouses': [
            {'id': 'a', 'year': 1999},
          ],
        },
      ]);
      expect(_named(m, 'ক').spouses.single.id, _named(m, 'খ').id);
      expect(_named(m, 'ক').spouses.single.year, 1999);
    });
  });

  test('photos: a small JPEG as it is, others made one, junk refused', () {
    final pic = img.Image(width: 30, height: 20);
    final jpg = img.encodeJpg(pic);
    expect(photoFromFile(base64Encode(jpg)), jpg);
    final png = photoFromFile(base64Encode(img.encodePng(pic)))!;
    expect(img.JpegDecoder().isValidFile(png), isTrue);
    expect(photoFromFile(base64Encode([1, 2, 3])), isNull);
    expect(photoFromFile('***'), isNull);
  });

  group('the store', () {
    late FakeServer server;
    late Phone a;
    setUp(() async {
      server = FakeServer();
      a = await Phone.start(server.client);
      await a.login();
    });
    tearDown(() => a.store.dispose());

    Future<Uint8List?> photo(String base64) async => photoFromFile(base64);

    test('out of one account and into another, photos and all', () async {
      final jpg = img.encodeJpg(img.Image(width: 8, height: 8));
      final id = await a.store.addFile(jpg);
      final ed = TreeEditor(const [])
        ..add(Relative(id: newRelativeId(), name: 'করিম', photoId: id))
        ..add(Relative(id: newRelativeId(), name: 'পলাশ', photoId: 'missing'));
      final [f, c] = [...ed.people.values];
      ed.wire(RelKind.father, c.id, f.id);
      await a.store.apply(ed);
      await a.store.setSelf(c.id);
      await a.store.sync();
      final out = await a.store.exportTree();
      expect(out.lost, 1);
      final bytes = writeTreeFile(out.file);

      // Back into the same tree there is nothing to do.
      expect(a.store.mergeFile(readTreeFile(bytes)).isEmpty, isTrue);

      final b = await Phone.start(server.client);
      addTearDown(b.store.dispose);
      await b.login('01812345678');
      final got = await b.store.importTree(readTreeFile(bytes), photo: photo);
      expect((got.merge.added, got.lost), (2, 0));
      expect(b.store.me!.name, 'পলাশ');
      final father = b.store.graph[b.store.me!.fatherId]!;
      expect(father.name, 'করিম');
      await b.store.sync();
      expect(b.store.pending + b.store.refused, 0);
      expect(server.files[father.photoId], jpg);
      expect(b.store.mergeFile(readTreeFile(bytes)).isEmpty, isTrue);

      await got.undo();
      expect(b.store.graph.real, isEmpty);
      // And again after taking it back.
      await b.store.importTree(readTreeFile(bytes), photo: photo);
      expect(b.store.graph.real, hasLength(2));
    });

    test('a photo that cannot be read is left out', () async {
      final got = await a.store.importTree(
        readTreeFile(_fromFamilyApp()),
        photo: photo,
      );
      expect(got.lost, 1);
      expect(a.store.me!.photoId, isNull);
      expect(a.store.graph.real, hasLength(4));
    });
  });

  /// Reading and writing files is done on another isolate, on real time.
  Future<void> until(Driver d, bool Function() ready) async {
    for (var i = 0; i < 300 && !ready(); i++) {
      await d.t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await d.t.pump(const Duration(milliseconds: 20));
    }
    expect(ready(), isTrue);
    await d.settle();
  }

  Future<void> press(Driver d, String k) async {
    await d.reach(key(k));
    await d.t.tap(key(k));
  }

  appTest('a new account starts from the family app’s file', (d) async {
    final picker = FilePickerPlatform.instance = _Picker();
    await d.signUp();
    await d.tap('import');
    await d.tap('file_pick'); // Nothing chosen.
    expect(key('file_pick'), findsOne);
    picker.give = utf8.encode('hello');
    await press(d, 'file_pick');
    await until(d, () => find.textContaining('ফাইল নয়').evaluate().isNotEmpty);
    picker.give = _fromFamilyApp();
    await press(d, 'file_pick');
    await until(d, () => key('file_import').evaluate().isNotEmpty);
    expect(find.textContaining('আপনি হবেন আরিফ হাসান'), findsOne);
    await press(d, 'file_import');
    await until(d, () => d.store.graph.real.length == 4);
    expect(find.textContaining('৪ জন বৃক্ষে এসেছেন'), findsOne);
    expect(d.store.me!.name, 'আরিফ হাসান');
    expect(key('tab_3'), findsOne);
  });

  appTest('the tree is kept in a file and brings nothing new back', (d) async {
    final picker = FilePickerPlatform.instance = _Picker();
    await d.family();
    await d.tap('tab_3');
    await d.tap('export');
    expect(key('file_share'), d.window ? findsNothing : findsOne);
    await d.reach(key('file_save'));
    await press(d, 'file_save');
    await until(d, () => picker.kept != null);
    expect(find.text('ফাইলটি রাখা হলো'), findsOne);

    picker.give = picker.kept;
    await d.tap('import');
    await press(d, 'file_pick');
    await until(d, () => find.text('নতুন কিছু নেই').evaluate().isNotEmpty);
    await d.tap('file_cancel');

    // Another family's file goes beside the people here.
    picker.give = _fromFamilyApp();
    await d.tap('import');
    await press(d, 'file_pick');
    await until(d, () => key('file_import').evaluate().isNotEmpty);
    expect(find.text('কেউ দুবার আসতে পারেন'), findsOne);
    final before = d.store.graph.real.length;
    await press(d, 'file_import');
    await until(d, () => d.store.graph.real.length == before + 4);
    expect(d.store.me!.id, 'me');
    await d.tap(find.text('ফিরিয়ে আনুন'));
    expect(d.store.graph.real, hasLength(before));
  });
}
