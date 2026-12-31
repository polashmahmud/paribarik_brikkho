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
import '../util/tree_edit.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/sync_line.dart';
import '../widgets/tree_parts.dart';
import 'home_shell.dart';

/// The tree around one person: parents above, the person and their spouse in
/// the middle, children below, then brothers and sisters by age.
class TreeScreen extends StatefulWidget {
  const TreeScreen({super.key});

  @override
  State<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends State<TreeScreen> {
  final _scroll = ScrollController();
  String? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Someone new in the middle is looked at from the top.
  void _lookUp(String? middle) {
    if (_shown != null && middle != _shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(
            0,
            duration:
                motion(context, const Duration(milliseconds: 250)) +
                const Duration(milliseconds: 1),
            curve: Curves.easeOut,
          );
        }
      });
    }
    _shown = middle;
  }

  Future<void> _search(TreeLook look) async {
    final id = await pickPerson(
      context,
      title: 'কাকে খুঁজছেন?',
      people: look.graph.real.toList()..sort(byBirth),
      look: look,
      icon: LucideIcons.treeDeciduous,
    );
    if (id != null && mounted) focusOn(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final nav = context.watch<TreeNav>();
    final look = TreeLook.of(context);
    final id = nav.middle(s);
    _lookUp(id);
    return PageList(
      controller: _scroll,
      children: [
        TabTitle(
          'পারিবারিক বৃক্ষ',
          id == null
              ? 'সব আত্মীয়-স্বজন এক জায়গায়।'
              : 'যাঁর কার্ডে চাপবেন, তিনি মাঝে চলে আসবেন।',
          action: id == null
              ? null
              : IconTap(
                  LucideIcons.search,
                  key: const ValueKey('find'),
                  label: 'খুঁজুন',
                  onTap: () => _search(look),
                ),
        ),
        const SyncLine(),
        if (id == null)
          const _Nobody()
        else ...[
          if (look.kin == null) const _WhoAreYou() else const _Eyes(),
          _Around(look.graph[id]!, key: ValueKey(id)),
        ],
      ],
    );
  }
}

/// Someone who may only look, in a tree with nobody in it yet.
class _Nobody extends StatelessWidget {
  const _Nobody();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(LucideIcons.treeDeciduous, size: 64, fg: AppColors.green),
        SizedBox(height: 16),
        Txt.b('বৃক্ষে এখনো কেউ নেই', size: AppText.section),
        SizedBox(height: 4),
        Txt(
          'বৃক্ষের মালিক আত্মীয়দের যোগ করলে এখানে দেখতে পাবেন।',
          color: AppColors.ink2,
          height: 1.45,
        ),
      ],
    ),
  );
}

/// Until the account says who it is, there are no kinship words.
class _WhoAreYou extends StatelessWidget {
  const _WhoAreYou();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 20),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.posSoft,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Txt.b('এই বৃক্ষে আপনি কে?', size: AppText.section),
        const SizedBox(height: 4),
        const Txt(
          'নিজেকে বেছে নিলে সবার সম্পর্কের নাম আপনার জায়গা থেকে বসবে: চাচা, মামা, শ্বশুর।',
          color: AppColors.ink2,
          height: 1.45,
        ),
        const SizedBox(height: 14),
        AppButton(
          'নিজেকে বেছে নিন',
          key: const ValueKey('pick_self'),
          small: true,
          onTap: () => pickSelf(context),
        ),
      ],
    ),
  );
}

/// "আমি কে": which person in the tree the account is.
Future<void> pickSelf(BuildContext context) async {
  final s = context.read<Store>();
  final messenger = ScaffoldMessenger.of(context);
  final id = await pickPerson(
    context,
    title: 'আপনি কে?',
    detail: 'তালিকায় না থাকলে আগে নিজেকে আত্মীয়ের সাথে যোগ করুন।',
    people: s.graph.real.toList()..sort(byBirth),
    look: TreeLook(s.graph, s.kin, s.today),
    icon: LucideIcons.check,
  );
  if (id == null) return;
  await s.setSelf(id);
  showToast(messenger, 'এখন থেকে সম্পর্কের নাম আপনার জায়গা থেকে');
}

/// Whose eyes the words are seen through.
class _Eyes extends StatelessWidget {
  const _Eyes();

