// A whole tree as one file: JSON, with the photos inside it. The family app
// writes the same format, so a change here must stay readable by both; see
// [treeFileVersion].

import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../models.dart';
import 'social_links.dart' show kSocialKinds;
import 'tree_edit.dart';

const _app = 'paribarik-brikkho';

/// Raise it only when an older app could no longer read the file rightly.
const treeFileVersion = 1;

/// Why a file cannot be used, in words for the person who chose it.
class TreeFileException implements Exception {
  final String message;
  const TreeFileException(this.message);

  @override
  String toString() => message;
}

class TreeFile {
  final List<Relative> people;

  /// Who the person that made the file is in it.
  final String? self;

  /// The photos as base64, by the [Relative.photoId] in this file.
  final Map<String, String> photos;

  const TreeFile({required this.people, this.self, this.photos = const {}});

  Iterable<Relative> get real => people.where((p) => !p.placeholder);
}

Uint8List writeTreeFile(TreeFile f) => utf8.encode(
  jsonEncode({
    'app': _app,
    'version': treeFileVersion,
    'self': f.self,
    'people': [
      for (final p in f.people) {'id': p.id, ...p.toJson()},
    ],
    'photos': f.photos,
  }),
);

/// Takes what the server would take and leaves out the rest: one odd value
/// must not cost the whole family.
TreeFile readTreeFile(Uint8List bytes) {
  final Object? raw;
  try {
    raw = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const TreeFileException('এটি পারিবারিক বৃক্ষের ফাইল নয়।');
  }
  if (raw is! Map || raw['app'] != _app || raw['people'] is! List) {
    throw const TreeFileException('এটি পারিবারিক বৃক্ষের ফাইল নয়।');
  }
  if (raw['version'] case final v when v is! int || v > treeFileVersion) {
    throw const TreeFileException(
      'ফাইলটি অ্যাপের নতুন সংস্করণে তৈরি। অ্যাপ আপডেট করে আবার চেষ্টা করুন।',
    );
  }
  final people = <String, Relative>{};
  for (final p in raw['people'] as List) {
    if (_person(p) case final p?) people[p.id] = p;
  }
  final photos = raw['photos'];
  final file = TreeFile(
    people: people.values.toList(),
    self: _text(raw['self'], 100),
    photos: {
      if (photos is Map)
        for (final MapEntry(:key, :value) in photos.entries)
          if (value is String) '$key': value,
    },
  );
  if (file.real.isEmpty) {
    throw const TreeFileException('ফাইলটিতে কোনো মানুষ নেই।');
  }
  return file;
}

Relative? _person(Object? j) {
  if (j is! Map) return null;
  final id = _text(j['id'], 100);
  if (id == null) return null;
  final placeholder = j['placeholder'] == true;
  final nick = _text(j['nick'], 60) ?? '';
  final birth = _date(j['birth']);
  final spouses = <String, RelativeSpouse>{};
  for (final s in _list(j['spouses'])) {
    if (s is! Map) continue;
    if (_text(s['id'], 100) case final to?) {
      spouses[to] = RelativeSpouse(to, _year(s['year']));
    }
  }
  final social = j['social'];
  return Relative(
    id: id,
    name: placeholder
        ? ''
        : _text(j['name'], 100) ?? (nick.isEmpty ? 'নাম নেই' : nick),
    placeholder: placeholder,
    nick: nick,
    gender: j['gender'] == 'f' ? 'f' : 'm',
    fatherId: _text(j['father_id'], 100),
    motherId: _text(j['mother_id'], 100),
    spouses: spouses.values.toList(),
    bonds: {for (final b in _list(j['bonds'])) ?_text(b, 100)}.toList(),
    birth: birth,
    birthYear: _year(j['birth_year']),
    birthDay: birth == null ? _day(j['birth_day']) : null,
    approx: j['approx'] == true,
    dead: j['dead'] == true,
    death: _date(j['death']),
    deathYear: _year(j['death_year']),
    phones: _texts(j['phones'], 40),
    emails: _texts(j['emails'], 200),
    social: {
      if (social is Map)
        for (final k in kSocialKinds) k.key: ?_text(social[k.key], 300),
    },
    place: _text(j['place'], 200) ?? '',
    job: _text(j['job'], 200) ?? '',
    blood: _text(j['blood'], 10) ?? '',
    note: _text(j['note'], 2000) ?? '',
    photoId: _text(j['photo_id'], 100),
  );
}

List<Object?> _list(Object? v) => v is List ? v : const [];

String? _text(Object? v, int max) {
  if (v is! String) return null;
  final t = v.trim();
  if (t.isEmpty) return null;
  return t.length <= max ? t : String.fromCharCodes(t.runes.take(max)).trim();
}

List<String> _texts(Object? v, int max) =>
    [for (final t in _list(v)) ?_text(t, max)].take(10).toList();

int? _year(Object? v) => v is int && v >= 1000 && v <= 2200 ? v : null;

String? _date(Object? v) {
  if (v is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) return null;
  // 31 February would roll over into March.
  final d = DateTime.tryParse(v);
  return d != null && d.toIso8601String().startsWith(v) ? v : null;
}

String? _day(Object? v) => v is String && _date('2000-$v') != null ? v : null;

