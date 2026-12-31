// Kinship words, worked out and never stored.
//
// Only father, mother and spouse are kept on a [Relative]. Siblings and
// children come from shared parents, and every word is worked out for one
// viewer: a search from them over F/M/S/D/B/Z/H/W steps gives a path, and the
// path is looked up ("FB" → চাচা, "WBW" → শালাজ). A path not in the table is
// spelled out in the longest pieces that are ("FFB" → দাদার ছোট ভাই).

import '../models.dart';
import 'fmt.dart' show bn, ymd;

// ── Graph ──────────────────────────────────────────────────────────────────

/// Read-only view over a family's relatives with the derived relations.
class FamilyGraph {
  final Map<String, Relative> byId;
  final Map<String, List<Relative>> _children = {};
  final Map<String, Set<String>> _spouses = {};
  final Map<String, Set<String>> _bonds = {};

  FamilyGraph(Iterable<Relative> people)
    : byId = {for (final p in people) p.id: p} {
    for (final p in byId.values) {
      for (final pid in [p.fatherId, p.motherId]) {
        if (pid != null && byId.containsKey(pid)) {
          (_children[pid] ??= []).add(p);
        }
      }
    }
    for (final l in _children.values) {
      l.sort(byBirth);
    }
    // From either side, so a link written on one of two people still counts.
    // A person's own list comes first.
    void link(Map<String, Set<String>> to, String a, String b) {
      if (a != b && byId.containsKey(a) && byId.containsKey(b)) {
        (to[a] ??= {}).add(b);
      }
    }

    for (final p in byId.values) {
      for (final s in p.spouses) {
        link(_spouses, p.id, s.id);
      }
      for (final b in p.bonds) {
        link(_bonds, p.id, b);
      }
    }
    for (final p in byId.values) {
      for (final s in p.spouses) {
        link(_spouses, s.id, p.id);
      }
      for (final b in p.bonds) {
        link(_bonds, b, p.id);
      }
    }
  }

  Relative? operator [](String? id) => id == null ? null : byId[id];
  Iterable<Relative> get all => byId.values;
  Iterable<Relative> get real => byId.values.where((p) => !p.placeholder);

  List<Relative> childrenOf(String id) => _children[id] ?? const [];

  List<Relative> spousesOf(String id) => [
    for (final s in _spouses[id] ?? const <String>{}) byId[s]!,
  ];

  int? marriageYear(String a, String b) {
    for (final s in byId[a]?.spouses ?? const <RelativeSpouse>[]) {
      if (s.id == b && s.year != null) return s.year;
    }
    for (final s in byId[b]?.spouses ?? const <RelativeSpouse>[]) {
      if (s.id == a && s.year != null) return s.year;
    }
    return null;
  }

  bool married(String a, String b) => spousesOf(a).any((s) => s.id == b);

  /// Everyone sharing at least one parent with [id], eldest first.
  List<Relative> siblingsOf(String id) {
    final p = byId[id];
    if (p == null) return const [];
    final out = <Relative>{};
    if (p.fatherId != null) out.addAll(childrenOf(p.fatherId!));
    if (p.motherId != null) out.addAll(childrenOf(p.motherId!));
    out.removeWhere((x) => x.id == id);
    return out.toList()..sort(byBirth);
  }

  /// ধর্ম ভাই-বোন, eldest first.
  List<Relative> bondsOf(String id) =>
      [for (final b in _bonds[id] ?? const <String>{}) byId[b]!]..sort(byBirth);

  /// Brother/sister by bond only — no shared parent.
  bool isBonded(String a, String b) =>
      bondsOf(a).any((x) => x.id == b) && !siblingsOf(a).any((x) => x.id == b);

  bool isHalfSibling(String a, String b) {
    final x = byId[a], y = byId[b];
    if (x == null || y == null) return false;
    return !(x.fatherId == y.fatherId && x.motherId == y.motherId);
  }