  Future<void> _choose(BuildContext context) async {
    final s = context.read<Store>();
    final nav = context.read<TreeNav>();
    final id = await pickPerson(
      context,
      title: 'কার চোখে দেখবেন?',
      detail: 'সম্পর্কের নাম তাঁর জায়গা থেকে বসবে। শুধু দেখে নেওয়ার জন্য, কিছু বদলাবে না।',
      people: s.graph.real.toList()..sort(byBirth),
      look: TreeLook(s.graph, s.kin, s.today),
      icon: LucideIcons.eye,
    );
    if (id == null) return;
    id == s.me?.id ? nav.lookAsMyself() : nav.lookAs(id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final nav = context.watch<TreeNav>();
    final p = s.graph[nav.viewer(s)]!;
    final other = nav.borrowed(s);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Flexible(
            child: Tap(
              key: const ValueKey('eyes'),
              onTap: () => _choose(context),
              child: Container(
                padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
                decoration: BoxDecoration(
                  color: other ? AppColors.amberSoft : AppColors.soft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PersonAvatar(p, size: 28),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Txt(
                        '${bnGenitive(p.short)} চোখে দেখছেন',
                        size: AppText.label,
                        maxLines: 1,
                        color: other ? AppColors.amberInk : AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.chevronDown,
                      size: AppIcon.s14,
                      color: AppColors.ink3,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (other && s.me != null) ...[
            const SizedBox(width: 4),
            LinkText('নিজের চোখে', onTap: nav.lookAsMyself),
          ],
        ],
      ),
    );
  }
}

class _Around extends StatelessWidget {
  final Relative p;

  const _Around(this.p, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Path(p),
      _Parents(p),
      const TreeLine(),
      _Middle(p),
      _Children(p),
      _Siblings(p),
    ],
  );
}

/// The way back, once away from oneself.
class _Path extends StatelessWidget {
  final Relative p;

  const _Path(this.p);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final nav = context.watch<TreeNav>();
    final home = nav.viewer(s);
    final away = home != null && p.id != home;
    if (!away && !nav.canGoBack(s)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ChipLine(
        children: [
          if (nav.canGoBack(s))
            AppChip(
              'আগের জন',
              key: const ValueKey('back'),
              icon: LucideIcons.chevronLeft,
              onTap: () => nav.goBack(s),
            ),
          if (away)
            AppChip(
              nav.borrowed(s) ? 'শুরুতে' : 'আমার কাছে',
              key: const ValueKey('home'),
              icon: LucideIcons.house,
              onTap: () => nav.focusOn(s, home),
            ),
        ],
      ),
    );
  }
}

/// A card that puts its person in the middle. Without a name there is
/// nothing to look at, only a name to give.
Widget _card(
  BuildContext context,
  TreeLook look,
  Relative p, {
  bool on = false,
  bool up = false,
}) => PersonCard(
  p,
  key: ValueKey('card_${p.id}'),
  look: look,
  on: on,
  up: up,
  onTap: on || p.placeholder
      ? () => openPerson(context, p.id)
      : () => focusOn(context, p.id),
);

class _Parents extends StatelessWidget {
  final Relative p;

  const _Parents(this.p);

  @override
  Widget build(BuildContext context) {
    final look = TreeLook.of(context);
    final canEdit = context.watch<Store>().canEdit;
    Widget parent(String? id, RelKind rel) {
      final q = look.graph[id];
      final word = rel.wordFor(p);
      return Expanded(
        child: q != null
            ? _card(context, look, q, up: true)
            : canEdit
            ? AddCard(
                '$word যোগ করুন',
                key: ValueKey('add_${rel.name}'),
                onTap: () => addRelative(context, p.id, rel),
              )
            : NobodyCard('$word যোগ করা নেই'),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              parent(p.fatherId, RelKind.father),
              const SizedBox(
                width: 30,
                child: Icon(
                  LucideIcons.heart,
                  size: AppIcon.s16,
                  color: AppColors.red,
                ),
              ),
              parent(p.motherId, RelKind.mother),
            ],
          ),
        ),
      ),
    );
  }
}

class _Middle extends StatelessWidget {
  final Relative p;

  const _Middle(this.p);

