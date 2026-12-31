import '../data/store.dart' show Remind;
import '../models.dart';
import 'fmt.dart';
import 'kinship.dart';
import 'occasion_wish.dart';

/// Everyone alive whose birthday is known, the next one first.
List<FamilyOccasion> birthdays(FamilyGraph graph, String today) {
  final out = <FamilyOccasion>[];
  for (final p in graph.real) {
    if (p.dead || p.birthMd == null) continue;
    final next = nextOn(p.birthMd!, today);
    out.add(
      FamilyOccasion(
        person: p,
        birthday: true,
        days: next.days,
        count: p.turnsIn(next.year) ?? 0,
        date: next.date,
      ),
    );
  }
  return out..sort((a, b) => a.days.compareTo(b.days));
}

/// Every death anniversary whose day is known, the next one first.
List<FamilyOccasion> anniversaries(FamilyGraph graph, String today) {
  final out = <FamilyOccasion>[];
  for (final p in graph.real) {
    if (!p.dead || p.death == null) continue;
    final next = nextOn(p.death!.substring(5), today);
    final nth = next.year - int.parse(p.death!.substring(0, 4));
    // The day itself is not an anniversary.
    if (nth < 1) continue;
    out.add(
      FamilyOccasion(
        person: p,
        birthday: false,
        days: next.days,
        count: nth,
        date: next.date,
      ),
    );
  }
  return out..sort((a, b) => a.days.compareTo(b.days));
}

/// One notification to be shown.
typedef PlannedReminder = ({DateTime at, String title, String body});

/// The most that can be lined up: an iPhone keeps 64.
const _most = 60;

/// The coming year's notifications, soonest first. [kin] is from the place of
/// whoever's phone this is, and null while that is not known.
List<PlannedReminder> familyReminders({
  required FamilyGraph graph,
  required Kinship? kin,
  required Set<Remind> on,
  required DateTime now,
}) {
  final out = <PlannedReminder>[];
  void add(DateTime day, int hour, String title, String body) {
    final at = DateTime(day.year, day.month, day.day, hour);
    if (at.isAfter(now)) out.add((at: at, title: title, body: body));
  }

  String who(Relative p) =>
      kin != null && kin.linked(p.id) ? kin.long(p.id) : '';

  final today = ymd(now);
  for (final o in birthdays(graph, today)) {
    final p = o.person;
    final day = DateTime.parse(o.date);
    if (p.id == kin?.viewer) {
      if (on.contains(Remind.birthday)) {
        add(day, 9, 'শুভ জন্মদিন, ${p.short}!', 'নতুন বছরটা ভালো কাটুক।');
      }
      continue;
    }
    if (on.contains(Remind.birthday)) {
      final turns = [
        if (who(p) case final w when w.isNotEmpty) w,
        if (o.count > 0) '${bn(o.count)} বছরে পা দিলেন',
      ].join(' ');
      add(
        day,
        9,
        'আজ ${bnGenitive(p.short)} জন্মদিন',
        '${turns.isEmpty ? '' : '$turns। '}একটা ফোন করে শুভেচ্ছা জানান।',
      );
    }
    if (on.contains(Remind.dayBefore)) {
      add(
        DateTime(day.year, day.month, day.day - 1),
        9,
        'আগামীকাল ${bnGenitive(p.short)} জন্মদিন',
        [
          if (who(p) case final w when w.isNotEmpty) '$w।',
          'শুভেচ্ছা বা উপহারের প্রস্তুতি নিয়ে রাখুন।',
        ].join(' '),
      );
    }
  }
  if (on.contains(Remind.death)) {
    for (final o in anniversaries(graph, today)) {
      final p = o.person;
      add(
        DateTime.parse(o.date),
        7,
        'আজ ${honorOf(p)}${bnGenitive(p.name)} ${bnOrdinal(o.count)} মৃত্যুবার্ষিকী',
        [
          if (who(p) case final w when w.isNotEmpty) '$w।',
          'তাঁর জন্য দোয়া করুন।',
        ].join(' '),
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(_most).toList();
}

/// What a wish card for [person] starts from: how to speak to them, what
/// they are to [me], and the closing line from their side ("আপনার ছেলে
/// পলাশ").
({WishTone tone, String relation, String signer}) wishContext(
  FamilyGraph graph,
  Relative? me,
  Relative person,
) {
  final kin = me == null ? null : Kinship(graph, me.id);
  final tone = wishToneFor(person, kin);
  if (me == null || me.id == person.id) {
    return (tone: tone, relation: '', signer: '');
  }
  final relation = kin!.linked(person.id) ? kin.short(person.id) : '';
  if (person.dead) return (tone: tone, relation: relation, signer: me.short);
  final back = Kinship(graph, person.id);
  final your = wishIsRespectful(tone) ? 'আপনার' : 'তোমার';
  return (
    tone: tone,
    relation: relation,
    signer: back.linked(me.id)
        ? '$your ${back.short(me.id)} ${me.short}'
        : me.short,
  );
}