  Set<String> ancestorsOf(String id) {
    final acc = <String>{};
    void up(String i) {
      final p = byId[i];
      if (p == null) return;
      for (final q in [p.fatherId, p.motherId]) {
        if (q != null && byId.containsKey(q) && acc.add(q)) up(q);
      }
    }

    up(id);
    return acc;
  }

  Set<String> descendantsOf(String id) {
    final acc = <String>{};
    void down(String i) {
      for (final c in childrenOf(i)) {
        if (acc.add(c.id)) down(c.id);
      }
    }

    down(id);
    return acc;
  }

  /// Neighbours with the step letter that leads to them: parents first, then
  /// children, siblings and spouses — so blood paths win ties.
  List<(String, String)> edges(String id) {
    final p = byId[id];
    if (p == null) return const [];
    return [
      for (final q in [p.fatherId, p.motherId])
        if (q != null && byId.containsKey(q)) (q, byId[q]!.isMale ? 'F' : 'M'),
      for (final c in childrenOf(id)) (c.id, c.isMale ? 'S' : 'D'),
      for (final s in siblingsOf(id)) (s.id, s.isMale ? 'B' : 'Z'),
      // A ধর্ম ভাই-বোন is a brother/sister step too, so their wife is ভাবী
      // and their son ভাতিজা — after blood, so blood paths win.
      for (final s in bondsOf(id)) (s.id, s.isMale ? 'B' : 'Z'),
      for (final s in spousesOf(id)) (s.id, s.isMale ? 'H' : 'W'),
    ];
  }
}

// ── Life & dates ───────────────────────────────────────────────────────────

/// Sort key for "eldest first": the full date, else the year.
String? birthKey(Relative? p) =>
    p == null ? null : p.birth ?? (p.birthYear?.toString());

int byBirth(Relative a, Relative b) =>
    (birthKey(a) ?? '9999').compareTo(birthKey(b) ?? '9999');

int? birthYearOf(Relative p) =>
    p.birth != null ? int.tryParse(p.birth!.substring(0, 4)) : p.birthYear;

int? deathYearOf(Relative p) =>
    p.death != null ? int.tryParse(p.death!.substring(0, 4)) : p.deathYear;

/// Age today ([today] is `yyyy-MM-dd`), or the age at death.
int? ageOf(Relative p, String today) {
  final by = birthYearOf(p);
  if (by == null) return null;
  final end = p.dead
      ? p.death ?? (p.deathYear != null ? '${p.deathYear}-12-31' : null)
      : today;
  if (end == null) return null;
  var a = int.parse(end.substring(0, 4)) - by;
  if (p.birth != null &&
      end.substring(5).compareTo(p.birth!.substring(5)) < 0) {
    a -= 1;
  }
  return a;
}

String approxMark(Relative p) => p.approx ? '~' : '';

/// "৩৮ বছর", "১৯৫০ – ২০১৯", "বয়স জানা নেই".
String lifeLine(Relative p, String today) {
  if (p.placeholder) return 'নাম জানা নেই';
  if (p.dead) {
    final by = birthYearOf(p), dy = deathYearOf(p);
    return '${by != null ? approxMark(p) + bn(by) : '?'} – ${dy != null ? bn(dy) : '?'}';
  }
  final a = ageOf(p, today);
  return a == null ? 'বয়স জানা নেই' : '${approxMark(p)}${bn(a)} বছর';
}

/// "মরহুম " / "মরহুমা " before a deceased person's name.
String honorOf(Relative p) => p.dead ? (p.isMale ? 'মরহুম ' : 'মরহুমা ') : '';

String deadWord(Relative p) => p.isMale ? 'মরহুম' : 'মরহুমা';

/// The name, or "অজানা বাবা/মা" for a placeholder.
String relativeName(Relative p) =>
    p.placeholder ? 'অজানা ${p.isMale ? 'বাবা' : 'মা'}' : p.name;

