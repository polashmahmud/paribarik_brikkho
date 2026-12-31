import 'package:flutter_test/flutter_test.dart';
import 'package:paribarik_brikkho/data/store.dart';

import 'support/driver.dart';

void main() {
  setUpAll(loadFonts);

  appTest('a family from oneself outwards', (d) async {
    await d.signUp();
    expect(key('tab_0'), findsNothing);
    await d.tap('start');
    expect(find.text('আপনার নাম লিখুন'), findsOneWidget);
    await d.type('start_name', 'পলাশ মাহমুদ');
    await d.tap('start');
    expect(find.text('পুরুষ না নারী, বেছে নিন'), findsOneWidget);
    await d.tap('seg_m');
    await d.tap('start');
    expect(d.store.me!.name, 'পলাশ মাহমুদ');
    expect(key('tab_0'), findsOneWidget);

    Future<void> add(String rel, String name) async {
      await d.tap('add_$rel');
      await d.tap('who_new');
      await d.type('f_name', name);
      await d.tap('next');
      await d.tap('next');
      await d.tap('save');
    }

    await add('father', 'মোহাম্মদ আব্দুল করিম চৌধুরী');
    await add('mother', 'রাবেয়া খাতুন');
    await add('sister', 'মিতু');
    await add('spouse', 'নীলা');
    await add('son', 'রাফি');
    final kin = d.store.kin!;
    expect(
      [
        for (final n in [
          'মোহাম্মদ আব্দুল করিম চৌধুরী',
          'রাবেয়া খাতুন',
          'মিতু',
          'নীলা',
          'রাফি',
        ])
          kin.short(d.named(n).id),
      ],
      ['বাবা', 'মা', 'বোন', 'স্ত্রী', 'ছেলে'],
    );
    expect(d.named('রাফি').motherId, d.named('নীলা').id);

    // Everything typed goes with the person, and a bad number is caught.
    final father = d.named('মোহাম্মদ আব্দুল করিম চৌধুরী').id;
    await d.tap('card_$father');
    await d.tap('middle');
    await d.tap('edit');
    await d.type('f_nick', 'করিম');
    await d.tap('next');
    await d.tap('seg_Known.year');
    await d.type('f_birth_year', '১৯৫০');
    await d.tap('next');
    await d.type('f_phone_0', '০১৭১১২৩৪৫৬৭');
    await d.type('f_email_0', 'নয়');
    await d.tap('save');
    expect(find.textContaining('ইমেইল'), findsWidgets);
    await d.type('f_email_0', 'karim@example.com');
    await d.type('f_place', 'বগুড়া');
    await d.tap('save');
    final p = d.store.graph[father]!;
    expect((p.nick, p.birthYear, p.place), ('করিম', 1950, 'বগুড়া'));
    expect(p.phones, ['০১৭১১২৩৪৫৬৭']);
    await d.t.runAsync(d.store.sync);
    await d.settle();
    expect(d.store.pending, 0);
    expect(d.server.rows.length, d.store.graph.all.length);
  });

  appTest('a brother before the parents are known', (d) async {
    await d.begin();
    await d.tap('add_brother');
    await d.tap('who_new');
    await d.type('f_name', 'শাকিল');
    await d.tap('next');
    await d.tap('next');
    await d.tap('save');
    expect(d.store.graph.siblingsOf(d.store.me!.id).single.name, 'শাকিল');
    // The unknown father is given a name in place.
    final father = d.store.me!.fatherId!;
    await d.tap('card_$father');
    await d.type('f_name', 'করিম');
    await d.tap('save_now');
    expect(d.store.graph[father]!.name, 'করিম');
    expect(d.store.graph.real, hasLength(3));
  });

  appTest('moving about, other eyes, and who the mother is', (d) async {
    await d.family();
    await d.tap('card_f');
    await d.tap('card_fb');
    expect(find.text('আমার কাছে'), findsOneWidget);
    await d.tap('back');
    expect(key('card_fb'), findsOneWidget);
    await d.tap('home');
    await d.tap('eyes');
    await d.type('people_q', 'রহিম');
    await d.tap('pick_fb');
    expect(find.textContaining('আব্দুর রহিমের চোখে'), findsOneWidget);
    await d.tap(find.text('নিজের চোখে'));

    await d.tap('find');
    await d.tap('pick_b');
    await d.tap('middle');
    await d.tap('edit');
    await d.tap('parent_m2');
    expect(find.textContaining('সৎ'), findsWidgets);
    await d.tap('save_now');
    expect(d.store.graph['b']!.motherId, 'm2');
    await d.tap(find.text('ফিরিয়ে আনুন'));
    expect(d.store.graph['b']!.motherId, 'm');

    await d.tap('delete');
    await d.tap(find.text('মুছে ফেলুন').last);
    expect(d.store.graph['b'], isNull);
    await d.tap(find.text('ফিরিয়ে আনুন'));
    expect(d.store.graph['b']!.fatherId, 'f');
  });

  appTest('the list, the settings and the guide', (d) async {
    await d.family();
    await d.tap('tab_1');
    await d.type('search', 'চাচা');
    expect(key('open_fb'), findsOneWidget);
    expect(key('open_b'), findsNothing);
    await d.type('search', '');
    await d.tap('side_dead');
    expect(key('open_gf'), findsOneWidget);
    expect(key('open_me'), findsNothing);
    await d.tap('open_gf');
    await d.tap('to_tree');
    expect(key('middle'), findsOneWidget);
    await d.tap('tab_3');
    await d.tap('guide');
    await d.reach(find.text('বাবা বা মা বদলানো'));
    await d.back();
    await d.tap('self');
    await d.tap('pick_f');
    expect(d.store.me!.id, 'f');

    await d.tap('reset');
    await d.tap('reset_no');
    d.server.offline = true;
    await d.tap('reset');
    await d.tap('reset_yes');
    expect(find.textContaining('ইন্টারনেট'), findsWidgets);
    d.server.offline = false;
    await d.tap('reset_yes');
    expect(d.store.stage, Stage.start);
    expect(key('start_name'), findsOneWidget);
  });
}
