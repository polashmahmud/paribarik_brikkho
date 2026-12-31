import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/tree_edit.dart';
import 'package:paribarik_brikkho/util/kinship.dart';
import 'package:flutter_test/flutter_test.dart';

Relative _p(
  String id,
  String name,
  String g, [
  String? father,
  String? mother,
  String? birth,
  int? birthYear,
]) => Relative(
  id: id,
  name: name,
  gender: g,
  fatherId: father,
  motherId: mother,
  birth: birth,
  birthYear: birthYear,
);

/// The prototype's sample family (prototype/js/family-tree.js), trimmed.
List<Relative> _family() {
  final people = [
    _p('dd', 'আব্দুল মজিদ', 'm', null, null, null, 1920),
    _p('ddi', 'জোবেদা খাতুন', 'f', null, null, null, 1928),
    _p('nn', 'ইউনুস আলী', 'm', null, null, null, 1925),
    _p('nni', 'আমেনা বেগম', 'f', null, null, null, 1935),
    _p('f', 'আব্দুল করিম', 'm', 'dd', 'ddi', '1950-02-10'),
    _p('m', 'রাবেয়া খাতুন', 'f', 'nn', 'nni', '1957-12-03'),
    _p('fb', 'আব্দুর রহিম', 'm', 'dd', 'ddi', '1953-06-15'),
    _p('fbw', 'নাজমা বেগম', 'f', null, null, null, 1960),
    _p('fbs', 'রাশেদুল ইসলাম', 'm', 'fb', 'fbw', '1983-12-09'),
    _p('fz', 'হালিমা বেগম', 'f', 'dd', 'ddi', '1960-03-21'),
    _p('mb', 'আনোয়ার হোসেন', 'm', 'nn', 'nni', '1962-12-11'),
    _p('mbd', 'নুসরাত জাহান', 'f', 'mb', null, '1995-07-07'),
    _p('mz', 'রোকেয়া বেগম', 'f', 'nn', 'nni', '1965-01-25'),
    _p('mzh', 'মোস্তফা কামাল', 'm', null, null, null, 1960),
    _p('b1', 'জামাল উদ্দিন', 'm', 'f', 'm', '1978-04-02'),
    _p('b1w', 'শাহনাজ পারভীন', 'f', null, null, null, 1982),
    _p('b1s', 'তানভীর আহমেদ', 'm', 'b1', 'b1w', '2004-12-08'),
    _p('z1', 'সালমা আক্তার', 'f', 'f', 'm', '1980-09-15'),
    _p('z1h', 'মিজানুর রহমান', 'm', null, null, null, 1975),
    _p('z1s', 'সাকিব হাসান', 'm', 'z1h', 'z1', '2002-06-01'),
    _p('me', 'পলাশ মাহমুদ', 'm', 'f', 'm', '1988-05-14'),
    _p('b3', 'শাকিল আহমেদ', 'm', 'f', 'm', '1993-12-24'),
    _p('b3w', 'মারিয়া', 'f', null, null, null, 1996),
    _p('w', 'নাসরিন আক্তার', 'f', 'wf', 'wm', '1992-12-18'),
    _p('c1', 'রাফি মাহমুদ', 'm', 'me', 'w', '2016-12-05'),
    _p('c2', 'রাইসা মাহমুদ', 'f', 'me', 'w', '2020-03-09'),
    _p('wf', 'আব্দুস সালাম', 'm', null, null, '1960-08-08'),
    _p('wm', 'মমতাজ বেগম', 'f', null, null, '1966-12-10'),
    _p('wb', 'নাঈম হাসান', 'm', 'wf', 'wm', '1989-11-02'),
    _p('wbw', 'সুমাইয়া আক্তার', 'f', null, null, null, 1993),
    _p('wz', 'নাদিয়া আক্তার', 'f', 'wf', 'wm', '1996-04-04'),
    _p('wzh', 'তারেক রহমান', 'm', null, null, null, 1991),
  ];
  final ed = TreeEditor(people);
  for (final (h, w) in [
    ('dd', 'ddi'),
    ('nn', 'nni'),
    ('f', 'm'),
    ('fb', 'fbw'),
    ('mzh', 'mz'),
    ('b1', 'b1w'),
    ('z1h', 'z1'),
    ('b3', 'b3w'),
    ('me', 'w'),
    ('wf', 'wm'),
    ('wb', 'wbw'),
    ('wzh', 'wz'),
  ]) {
    ed.addMarriage(h, w);
  }
  return ed.people.values.toList();
}

