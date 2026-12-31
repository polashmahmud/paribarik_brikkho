import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../models.dart';
import '../services/contacts.dart';
import '../util/fmt.dart';
import '../util/social_links.dart';

/// How much of a date is known.
enum Known { date, day, year, none }

/// core-api takes no more numbers or addresses than this.
const mostContacts = 10;

/// A person as the form has them, until they are saved.
class PersonDraft {
  final name = TextEditingController();
  final nick = TextEditingController();
  final birthYear = TextEditingController();
  final deathYear = TextEditingController();
  final place = TextEditingController();
  final job = TextEditingController();
  final note = TextEditingController();
  final phones = <TextEditingController>[];
  final emails = <TextEditingController>[];

  /// In the order they were added.
  final social = <String, TextEditingController>{};

  String gender = 'm';
  Known birthKnown = Known.date;
  String? birth;
  String? birthDay;
  bool approx = false;
  bool alive = true;
  Known deathKnown = Known.date;
  String? death;
  String blood = '';

  /// The photo they have, and the one just taken in its place.
  String? photoId;
  Uint8List? photo;

  PersonDraft([Relative? p]) {
    if (p != null) {
      name.text = p.name;
      nick.text = p.nick;
      gender = p.gender;
      birthKnown = p.birth != null
          ? Known.date
          : p.birthYear != null
          ? Known.year
          : p.birthDay != null
          ? Known.day
          : p.placeholder
          ? Known.date
          : Known.none;
      birth = p.birth;
      birthDay = p.birthDay;
      birthYear.text = p.birthYear == null ? '' : bn(p.birthYear!);
      approx = p.approx;
      alive = !p.dead;
      deathKnown = p.death != null || !p.dead
          ? Known.date
          : p.deathYear != null
          ? Known.year
          : Known.none;
      death = p.death;
      deathYear.text = p.deathYear == null ? '' : bn(p.deathYear!);
      place.text = p.place;
      job.text = p.job;
      note.text = p.note;
      blood = p.blood;
      photoId = p.photoId;
      p.phones.forEach(addPhone);
      p.emails.forEach(addEmail);
      for (final MapEntry(:key, :value) in p.social.entries) {
        social[key] = TextEditingController(text: value);
      }
    }
    if (phones.isEmpty) addPhone('');
    if (emails.isEmpty) addEmail('');
  }

  void addPhone(String text) => phones.add(TextEditingController(text: text));
  void addEmail(String text) => emails.add(TextEditingController(text: text));

  String get cleanName => name.text.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String _text(TextEditingController c) => c.text.trim();
  static List<String> _texts(List<TextEditingController> list) => [
    for (final c in list)
      if (_text(c).isNotEmpty) _text(c),
  ];
  static int? _year(TextEditingController c) => int.tryParse(bnToEn(_text(c)));

  /// Puts all of it into [p], except the photo.
  void writeTo(Relative p) {
    final dead = !alive;
    p
      ..name = cleanName
      ..nick = _text(nick)
      ..gender = gender
      ..placeholder = false
      ..birth = birthKnown == Known.date ? birth : null
      ..birthDay = birthKnown == Known.day ? birthDay : null
      ..birthYear = birthKnown == Known.year ? _year(birthYear) : null
      ..approx = birthKnown == Known.year && approx
      ..dead = dead
      ..death = dead && deathKnown == Known.date ? death : null
      ..deathYear = dead && deathKnown == Known.year ? _year(deathYear) : null
      ..phones = _texts(phones)
      ..emails = _texts(emails)
      ..social = {
        for (final MapEntry(:key, :value) in social.entries)
          if (_text(value).isNotEmpty) key: _text(value),
      }
      ..place = _text(place)
      ..job = _text(job)
      ..blood = blood
      ..note = _text(note);
  }

  // ── What is wrong with it ───────────────────────────────────────────────

  String? get nameProblem => cleanName.isEmpty ? 'নাম লিখুন' : null;

  String? get dateProblem {
    final now = int.parse(todayStr().substring(0, 4));
    bool wrong(TextEditingController c) {
      if (_text(c).isEmpty) return false;
      final y = _year(c);
      return y == null || y < 1800 || y > now;
    }

    if (birthKnown == Known.year && wrong(birthYear)) return 'জন্মসাল ঠিক নয়';
    if (alive) return null;
    if (deathKnown == Known.year && wrong(deathYear)) {
      return 'মৃত্যুর সাল ঠিক নয়';
    }
    final p = Relative(id: '');
    writeTo(p);
    final born = p.birth ?? p.birthYear?.toString();
    final died = p.death ?? p.deathYear?.toString();
    if (born != null && died != null) {
      final n = born.length < died.length ? born.length : died.length;
      if (died.substring(0, n).compareTo(born.substring(0, n)) < 0) {
        return 'মৃত্যুর তারিখ জন্মের আগে হতে পারে না';
      }
    }
    return null;
  }

  String? get contactProblem {
    if (!alive) return null;
    for (final e in _texts(emails)) {
      if (!looksLikeEmail(e)) return 'ইমেইল ঠিক নয়: $e';
    }
    return null;
  }

  // ── From a contact ──────────────────────────────────────────────────────

  /// Puts a number in the first empty place.
  void takePhone(String n) => _take(phones, n, addPhone, samePhone);

  void _take(
    List<TextEditingController> into,
    String value,
    void Function(String) add,
    bool Function(String, String) same,
  ) {
    if (into.any((c) => same(c.text, value))) return;
    final empty = into.where((c) => _text(c).isEmpty).firstOrNull;
    if (empty != null) {
      empty.text = value;
    } else if (into.length < mostContacts) {
      add(value);
    }
  }

  /// Fills what is empty; nothing typed is ever written over.
  void takeFrom(PhoneLookup r) {
    r.phones.forEach(takePhone);
    for (final e in r.emails) {
      _take(
        emails,
        e,
        addEmail,
        (a, b) => a.trim().toLowerCase() == b.trim().toLowerCase(),
      );
    }
    for (final MapEntry(:key, :value) in r.social.entries) {
      final c = social[key] ??= TextEditingController();
      if (_text(c).isEmpty) c.text = value;
    }
    if (_text(place).isEmpty) place.text = r.place;
    if (_text(job).isEmpty) job.text = r.job;
    final p = Relative(id: '');
    writeTo(p);
    if (p.birth == null && p.birthYear == null && p.birthDay == null) {
      if (r.birth != null) {
        birthKnown = Known.date;
        birth = r.birth;
      } else if (r.birthDay != null) {
        birthKnown = Known.day;
        birthDay = r.birthDay;
      }
    }
    if (photoId == null) photo ??= r.photo;
  }

  void dispose() {
    for (final c in [
      name,
      nick,
      birthYear,
      deathYear,
      place,
      job,
      note,
      ...phones,
      ...emails,
      ...social.values,
    ]) {
      c.dispose();
    }
  }
}
