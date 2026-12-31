import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/store.dart';
import '../models.dart';
import '../platform.dart';
import '../services/contact.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/social_links.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/social_badge.dart';

/// Everything known about one person.
class PersonScreen extends StatelessWidget {
  final String id;

  const PersonScreen(this.id, {super.key});

  Future<void> _delete(BuildContext context) async {
    final nav = Navigator.of(context);
    if (await deletePerson(context, id) && context.mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final look = TreeLook.of(context);
    final p = s.graph[id];
    if (p == null || p.placeholder) {
      // Deleted on another device while this was open.
      return const SubPage(
        title: 'তথ্য',
        children: [EmptyLine('এই মানুষটি আর বৃক্ষে নেই।')],
      );
    }
    final kin = look.kin;
    final path = kin?.explain(id) ?? '';
    final phone = p.phones.firstOrNull;
    final whatsapp = p.social['whatsapp'] ?? phone;
    return SubPage(
      title: 'তথ্য',
      action: s.canEdit
          ? IconTap(
              LucideIcons.pencil,
              key: const ValueKey('edit'),
              label: 'এডিট',
              color: AppColors.green,
              onTap: () => editPerson(context, id),
            )
          : null,
      children: [
        Center(child: PersonAvatar(p, size: 104)),
        const SizedBox(height: 14),
        Txt.b(
          '${honorOf(p)}${p.name}',
          size: AppText.display,
          align: TextAlign.center,
          height: 1.25,
        ),
        if (p.nick.isNotEmpty)
          Txt.sub(
            'ডাকনাম: ${p.nick}',
            size: AppText.label,
            align: TextAlign.center,
          ),
        if (kin != null) ...[
          const SizedBox(height: 10),
          Center(child: Pill.tone(kin.long(id), Tone.ok)),
        ],
        if (path.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Txt.sub(path, align: TextAlign.center),
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            if (!p.dead) ...[
              if (!isDesktop) ...[
                SideButton(
                  LucideIcons.phone,
                  'কল',
                  primary: phone != null,
                  onTap: phone == null ? null : () => call(context, phone),
                ),
                const SizedBox(width: 8),
              ],
              SideButton(
                LucideIcons.messageCircle,
                'WhatsApp',
                onTap: whatsapp == null
                    ? null
                    : () => openWhatsApp(context, whatsapp),
              ),
              const SizedBox(width: 8),
            ],
            SideButton(
              LucideIcons.treeDeciduous,
              'বৃক্ষে দেখুন',
              key: const ValueKey('to_tree'),
              onTap: () => focusOn(context, id),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ..._facts(context, p, look.today),
        ..._social(context, p),
        if (p.note.isNotEmpty) ...[
          const SectionTitle('নোট'),
          SelectableText(
            p.note,
            style: const TextStyle(
              fontSize: AppText.body,
              color: AppColors.ink2,
              height: 1.5,
            ),
          ),
        ],
        const SectionTitle('পরিবার'),
        ..._family(context, p, look),
        if (s.canEdit) ...[
          const SizedBox(height: 24),
          AppButton(
            '${bnGenitive(p.short)} আত্মীয় যোগ করুন',
            key: const ValueKey('add_relative'),
            icon: LucideIcons.userPlus,
            onTap: () => addRelative(context, id),
          ),
          if (id != s.me?.id) ...[
            const SizedBox(height: 8),
            AppButton(
              'মুছে ফেলুন',
              key: const ValueKey('delete'),
              kind: ButtonKind.danger,
              onTap: () => _delete(context),
            ),
          ],
        ],
      ],
    );
  }

  List<Widget> _facts(BuildContext context, Relative p, String today) {
    final age = ageOf(p, today);
    final birth = switch (p) {
      Relative(:final birth?) => bnFullDate(birth),
      Relative(:final birthYear?) =>
        '${p.approx ? 'আনুমানিক ' : ''}${bn(birthYear)} সাল',
      Relative(:final birthDay?) => bnDayMonth(birthDay),
      _ => 'জানা নেই',
    };
    final death = switch (p) {
      Relative(:final death?) => bnFullDate(death),
      Relative(:final deathYear?) => '${bn(deathYear)} সাল',
      _ => 'তারিখ জানা নেই',
    };
    return [
      Fact('জন্ম', birth),
      if (age != null)
        Fact(
          p.dead ? 'বয়স হয়েছিল' : 'বয়স',
          '${p.approx ? 'আনুমানিক ' : ''}${bn(age)} বছর',
        ),
      if (p.dead) Fact('ইন্তেকাল', death),
      for (final (i, n) in p.phones.indexed)
        Tap(
          onTap: () => copyText(context, n, 'নম্বর কপি হয়েছে'),
          child: Fact(
            i == 0 ? 'মোবাইল' : 'আরেক নম্বর',
            [bn(n), ?bdOperator(n)].join('\n'),
          ),
        ),
      for (final e in p.emails)
        Tap(
          onTap: () => openEmail(context, e),
          child: Fact('ইমেইল', e, color: AppColors.green),
        ),
      if (p.place.isNotEmpty) Fact('ঠিকানা', p.place),
      if (p.job.isNotEmpty) Fact('পেশা', p.job),
      if (p.blood.isNotEmpty) Fact('রক্তের গ্রুপ', p.blood),
    ];
  }

  /// What is saved, and the two apps that open on the mobile number itself.
  List<Widget> _social(BuildContext context, Relative p) {
    final rows = [
      for (final k in kSocialKinds)
        if (p.social[k.key] case final v?)
          (k, v, false)
        else if (!p.dead &&
            p.phones.isNotEmpty &&
            (k.key == 'telegram' || k.key == 'viber'))
          (k, p.phones.first, true),
    ];
    if (rows.isEmpty) return const [];
    return [
      const SectionTitle('সোশ্যাল ও মেসেজিং'),
      for (final (k, v, byPhone) in rows)
        LedgerRow(
          leading: SocialBadge(k),
          title: k.label,
          detail: byPhone ? 'মোবাইল নম্বরে' : socialShown(k.key, v),
          onTap: () => openSocial(context, k.key, v),
          trailing: Icon(
            socialUri(k.key, v) == null
                ? LucideIcons.copy
                : LucideIcons.externalLink,
            size: AppIcon.s16,
            color: AppColors.ink3,
          ),
        ),
    ];
  }

  List<Widget> _family(BuildContext context, Relative p, TreeLook look) {
    final g = look.graph;
    final groups = [
      ('বাবা-মা', [?g[p.fatherId], ?g[p.motherId]]),
      ('জীবনসঙ্গী', g.spousesOf(id)),
      ('ভাই-বোন', g.siblingsOf(id)),
      ('ধর্ম ভাই-বোন', g.bondsOf(id)),
      ('সন্তান', g.childrenOf(id)),
    ].where((x) => x.$2.isNotEmpty);
    if (groups.isEmpty) return const [EmptyLine('এখনো কেউ যুক্ত নেই।')];
    return [
      for (final (title, some) in groups) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Txt.sub(title, size: AppText.label),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final q in some) _FamilyChip(q)],
        ),
        const SizedBox(height: 6),
      ],
    ];
  }
}

class _FamilyChip extends StatelessWidget {
  final Relative p;

  const _FamilyChip(this.p);

  @override
  Widget build(BuildContext context) => Tap(
    key: ValueKey('family_${p.id}'),
    onTap: () => openPerson(context, p.id),
    child: Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PersonAvatar(p, size: 30),
          const SizedBox(width: 8),
          Flexible(
            child: Txt(p.placeholder ? relativeName(p) : p.short, maxLines: 1),
          ),
        ],
      ),
    ),
  );
}