void main() {
  final people = _family();
  final g = FamilyGraph(people);

  test('derived relations', () {
    expect(g.siblingsOf('me').map((p) => p.id), ['b1', 'z1', 'b3']);
    expect(g.childrenOf('me').map((p) => p.id), ['c1', 'c2']);
    expect(g.spousesOf('w').single.id, 'me');
    expect(g.ancestorsOf('c1'), containsAll(['me', 'f', 'dd', 'nni', 'wf']));
  });

  test('kinship words from পলাশ', () {
    final k = Kinship(g, 'me');
    final expected = {
      'dd': 'দাদা',
      'nni': 'নানী',
      'f': 'বাবা',
      'fb': 'চাচা',
      'fbw': 'চাচী',
      'fbs': 'চাচাতো ভাই',
      'fz': 'ফুফু',
      'mb': 'মামা',
      'mbd': 'মামাতো বোন',
      'mz': 'খালা',
      'mzh': 'খালু',
      'b1': 'বড় ভাই',
      'b3': 'ছোট ভাই',
      'z1': 'বড় বোন',
      'b1w': 'ভাবী',
      'b3w': 'ছোট ভাইয়ের বউ',
      'b1s': 'ভাতিজা',
      'z1h': 'দুলাভাই',
      'z1s': 'ভাগ্নে',
      'me': 'আপনি',
      'w': 'স্ত্রী',
      'c1': 'ছেলে',
      'c2': 'মেয়ে',
      'wf': 'শ্বশুর',
      'wm': 'শাশুড়ি',
      'wb': 'শালা',
      'wbw': 'শালাজ',
      'wz': 'শালী',
      'wzh': 'ভায়রা ভাই',
    };
    expected.forEach((id, word) => expect(k.short(id), word, reason: id));
    expect(k.long('fb'), 'আপনার চাচা');
    expect(k.explain('fbw'), 'বাবার ভাইয়ের স্ত্রী');
    expect(k.side('fb'), KinSide.father);
    expect(k.side('mz'), KinSide.mother);
    expect(k.side('b1w'), KinSide.sib);
    expect(k.side('wb'), KinSide.inlaw);
    expect(k.side('c1'), KinSide.own);
    expect(k.generation('dd'), 2);
    expect(k.generation('c1'), -1);
  });

  test('kinship words from নাসরিন and রাফি', () {
    final w = Kinship(g, 'w');
    expect(w.short('f'), 'শ্বশুর');
    expect(w.short('dd'), 'দাদা শ্বশুর');
    expect(w.short('fbw'), 'চাচী শাশুড়ি');
    expect(w.short('b1'), 'ভাসুর');
    expect(w.short('b3'), 'দেবর');
    expect(w.short('z1'), 'ননদ');
    expect(w.short('b1w'), 'জা');
    expect(w.short('z1h'), 'ননদাই');
    expect(w.short('wb'), 'বড় ভাই');
    expect(w.short('wz'), 'ছোট বোন');

    final r = Kinship(g, 'c1');
    expect(r.short('f'), 'দাদা');
    expect(r.short('dd'), 'পরদাদা');
    expect(r.short('b1'), 'চাচা');
    expect(r.short('z1'), 'ফুফু');
    expect(r.short('wb'), 'মামা');
    expect(r.short('wz'), 'খালা');
    expect(r.short('b1s'), 'চাচাতো ভাই');
    expect(r.short('c2'), 'ছোট বোন');
    // Not in the table: spelled out with the genitive.
    expect(r.short('fb'), 'দাদার ছোট ভাই');
  });

  test('genitive', () {
    expect(bnGenitive('মা'), 'মায়ের');
    expect(bnGenitive('ভাই'), 'ভাইয়ের');
    expect(bnGenitive('বোন'), 'বোনের');
    expect(bnGenitive('বাবা'), 'বাবার');
    expect(bnGenitive('পলাশ'), 'পলাশের');
    expect(bnGenitive('স্ত্রী'), 'স্ত্রীর');
  });

  test('life lines', () {
    final f = g['f']!..dead = true;
    f.death = '2019-08-22';
    expect(ageOf(f, '2026-11-30'), 69);
    expect(lifeLine(f, '2026-11-30'), '১৯৫০ – ২০১৯');
    expect(lifeLine(g['me']!, '2026-11-30'), '৩৮ বছর');
    expect(nextOn('12-03', '2026-11-30').days, 3);
    expect(nextOn('05-14', '2026-11-30').year, 2027);
    expect(bnOrdinal(7), '৭ম');
    expect(bnOrdinal(12), '১২তম');
  });

  group('TreeEditor', () {
    test('brother of someone with no parents makes placeholder parents', () {
      final ed = TreeEditor(people);
      final robin = Relative(id: 'robin', name: 'রবিন', gender: 'm');
      ed.add(robin);
      expect(ed.wire(RelKind.brother, 'wbw', 'robin'), isNull);
      final placeholders = ed.people.values.where((p) => p.placeholder);
      expect(placeholders.length, 2);
      final k = Kinship(ed.graph, 'me');
      expect(k.short('robin'), 'শালাজের ভাই');
      final c = ed.changes;
      expect(c.put.map((p) => p.id), containsAll(['robin', 'wbw']));
      expect(c.remove, isEmpty);
    });

    test('naming a placeholder parent replaces it everywhere', () {
      final ed = TreeEditor(people);
      ed.add(Relative(id: 'x', name: 'এক্স', gender: 'm'));
      ed.wire(RelKind.brother, 'wbw', 'x');
      final ph = ed['wbw']!.fatherId!;
      ed.add(Relative(id: 'real', name: 'আসল বাবা', gender: 'm'));
      expect(ed.wire(RelKind.father, 'wbw', 'real'), isNull);
      expect(ed[ph], isNull);
      expect(ed['x']!.fatherId, 'real');
      expect(ed.graph.married('real', ed['wbw']!.motherId!), isTrue);
    });

    test('a new father joins full siblings and marries the mother', () {
      final ed = TreeEditor([
        _p('m1', 'মা', 'f'),
        _p('a', 'এ', 'm', null, 'm1'),
        _p('b', 'বি', 'f', null, 'm1'),
      ]);
      ed.add(Relative(id: 'f1', name: 'বাবা', gender: 'm'));
      expect(ed.wire(RelKind.father, 'a', 'f1'), isNull);
      expect(ed['b']!.fatherId, 'f1');
      expect(ed.graph.married('f1', 'm1'), isTrue);
    });

    test('rejects impossible links', () {
      final ed = TreeEditor(people);
      expect(ed.wire(RelKind.father, 'me', 'c1'), contains('বংশধর'));
      expect(ed.wire(RelKind.son, 'me', 'f'), contains('পূর্বপুরুষ'));
      expect(ed.wire(RelKind.spouse, 'me', 'b1'), contains('বিপরীত'));
      expect(ed.wire(RelKind.father, 'me', 'fb'), contains('আগে থেকেই'));
    });

    test('child gets the chosen other parent', () {
      final ed = TreeEditor(people);
      ed.add(Relative(id: 'c3', name: 'নতুন', gender: 'm'));
      expect(ed.wire(RelKind.son, 'me', 'c3', otherParent: 'w'), isNull);
      expect(ed['c3']!.fatherId, 'me');
      expect(ed['c3']!.motherId, 'w');
    });

    test('deleting a parent keeps them as a placeholder', () {
      final ed = TreeEditor(people);
      expect(ed.delete('b1'), isTrue);
      expect(ed['b1']!.placeholder, isTrue);
      expect(ed['b1s']!.fatherId, 'b1');
      expect(ed.delete('wzh'), isFalse);
      expect(ed['wzh'], isNull);
      expect(ed['wz']!.spouses.any((s) => s.id == 'wzh'), isFalse);
      expect(ed.changes.remove, ['wzh']);
    });

    group('changing a parent while editing', () {
      late TreeEditor ed;
      setUp(() {
        ed = TreeEditor(people)
          ..add(Relative(id: 'm2', name: 'দ্বিতীয় স্ত্রী', gender: 'f'))
          ..addMarriage('f', 'm2');
      });

      test('another mother makes a half brother, and back again', () {
        expect(
          TreeEditor.parentChoices(
            ed.graph,
            'b3',
            mother: true,
          ).map((x) => x.id),
          ['m', 'm2'],
        );
        expect(ed.setParent('b3', 'm2', mother: true), isNull);
        expect(ed.graph.isHalfSibling('me', 'b3'), isTrue);
        expect(Kinship(ed.graph, 'me').short('b3'), contains('সৎ'));
        expect(ed.changes.put.map((x) => x.id), contains('b3'));
        expect(ed.setParent('b3', 'm', mother: true), isNull);
        expect(ed.graph.isHalfSibling('me', 'b3'), isFalse);
      });

      test('no father known, nobody to choose from', () {
        expect(TreeEditor.parentChoices(ed.graph, 'dd', mother: true), isEmpty);
        expect(ed.setParent('mbd', null, mother: false), isNotNull);
      });

      test('an unnamed mother gives way, and goes when nobody needs her', () {
        ed.add(Relative(id: 'ph', gender: 'f', placeholder: true));
        ed['b3']!.motherId = 'ph';
        expect(ed.setParent('b3', null, mother: true), isNull);
        expect(ed['b3']!.motherId, 'ph');
        expect(ed.setParent('b3', 'm2', mother: true), isNull);
        expect(ed['ph'], isNull);
      });

      test('a descendant cannot become the mother', () {
        expect(ed.setParent('me', 'c2', mother: true), isNotNull);
        expect(ed['me']!.motherId, 'm');
      });
    });
  });
}
