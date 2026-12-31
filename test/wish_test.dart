import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paribarik_brikkho/data/store.dart';
import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/family_days.dart';
import 'package:paribarik_brikkho/util/kinship.dart';
import 'package:paribarik_brikkho/widgets/wish_card.dart';

import 'support/driver.dart';

void main() {
  setUpAll(loadFonts);

  final people = [
    Relative(id: 'w', name: 'নীলা', gender: 'f', birth: '1993-12-22'),
    Relative(id: 'm', name: 'রহিমা', gender: 'f', birth: '1965-12-25'),
    Relative(id: 'iti', name: 'ইতি', gender: 'f', birthDay: '12-24'),
    Relative(id: 'gf', name: 'করিম', dead: true, death: '2019-12-27'),
    Relative(id: 'new', name: 'জব্বার', dead: true, death: '2026-12-30'),
  ];
  final graph = FamilyGraph(people);

  test('days come in order, without an age when the year is unknown', () {
    final births = birthdays(graph, '2026-12-22');
    expect(births.map((o) => o.person.id), ['w', 'iti', 'm']);
    expect(births.map((o) => o.days), [0, 2, 3]);
    expect(births.map((o) => o.count), [33, 0, 61]);
    final deaths = anniversaries(graph, '2026-12-22');
    expect(deaths.single.count, 7);
  });

  test('reminders skip what has passed and what is switched off', () {
    List<PlannedReminder> plan(Set<Remind> on) => familyReminders(
      graph: graph,
      kin: null,
      on: on,
      now: DateTime(2026, 12, 22, 10),
    );
    final all = plan(Remind.values.toSet());
    expect(all.first.at, DateTime(2026, 12, 23, 9));
    expect(all.first.title, contains('আগামীকাল ইতির'));
    expect(all.every((r) => r.at.isAfter(DateTime(2026, 12, 22, 10))), isTrue);
    expect(
      plan({Remind.death}).map((r) => r.at),
      contains(DateTime(2026, 12, 27, 7)),
    );
    expect(plan({}), isEmpty);
  });

  appTest('a card in every shape, in one’s own words', (d) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 22, 10)), () async {
      await d.family(also: people.first.copy());
      await d.tap('tab_2');
      await d.reach(key('day_gf'));
      await d.tap('wish_w');
      expect(find.text('২২ ডিসেম্বর · ৩৩ বছরে পা'), findsWidgets);
      await d.tap(
        find.descendant(of: key('wish_dates'), matching: find.byType(Switch)),
      );
      expect(find.text('২২ ডিসেম্বর · ৩৩ বছরে পা'), findsNothing);
      await d.tap('look_2');
      await d.tap('picture_1');
      await d.tap('wish_another');

      final card = find.byType(WishCard).first;
      await d.reach(key('wish_cards'));
      final short = d.t.getSize(card).height;
      await d.tap('wish_write');
      await d.type('wish_title', 'শুভ জন্মদিন, প্রিয়তমা');
      await d.type(
        'wish_message',
        List.filled(12, 'অনেক অনেক দোয়া আর ভালোবাসা রইল।').join(' '),
      );
      await d.reach(key('wish_cards'));
      expect(find.text('শুভ জন্মদিন, প্রিয়তমা'), findsWidgets);
      expect(d.t.getSize(card).height, greaterThan(short));
      for (final shape in ['post', 'story', 'frame', 'letter']) {
        await d.tap('shape_$shape');
        expect(d.t.takeException(), isNull, reason: shape);
      }
    });
  });

  appTest('a remembrance card', (d) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 22, 10)), () async {
      await d.family();
      await d.tap('tab_2');
      await d.tap('wish_gf');
      expect(find.textContaining('মৃত্যুবার্ষিকী'), findsWidgets);
      for (final shape in ['post', 'story', 'frame']) {
        await d.tap('shape_$shape');
        expect(d.t.takeException(), isNull, reason: shape);
      }
    });
  });
}