/// The next time a `MM-dd` comes round on or after [today]. A birthday on
/// 29 February is kept on the 28th when there is no 29th.
({String date, int days, int year}) nextOn(String md, String today) {
  final now = DateTime.parse('${today}T00:00:00Z');
  final month = int.parse(md.substring(0, 2));
  final day = int.parse(md.substring(3, 5));
  DateTime on(int year) {
    final last = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, day > last ? last : day);
  }

  var d = on(now.year);
  if (d.isBefore(now)) d = on(now.year + 1);
  return (date: ymd(d), days: d.difference(now).inDays, year: d.year);
}

String dueLabel(int n) => n == 0
    ? 'আজ'
    : n == 1
    ? 'আগামীকাল'
    : '${bn(n)} দিন পর';

const _ord = {
  1: '১ম',
  2: '২য়',
  3: '৩য়',
  4: '৪র্থ',
  5: '৫ম',
  6: '৬ষ্ঠ',
  7: '৭ম',
  8: '৮ম',
  9: '৯ম',
  10: '১০ম',
};
String bnOrdinal(int n) => _ord[n] ?? '${bn(n)}তম';

const kBnMonths = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

/// "১৪ মে ১৯৮৮".
String bnFullDate(String s) =>
    '${bn(int.parse(s.substring(8, 10)))} ${kBnMonths[int.parse(s.substring(5, 7)) - 1]} ${bn(s.substring(0, 4))}';

/// "১৪ মে" for a `MM-dd`.
String bnDayMonth(String md) =>
    '${bn(int.parse(md.substring(3, 5)))} ${kBnMonths[int.parse(md.substring(0, 2)) - 1]}';

// ── Kinship words ──────────────────────────────────────────────────────────

/// Bengali genitive: মা → মায়ের, ভাই → ভাইয়ের, বোন → বোনের, বাবা → বাবার.
String bnGenitive(String w) {
  if (w == 'মা') return 'মায়ের';
  if (w.endsWith('ই')) return '$wয়ের';
  final last = w.isEmpty ? 0 : w.codeUnitAt(w.length - 1);
  // A dependent vowel sign (া ি ী ু ূ ৃ ে ৈ ো ৌ) takes a bare র.
  return last >= 0x09BE && last <= 0x09CC ? '$wর' : '$wের';
}

/// Which side of the family a person sits on, from the viewer's place.
enum KinSide { own, sib, father, mother, inlaw, other }

const kKinSideLabels = {
  KinSide.own: 'নিজের পরিবার',
  KinSide.sib: 'বাবা-মা ও ভাই-বোন',
  KinSide.father: 'বাবার দিক',
  KinSide.mother: 'মায়ের দিক',
  KinSide.inlaw: 'শ্বশুরবাড়ি',
  KinSide.other: 'অন্যান্য',
};

class KinPath {
  final String code;
  final List<String> nodes;
  const KinPath(this.code, this.nodes);
}

typedef _Term = String Function(Kinship k, List<String> n);

/// Kinship words seen from [viewer]'s place in [graph].
class Kinship {
  final FamilyGraph graph;
  final String viewer;
  final Map<String, KinPath> paths = {};

  Kinship(this.graph, this.viewer) {
    if (graph[viewer] == null) return;
    paths[viewer] = KinPath('', [viewer]);
    final q = [viewer];
    var i = 0;
    while (i < q.length) {
      final id = q[i++];
      final r = paths[id]!;
      for (final (nid, letter) in graph.edges(id)) {
        if (paths.containsKey(nid)) continue;
        paths[nid] = KinPath(r.code + letter, [...r.nodes, nid]);
        q.add(nid);
      }
    }
  }

  /// true = [a] is elder than [b], false = younger, null = can't tell.
  bool? older(String a, String b) {
    final x = birthKey(graph[a]), y = birthKey(graph[b]);
    if (x == null || y == null || x == y) return null;
    if ((x.length == 4 || y.length == 4) &&
        x.substring(0, 4) == y.substring(0, 4)) {
      return null;
    }
    return x.compareTo(y) < 0;
  }

