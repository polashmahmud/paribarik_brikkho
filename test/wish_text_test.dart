import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/kinship.dart';
import 'package:paribarik_brikkho/util/occasion_wish.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final grandpa = Relative(id: 'gf', name: 'করিম', birth: '1930-03-01');
  final dad = Relative(
    id: 'f',
    name: 'রহিম',
    fatherId: 'gf',
    birth: '1960-01-10',
  );
  final mom = Relative(
    id: 'm',
    name: 'রহিমা',
    gender: 'f',
    birth: '1965-05-05',
  );
  final me = Relative(
    id: 'me',
    name: 'পলাশ',
    fatherId: 'f',
    motherId: 'm',
    birth: '1990-12-23',
    spouses: [const RelativeSpouse('w')],
  );
  final wife = Relative(
    id: 'w',
    name: 'নীলা',
    gender: 'f',
    birth: '1993-02-02',
    spouses: [const RelativeSpouse('me')],
  );
  final bro = Relative(
    id: 'b',
    name: 'আসিফ',
    fatherId: 'f',
    motherId: 'm',
    birth: '1985-07-07',
  );
  final sis = Relative(
    id: 'z',
    name: 'মিতু',
    gender: 'f',
    fatherId: 'f',
    motherId: 'm',
    birth: '1996-07-07',
  );
  final son = Relative(
    id: 's',
    name: 'রাফি',
    fatherId: 'me',
    birth: '2018-01-01',
  );
  final g = FamilyGraph([grandpa, dad, mom, me, wife, bro, sis, son]);
  final kin = Kinship(g, 'me');

  test('tone follows the kinship from the viewer', () {
    expect(wishToneFor(dad, kin), WishTone.parent);
    expect(wishToneFor(mom, kin), WishTone.parent);
    expect(wishToneFor(grandpa, kin), WishTone.grandparent);
    expect(wishToneFor(wife, kin), WishTone.spouse);
    expect(wishToneFor(son, kin), WishTone.child);
    expect(wishToneFor(bro, kin), WishTone.elderSibling);
    expect(wishToneFor(sis, kin), WishTone.youngerSibling);
    expect(wishToneFor(dad, null), WishTone.peer);
  });

  test('respectful tones address with আপনি', () {
    expect(wishIsRespectful(WishTone.parent), isTrue);
    expect(wishIsRespectful(WishTone.spouse), isFalse);
    final t = wishTemplate(
      FamilyOccasion(
        person: mom,
        birthday: true,
        days: 1,
        count: 61,
        date: '2026-05-05',
      ),
      WishTone.parent,
      'মা',
      'আপনার ছেলে পলাশ',
      0,
    );
    expect(t.title, 'শুভ জন্মদিন, মা');
    expect(t.message, contains('আপনার'));
    expect(t.signature, '— আপনার ছেলে পলাশ');
  });

  test('elder sibling is addressed without the age word', () {
    final t = wishTemplate(
      FamilyOccasion(
        person: bro,
        birthday: true,
        days: 0,
        count: 41,
        date: '2026-07-07',
      ),
      WishTone.elderSibling,
      'বড় ভাই',
      '',
      0,
    );
    expect(t.title, 'শুভ জন্মদিন, ভাই');
    expect(t.signature, '');
  });

  test('every variant cycles and death anniversaries ask for dua', () {
    final dead = Relative(
      id: 'x',
      name: 'জমিলা',
      gender: 'f',
      dead: true,
      death: '2020-12-25',
    );
    final o = FamilyOccasion(
      person: dead,
      birthday: false,
      days: 3,
      count: 6,
      date: '2026-12-25',
    );
    final n = wishTemplateCount(false, WishTone.peer);
    expect(n, greaterThan(1));
    final seen = {
      for (var i = 0; i < n; i++)
        wishTemplate(o, WishTone.peer, 'দাদি', '', i).message,
    };
    expect(seen.length, n);
    final first = wishTemplate(o, WishTone.peer, 'দাদি', '', 0);
    expect(first.title, '৬ষ্ঠ মৃত্যুবার্ষিকী');
    expect(first.message, contains('মরহুমা জমিলার'));
    expect(first.message, contains('দোয়া'));
    for (final t in WishTone.values) {
      expect(wishTemplateCount(true, t), greaterThan(1), reason: '$t');
    }
  });
}