  @override
  Widget build(BuildContext context) {
    final look = TreeLook.of(context);
    final canEdit = context.watch<Store>().canEdit;
    final spouses = look.graph.spousesOf(p.id);
    final kin = look.kin;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.green, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tap(
            key: const ValueKey('middle'),
            onTap: () => openPerson(context, p.id),
            child: Row(
              children: [
                PersonAvatar(p, size: 68),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.b(
                        '${honorOf(p)}${p.name}',
                        size: AppText.section,
                        height: 1.3,
                      ),
                      if (p.nick.isNotEmpty) Txt.sub('ডাকনাম: ${p.nick}'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (kin != null) Pill.tone(kin.long(p.id), Tone.ok),
                          Txt.sub(look.life(p)),
                        ],
                      ),
                    ],
                  ),
                ),
                rowArrow,
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          for (final w in spouses)
            PersonRow(
              w,
              key: ValueKey('spouse_${w.id}'),
              detail: [
                look.rel(w.id),
                if (look.graph.marriageYear(p.id, w.id) case final y?)
                  'বিয়ে ${bn(y)}',
              ].where((x) => x.isNotEmpty).join(' · '),
              onTap: () => w.placeholder
                  ? openPerson(context, w.id)
                  : focusOn(context, w.id),
              trailing: const [
                Icon(
                  LucideIcons.heart,
                  size: AppIcon.s16,
                  color: AppColors.red,
                ),
              ],
            ),
          if (spouses.isEmpty && canEdit)
            Tap(
              key: const ValueKey('add_spouse'),
              onTap: () => addRelative(context, p.id, RelKind.spouse),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.plus,
                      size: AppIcon.s18,
                      color: AppColors.green,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Txt(
                        '${RelKind.spouse.wordFor(p)} যোগ করুন',
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox(height: 6),
          Row(
            children: [
              // A computer has nothing to call with.
              if (!isDesktop) ...[
                SideButton(
                  LucideIcons.phone,
                  'কল',
                  onTap: p.phones.isEmpty || p.dead
                      ? null
                      : () => call(context, p.phones.first),
                ),
                const SizedBox(width: 8),
              ],
              SideButton(
                LucideIcons.info,
                'তথ্য',
                key: const ValueKey('about'),
                onTap: () => openPerson(context, p.id),
              ),
              if (canEdit) ...[
                const SizedBox(width: 8),
                SideButton(
                  LucideIcons.userPlus,
                  'আত্মীয়',
                  key: const ValueKey('add_any'),
                  primary: true,
                  onTap: () => addRelative(context, p.id),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Children extends StatelessWidget {
  final Relative p;

  const _Children(this.p);

  @override
  Widget build(BuildContext context) {
    final look = TreeLook.of(context);
    final canEdit = context.watch<Store>().canEdit;
    final kids = look.graph.childrenOf(p.id);
    if (kids.isEmpty && !canEdit) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'সন্তান',
          count: kids.isEmpty ? null : '${bn(kids.length)} জন',
        ),
        for (final (of, some) in _byOther(look.graph, kids)) ...[
          if (of != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Txt.sub(of, size: AppText.label),
            ),
          CardGrid([for (final k in some) _card(context, look, k)]),
          const SizedBox(height: 8),
        ],
        if (canEdit)
          Row(
            children: [
              for (final rel in [RelKind.son, RelKind.daughter]) ...[
                if (rel == RelKind.daughter) const SizedBox(width: 8),
                Expanded(
                  child: AddCard(
                    rel.wordFor(p),
                    key: ValueKey('add_${rel.name}'),
                    flat: true,
                    onTap: () => addRelative(context, p.id, rel),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  /// With more than one marriage, the children of each apart.
  List<(String?, List<Relative>)> _byOther(
    FamilyGraph graph,
    List<Relative> kids,
  ) {
    if (kids.isEmpty) return const [];
    final spouses = graph.spousesOf(p.id);
    if (spouses.length < 2) return [(null, kids)];
    String? other(Relative k) => k.fatherId == p.id ? k.motherId : k.fatherId;
    final ids = {for (final s in spouses) s.id};
    return [
      for (final s in spouses)
        (
          '${bnGenitive(s.placeholder ? relativeName(s) : s.short)} ঘরে',
          kids.where((k) => other(k) == s.id).toList(),
        ),
      ('অন্য বা অজানা', kids.where((k) => !ids.contains(other(k))).toList()),
    ].where((g) => g.$2.isNotEmpty).toList();
  }
}

class _Siblings extends StatelessWidget {
  final Relative p;

  const _Siblings(this.p);

  @override
  Widget build(BuildContext context) {
    final look = TreeLook.of(context);
    final canEdit = context.watch<Store>().canEdit;
    // By blood and by bond, in one row.
    final others = {
      for (final x in [
        ...look.graph.siblingsOf(p.id),
        ...look.graph.bondsOf(p.id),
      ])
        x.id: x,
    }.values;
    if (others.isEmpty && !canEdit) return const SizedBox.shrink();
    final all = [...others, p]..sort(byBirth);
    final cards = [
      for (final x in all) _card(context, look, x, on: x.id == p.id),
      if (canEdit)
        for (final rel in [RelKind.brother, RelKind.sister])
          AddCard(
            rel.wordFor(p),
            key: ValueKey('add_${rel.name}'),
            onTap: () => addRelative(context, p.id, rel),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'ভাই-বোন',
          count: others.isEmpty
              ? null
              : '${bn(others.length)} জন · বয়স অনুযায়ী',
        ),
        if (isDesktop)
          CardGrid(cards)
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in cards.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    SizedBox(width: 108, child: c),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