  static String _byAge(bool? o, String elder, String younger, String plain) =>
      o == null ? plain : (o ? elder : younger);

  static final Map<String, Object> _terms = {
    'F': 'বাবা',
    'M': 'মা',
    'H': 'স্বামী',
    'W': 'স্ত্রী',
    'S': 'ছেলে',
    'D': 'মেয়ে',
    'B': (Kinship k, List<String> n) =>
        _byAge(k.older(n[1], n[0]), 'বড় ভাই', 'ছোট ভাই', 'ভাই'),
    'Z': (Kinship k, List<String> n) =>
        _byAge(k.older(n[1], n[0]), 'বড় বোন', 'ছোট বোন', 'বোন'),
    'FF': 'দাদা',
    'FM': 'দাদী',
    'MF': 'নানা',
    'MM': 'নানী',
    'FFF': 'পরদাদা',
    'FFM': 'পরদাদী',
    'MMF': 'পরনানা',
    'MMM': 'পরনানী',
    'FMF': 'পরদাদা',
    'FMM': 'পরদাদী',
    'MFF': 'পরনানা',
    'MFM': 'পরনানী',
    'FB': 'চাচা',
    'FBW': 'চাচী',
    'FZ': 'ফুফু',
    'FZH': 'ফুফা',
    'MB': 'মামা',
    'MBW': 'মামী',
    'MZ': 'খালা',
    'MZH': 'খালু',
    'FBS': 'চাচাতো ভাই',
    'FBD': 'চাচাতো বোন',
    'FZS': 'ফুফাতো ভাই',
    'FZD': 'ফুফাতো বোন',
    'MBS': 'মামাতো ভাই',
    'MBD': 'মামাতো বোন',
    'MZS': 'খালাতো ভাই',
    'MZD': 'খালাতো বোন',
    'BW': (Kinship k, List<String> n) =>
        k.older(n[1], n[0]) == false ? 'ছোট ভাইয়ের বউ' : 'ভাবী',
    'ZH': 'দুলাভাই',
    'BS': 'ভাতিজা',
    'BD': 'ভাতিজী',
    'ZS': 'ভাগ্নে',
    'ZD': 'ভাগ্নী',
    'SW': 'বৌমা',
    'DH': 'জামাই',
    'SS': 'নাতি',
    'SD': 'নাতনি',
    'DS': 'নাতি',
    'DD': 'নাতনি',
    'WF': 'শ্বশুর',
    'WM': 'শাশুড়ি',
    'HF': 'শ্বশুর',
    'HM': 'শাশুড়ি',
    'WB': 'শালা',
    'WZ': 'শালী',
    'WBW': 'শালাজ',
    'WZH': 'ভায়রা ভাই',
    'HB': (Kinship k, List<String> n) =>
        k.older(n[2], n[1]) == false ? 'দেবর' : 'ভাসুর',
    'HZ': 'ননদ',
    'HBW': 'জা',
    'HZH': 'ননদাই',
    'WFB': 'চাচা শ্বশুর',
    'WFZ': 'ফুফু শাশুড়ি',
    'WMB': 'মামা শ্বশুর',
    'WMZ': 'খালা শাশুড়ি',
    'HFB': 'চাচা শ্বশুর',
    'HFZ': 'ফুফু শাশুড়ি',
    'HMB': 'মামা শ্বশুর',
    'HMZ': 'খালা শাশুড়ি',
    'WFF': 'দাদা শ্বশুর',
    'WFM': 'দাদী শাশুড়ি',
    'WMF': 'নানা শ্বশুর',
    'WMM': 'নানী শাশুড়ি',
    'HFF': 'দাদা শ্বশুর',
    'HFM': 'দাদী শাশুড়ি',
    'HMF': 'নানা শ্বশুর',
    'HMM': 'নানী শাশুড়ি',
    'WFBW': 'চাচী শাশুড়ি',
    'WFZH': 'ফুফা শ্বশুর',
    'WMBW': 'মামী শাশুড়ি',
    'WMZH': 'খালু শ্বশুর',
    'HFBW': 'চাচী শাশুড়ি',
    'HFZH': 'ফুফা শ্বশুর',
    'HMBW': 'মামী শাশুড়ি',
    'HMZH': 'খালু শ্বশুর',
    'SWF': 'বেয়াই',
    'SWM': 'বেয়াইন',
    'DHF': 'বেয়াই',
    'DHM': 'বেয়াইন',
    'BWF': 'ভাবীর বাবা',
    'BWM': 'ভাবীর মা',
  };

