import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/store.dart';
import '../models.dart';
import '../nav.dart';
import '../platform.dart';
import '../services/contact.dart';
import '../sheets/people_sheet.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/sync_line.dart';
import 'home_shell.dart';

/// Everyone, by their side of the family.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final nav = context.watch<TreeNav>();
    final look = TreeLook.of(context);
    final kin = look.kin;
    final all = look.graph.real.toList();
    final q = _q.text.trim();

    // Without a viewer nobody is on any side: one list, by age.
    KinSide sideOf(Relative p) => kin?.side(p.id) ?? KinSide.other;
    int rank(Relative p) => kin?.generation(p.id) ?? -99;
    final chips = [
      ('all', 'সবাই'),
      if (kin != null)
        for (final side in KinSide.values)
          if (side != KinSide.other) (side.name, kKinSideLabels[side]!),
      ('dead', 'মরহুম'),
    ];
    final side = chips.any((c) => c.$1 == nav.side) ? nav.side : 'all';

    final groups = <KinSide, List<Relative>>{};
    for (final p in all) {
      final here = switch (side) {
        'all' => true,
        'dead' => p.dead,
        _ => sideOf(p).name == side,
      };
      if (here && personMatches(p, look.rel(p.id), q)) {
        (groups[sideOf(p)] ??= []).add(p);
      }
    }
    // The elders first.
    for (final g in groups.values) {
      g.sort((a, b) {
        final byRank = rank(b).compareTo(rank(a));
        return byRank != 0 ? byRank : byBirth(a, b);
      });
    }

    return PageList(
      children: [
        TabTitle(
          'তালিকা',
          'বাবার দিক, মায়ের দিক, শ্বশুরবাড়ি আলাদা করে।',
          action: s.canEdit && kin != null
              ? IconTap(
                  LucideIcons.userPlus,
                  key: const ValueKey('add'),
                  label: 'আত্মীয় যোগ করুন',
                  color: AppColors.green,
                  onTap: () => addRelative(context, kin.viewer),
                )
              : null,
        ),
        const SyncLine(),
        Figures([
          (bn(all.length), 'মোট'),
          (bn(all.where((p) => !p.dead).length), 'জীবিত'),
          if (kin != null)
            (
              bn({for (final p in all) ?kin.generation(p.id)}.length),
              'প্রজন্ম',
            ),
          (bn(all.where((p) => p.phones.isNotEmpty).length), 'নম্বর আছে'),
        ]),
        const SizedBox(height: 10),
        FieldRow(
          null,
          _q,
          key: const ValueKey('search'),
          focusNode: nav.search,
          hint: 'নাম, সম্পর্ক বা নম্বর',
          icon: LucideIcons.search,
          onChanged: (_) => setState(() {}),
          trailing: q.isEmpty
              ? null
              : IconTap(
                  LucideIcons.x,
                  label: 'মুছুন',
                  color: AppColors.ink3,
                  onTap: () => setState(_q.clear),
                ),
        ),
        const SizedBox(height: 4),
        ChipLine(
          children: [
            for (final (name, text) in chips)
              AppChip(
                text,
                key: ValueKey('side_$name'),
                on: side == name,
                onTap: () => nav.showSide(name),
              ),
          ],
        ),
        if (groups.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyLine(
              'কাউকে পাওয়া যায়নি। অন্য নাম বা সম্পর্ক লিখে দেখুন।',
            ),
          ),
        for (final side in KinSide.values)
          if (groups[side] case final some?) ...[
            SectionTitle(
              kin == null ? 'সবাই' : kKinSideLabels[side]!,
              count: '${bn(some.length)} জন',
            ),
            for (final p in some)
              PersonRow(
                p,
                key: ValueKey('open_${p.id}'),
                detail: look.line(p),
                onTap: () => openPerson(context, p.id),
                trailing: [
                  if (!isDesktop && p.phones.isNotEmpty && !p.dead)
                    RoundTap(
                      LucideIcons.phone,
                      label: 'কল',
                      onTap: () => call(context, p.phones.first),
                    ),
                ],
              ),
          ],
      ],
    );
  }
}
