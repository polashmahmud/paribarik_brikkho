import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/store.dart';
import '../nav.dart';
import '../platform.dart';
import '../services/contact.dart';
import '../services/reminder.dart';
import '../theme.dart';
import '../util/family_days.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/occasion_wish.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/sync_line.dart';
import 'home_shell.dart';
import 'wish_screen.dart';

/// Birthdays and death anniversaries coming up.
class DaysScreen extends StatelessWidget {
  const DaysScreen({super.key});

  static const _ahead = 45;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final look = TreeLook.of(context);
    final births = birthdays(look.graph, s.today);
    final deaths = anniversaries(look.graph, s.today);
    final soon = births.where((o) => o.days <= _ahead).toList();
    final today = [
      for (final o in [...births, ...deaths])
        if (o.days == 0) o.person.short,
    ];
    final unknown = look.graph.real
        .where((p) => !p.dead && p.birthMd == null)
        .length;
    return PageList(
      children: [
        const TabTitle(
          'জন্মদিন ও স্মরণ',
          'আসন্ন জন্মদিন আর মৃত্যুবার্ষিকী, খোঁজ নিতে ভুলবেন না।',
        ),
        const SyncLine(),
        if (today.isNotEmpty) ...[
          NoteBox(
            tone: Tone.ok,
            icon: LucideIcons.cake,
            title: 'আজ ${bnGenitive(today.join(', '))} দিন',
            detail: 'একটা ফোন করে খোঁজ নিন।',
          ),
          const SizedBox(height: 12),
        ],
        Figures([
          (bn(births.where((o) => o.days <= 7).length), 'এই সপ্তাহে জন্মদিন'),
          (bn(soon.length), '${bn(_ahead)} দিনের মধ্যে'),
          (
            bn(deaths.where((o) => o.days <= 30).length),
            '৩০ দিনে মৃত্যুবার্ষিকী',
          ),
        ]),
        SectionTitle('আসন্ন জন্মদিন', count: '${bn(soon.length)} জন'),
        if (soon.isEmpty)
          EmptyLine('সামনের ${bn(_ahead)} দিনে কোনো জন্মদিন নেই।'),
        for (final o in soon) _DayRow(o, look),
        if (unknown > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LedgerRow(
              leading: const IconTile(
                LucideIcons.calendarPlus,
                fg: AppColors.green,
              ),
              title: '${bn(unknown)} জনের জন্মদিন জানা নেই',
              detail: 'তালিকা থেকে খুলে যোগ করুন',
              trailing: rowArrow,
              onTap: context.read<TreeNav>().showList,
            ),
          ),
        SectionTitle('মৃত্যুবার্ষিকী', count: '${bn(deaths.length)} জন'),
        if (deaths.isEmpty)
          const EmptyLine(
            'মৃত্যুর পুরো তারিখ দিলে প্রতি বছর দিনটি এখানে দেখাবে।',
          ),
        for (final o in deaths) _DayRow(o, look),
        if (!kIsWeb) ...[
          const SectionTitle('মনে করিয়ে দিন'),
          for (final (r, title, detail) in const [
            (Remind.birthday, 'জন্মদিনের দিন', 'সকাল ৯টার দিকে'),
            (
              Remind.dayBefore,
              'জন্মদিনের আগের দিন',
              'উপহার বা শুভেচ্ছার প্রস্তুতির জন্য',
            ),
            (Remind.death, 'মৃত্যুবার্ষিকীতে দোয়া', 'ওই দিন সকাল ৭টার দিকে'),
          ])
            SwitchRow(
              title,
              key: ValueKey('remind_${r.name}'),
              detail: detail,
              on: s.reminds(r),
              onChanged: (v) => _remind(context, r, v),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Txt.sub('শুধু এই $deviceNameের জন্য।'),
          ),
        ],
      ],
    );
  }

  Future<void> _remind(BuildContext context, Remind r, bool on) async {
    final s = context.read<Store>();
    final messenger = ScaffoldMessenger.of(context);
    if (on && !await Reminder.askPermission()) {
      showToast(messenger, 'ফোনের সেটিং থেকে নোটিফিকেশনের অনুমতি দিন');
      return;
    }
    await s.setReminds(r, on);
  }
}

class _DayRow extends StatelessWidget {
  final FamilyOccasion o;
  final TreeLook look;

  const _DayRow(this.o, this.look);

  @override
  Widget build(BuildContext context) {
    final p = o.person;
    final day = bnDayMonth(o.date.substring(5));
    final what = !o.birthday
        ? '${bnOrdinal(o.count)} মৃত্যুবার্ষিকী'
        : o.count > 0
        ? '${bn(o.count)} বছরে পা দেবেন'
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PersonRow(
          p,
          key: ValueKey('day_${p.id}'),
          honor: true,
          detail: [
            look.rel(p.id),
            day,
            what,
          ].where((x) => x.isNotEmpty).join(' · '),
          onTap: () => openPerson(context, p.id),
          trailing: [
            Pill.tone(dueLabel(o.days), o.days <= 7 ? Tone.ok : Tone.warn),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 56, bottom: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppChip(
                o.birthday ? 'শুভেচ্ছা কার্ড' : 'স্মরণ কার্ড',
                key: ValueKey('wish_${p.id}'),
                icon: LucideIcons.image,
                onTap: () => openPage(context, WishScreen(o)),
              ),
              if (o.birthday && p.phones.isNotEmpty)
                AppChip(
                  'WhatsApp',
                  icon: LucideIcons.messageCircle,
                  onTap: () => openWhatsApp(
                    context,
                    p.social['whatsapp'] ?? p.phones.first,
                    text: 'শুভ জন্মদিন ${p.short}!',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