  static const _base = {
    'F': 'বাবা',
    'M': 'মা',
    'H': 'স্বামী',
    'W': 'স্ত্রী',
    'S': 'ছেলে',
    'D': 'মেয়ে',
    'B': 'ভাই',
    'Z': 'বোন',
  };

  String _termAt(String code, List<String> nodes) {
    final t = _terms[code];
    return t is String ? t : (t as _Term)(this, nodes);
  }

  /// The word for a path code: longest known chunk first, chained with the
  /// genitive ("FFB" → দাদার ছোট ভাই).
  String phrase(String code, List<String> nodes) {
    final words = <String>[];
    var i = 0;
    while (i < code.length) {
      var len = (code.length - i).clamp(1, 4);
      while (len > 1 && !_terms.containsKey(code.substring(i, i + len))) {
        len--;
      }
      words.add(_termAt(code.substring(i, i + len), nodes.sublist(i)));
      i += len;
    }
    return [
      for (var w = 0; w < words.length - 1; w++) bnGenitive(words[w]),
      words.last,
    ].join(' ');
  }

  /// The word alone: "চাচা", "আপনি", "যোগসূত্র নেই".
  String short(String id) {
    if (id == viewer) return 'আপনি';
    final r = paths[id];
    if (r == null) return 'যোগসূত্র নেই';
    var t = phrase(r.code, r.nodes);
    if ((r.code == 'B' || r.code == 'Z') && graph.isBonded(id, viewer)) {
      return r.code == 'B' ? 'ধর্ম ভাই' : 'ধর্ম বোন';
    }
    if ((r.code == 'B' || r.code == 'Z') && graph.isHalfSibling(id, viewer)) {
      t = 'সৎ ${t.replaceFirst(RegExp(r'^(বড়|ছোট) '), '')}';
    }
    return t;
  }

  /// "আপনার চাচা".
  String long(String id) => id == viewer
      ? 'আপনি'
      : paths.containsKey(id)
      ? 'আপনার ${short(id)}'
      : 'আপনার সাথে যোগসূত্র নেই';

  /// The literal path: "বাবার ভাই" (empty for one step).
  String explain(String id) {
    final code = paths[id]?.code ?? '';
    if (code.length < 2) return '';
    final letters = code.split('');
    return [
      for (var i = 0; i < letters.length; i++)
        i < letters.length - 1
            ? bnGenitive(_base[letters[i]]!)
            : _base[letters[i]]!,
    ].join(' ');
  }

  bool linked(String id) => paths.containsKey(id);

  /// Generations above (+) or below (−) the viewer.
  int? generation(String id) {
    final r = paths[id];
    if (r == null) return null;
    var g = 0;
    for (final c in r.code.split('')) {
      if (c == 'F' || c == 'M') g++;
      if (c == 'S' || c == 'D') g--;
    }
    return g;
  }

  KinSide side(String id) {
    if (id == viewer) return KinSide.own;
    final c = paths[id]?.code;
    if (c == null || c.isEmpty) return KinSide.other;
    if ('SD'.contains(c[0]) || c == 'W' || c == 'H') return KinSide.own;
    if ('WH'.contains(c[0])) return KinSide.inlaw;
    if (c == 'F' || c == 'M' || 'BZ'.contains(c[0])) return KinSide.sib;
    return c[0] == 'F' ? KinSide.father : KinSide.mother;
  }
}