/// What bringing a file in would do; nothing is changed until
/// `Store.importTree` saves [edit].
class TreeMerge {
  final TreeEditor edit;

  /// People new to the tree, and those here already who gained something.
  final int added;
  final int filled;

  /// Which of [TreeFile.photos] each person is to get.
  final Map<String, String> photos;

  /// [TreeFile.self] as they are called in this tree.
  final String? self;

  const TreeMerge(this.edit, this.added, this.filled, this.photos, this.self);

  bool get isEmpty => added == 0 && filled == 0;
}

/// A name that is the same each time for one thing in one tree, so a file
/// brought in again finds what it brought before, and never the same in two
/// trees: the server keeps an id for one tree only.
String treeFileId(int tree, String what) =>
    const Uuid().v5('7f6f3a52-5b0c-4b57-9a86-0d5a3c1e2b94', '$tree/$what');

/// Adds [file]'s people to [current]. Whoever is here already keeps what is
/// written about them; only what was empty is filled in.
TreeMerge mergeTreeFile(Iterable<Relative> current, TreeFile file, int tree) {
  final ed = TreeEditor(current);
  final here = {...ed.people.keys};
  final ids = {
    for (final p in file.people)
      p.id: here.contains(p.id) ? p.id : treeFileId(tree, p.id),
  };
  final photos = <String, String>{};

  for (final p in file.people) {
    final id = ids[p.id]!;
    var at = ed[id];
    if (at == null || (at.placeholder && !p.placeholder)) {
      final was = at;
      at = Relative.fromJson(id, p.toJson())
        ..fatherId = was?.fatherId
        ..motherId = was?.motherId
        ..spouses = [...?was?.spouses]
        ..bonds = [...?was?.bonds]
        ..photoId = null;
      ed.add(at);
    } else if (!p.placeholder) {
      _fill(at, p);
    }
    final photo = p.photoId;
    if (at.photoId == null && !p.placeholder && file.photos[photo] != null) {
      photos[id] = photo!;
    }
  }

  // Parents first: whether an unnamed one is needed depends on them.
  bool above(String who, String of) {
    final seen = <String>{};
    bool up(String? i) {
      final p = ed[i];
      if (p == null || !seen.add(p.id)) return false;
      return p.id == who || up(p.fatherId) || up(p.motherId);
    }

    return up(of);
  }

  for (final p in file.people) {
    final at = ed[ids[p.id]]!;
    final f = ed[ids[p.fatherId]], m = ed[ids[p.motherId]];
    // A loop of ancestors would have no top to draw the tree from.
    if (at.fatherId == null && f != null && f.isMale && !above(at.id, f.id)) {
      at.fatherId = f.id;
    }
    if (at.motherId == null && m != null && !m.isMale && !above(at.id, m.id)) {
      at.motherId = m.id;
    }
  }

  // An unnamed parent is only there to hold children together.
  while (true) {
    final parents = {
      for (final p in ed.people.values) ...[?p.fatherId, ?p.motherId],
    };
    final idle = [
      for (final p in ed.people.values)
        if (p.placeholder && !here.contains(p.id) && !parents.contains(p.id))
          p.id,
    ];
    if (idle.isEmpty) break;
    idle.forEach(ed.people.remove);
  }

  for (final p in file.people) {
    final at = ed[ids[p.id]];
    if (at == null) continue;
    for (final s in p.spouses) {
      final to = ed[ids[s.id]];
      if (to == null || to.gender == at.gender) continue;
      if (at.spouses.length < 20 && to.spouses.length < 20) {
        ed.addMarriage(at.id, to.id, s.year);
      }
    }
    for (final b in p.bonds) {
      final to = ed[ids[b]];
      if (to == null || to.id == at.id) continue;
      if (at.bonds.length >= 100 || to.bonds.length >= 100) continue;
      if (!at.bonds.contains(to.id)) at.bonds.add(to.id);
      if (!to.bonds.contains(at.id)) to.bonds.add(at.id);
    }
  }

  final touched = {for (final p in ed.changes.put) p.id, ...photos.keys};
  final self = ed[ids[file.self]];
  return TreeMerge(
    ed,
    ed.people.values
        .where((p) => !p.placeholder && !here.contains(p.id))
        .length,
    touched.where(here.contains).length,
    photos,
    self == null || self.placeholder ? null : self.id,
  );
}

void _fill(Relative at, Relative p) {
  if (at.nick.isEmpty) at.nick = p.nick;
  if (at.birth == null && at.birthYear == null && at.birthDay == null) {
    at
      ..birth = p.birth
      ..birthYear = p.birthYear
      ..birthDay = p.birthDay
      ..approx = p.approx;
  }
  if (p.dead && at.death == null && at.deathYear == null) {
    at
      ..dead = true
      ..death = p.death
      ..deathYear = p.deathYear;
  }
  if (at.phones.isEmpty) at.phones = [...p.phones];
  if (at.emails.isEmpty) at.emails = [...p.emails];
  at.social = {...p.social, ...at.social};
  if (at.place.isEmpty) at.place = p.place;
  if (at.job.isEmpty) at.job = p.job;
  if (at.blood.isEmpty) at.blood = p.blood;
  if (at.note.isEmpty) at.note = p.note;
}
