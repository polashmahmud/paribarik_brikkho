import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../models.dart';
import '../platform.dart';
import '../sheets/photo_sheet.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/tree_edit.dart';
import '../sheets/people_sheet.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';
import 'person_draft.dart';
import 'person_steps.dart';

enum _Step {
  rel('সম্পর্ক'),
  who('কে?'),
  name('নাম ও ছবি'),
  dates('জন্ম ও মৃত্যু'),
  contact('যোগাযোগ ও নোট');

  final String title;
  const _Step(this.title);
}

/// Adds a relative of someone, or changes a person, a step at a time.
class PersonForm extends StatefulWidget {
  /// Whose relative is being added.
  final String? anchorId;
  final RelKind? rel;

  /// Who is being changed.
  final String? personId;

  const PersonForm.add(String this.anchorId, {super.key, this.rel})
    : personId = null;

  const PersonForm.edit(String this.personId, {super.key})
    : anchorId = null,
      rel = null;

  @override
  State<PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<PersonForm> {
  late final _s = context.read<Store>();
  late final PersonDraft _d;
  late final List<_Step> _steps;
  final _scroll = ScrollController();
  int _at = 0;
  RelKind? _rel;

  /// A child's other parent, or the parent a half brother or sister does not
  /// share.
  String? _other;
  SibShare _share = SibShare.both;

  // While changing someone: who their parents are, when there is a choice.
  // Saved only if touched.
  String? _mother;
  String? _father;
  bool _motherSet = false;
  bool _fatherSet = false;
  List<Relative> _mothers = const [];
  List<Relative> _fathers = const [];

  bool _busy = false;
  String? _error;

  bool get _editing => widget.personId != null;
  Relative? get _anchor => _s.graph[widget.anchorId];
  Relative? get _person => _s.graph[widget.personId];

  @override
  void initState() {
    super.initState();
    if (_editing) {
      _steps = const [_Step.name, _Step.dates, _Step.contact];
      final p = _person;
      _d = PersonDraft(p);
      if (p == null) return;
      final g = _s.graph;
      _mothers = TreeEditor.parentChoices(g, p.id, mother: true);
      _fathers = TreeEditor.parentChoices(g, p.id, mother: false);
      String? named(String? id) => g[id]?.placeholder ?? true ? null : id;
      _mother = named(p.motherId);
      _father = named(p.fatherId);
      // Only a question when there is more than the one set already.
      if (_fathers.every((x) => x.id == _father)) _fathers = const [];
    } else {
      _steps = [
        if (widget.rel == null) _Step.rel,
        _Step.who,
        _Step.name,
        _Step.dates,
        _Step.contact,
      ];
      _d = PersonDraft();
      if (widget.rel case final rel? when _anchor != null) _setRel(rel);
    }
  }

  @override
  void dispose() {
    _d.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setRel(RelKind rel) {
    final a = _anchor!;
    _rel = rel;
    _d.gender = rel.genderFor(a);
    _share = SibShare.both;
    _other = rel.isChild ? _s.graph.spousesOf(a.id).lastOrNull?.id : null;
  }

  void _pickRel(RelKind rel) {
    final a = _anchor!;
    if (rel.isParent) {
      final now = _s.graph[rel == RelKind.father ? a.fatherId : a.motherId];
      if (now != null) {
        // Unnamed but there: what is missing is the name.
        webLayout.during(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => PersonForm.edit(now.id)),
          ),
        );
        return;
      }
    }
    setState(() => _setRel(rel));
    _go(_at + 1);
  }

  // ── Moving between the steps ────────────────────────────────────────────

  void _go(int to) {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _at = to;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  String? _problem(_Step step) => switch (step) {
    _Step.name => _d.nameProblem,
    _Step.dates => _d.dateProblem,
    _Step.contact => _d.contactProblem,
    _ => null,
  };

  void _next() {
    final error = _problem(_steps[_at]);
    if (error != null) return setState(() => _error = error);
    _go(_at + 1);
  }

  // ── The person as they will be ──────────────────────────────────────────

  String? _wire(TreeEditor ed, String id) =>
      ed.wire(_rel!, widget.anchorId!, id, otherParent: _other, share: _share);

  String? _wireParents(TreeEditor ed) {
    // What becomes known goes first, so that changing one parent for the
    // other never passes through knowing neither.
    final changes = [
      if (_motherSet) (_mother, true),
      if (_fatherSet) (_father, false),
    ]..sort((a, b) => (a.$1 == null ? 1 : 0) - (b.$1 == null ? 1 : 0));
    for (final (to, mother) in changes) {
      final error = ed.setParent(widget.personId!, to, mother: mother);
      if (error != null) return error;
    }
    return null;
  }

  String _word(FamilyGraph g, String id) =>
      _s.me == null ? '' : Kinship(g, _s.me!.id).short(id);

  /// "চাচা": what they will be to whoever is adding them.
  String _willBe() {
    if (_s.me == null) return '';
    final ed = TreeEditor(_s.graph.all);
    if (_editing) {
      if (!_motherSet && !_fatherSet) return '';
      return _wireParents(ed) == null ? _word(ed.graph, widget.personId!) : '';
    }
    final p = Relative(id: newRelativeId(), gender: _d.gender, name: '-');
    ed.add(p);
    return _wire(ed, p.id) == null ? _word(ed.graph, p.id) : '';
  }

  // ── Saving ──────────────────────────────────────────────────────────────

  Future<void> _save() async {
    if (_busy) return;
    for (final (i, step) in _steps.indexed) {
      final error = _problem(step);
      if (error == null) continue;
      if (i != _at) _go(i);
      return setState(() => _error = error);
    }
    final ed = TreeEditor(_s.graph.all);
    final Relative p;
    final String? error;
    var isNew = !_editing;
    if (_editing) {
      final old = ed[widget.personId];
      if (old == null) return setState(() => _error = _gone);
      p = old;
      isNew = p.placeholder;
      _d.writeTo(p);
      error = _wireParents(ed);
    } else {
      p = Relative(id: newRelativeId());
      _d.writeTo(p);
      ed.add(p);
      error = _wire(ed, p.id);
    }
    if (error != null) return setState(() => _error = error);

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    p.photoId = _d.photoId;
    if (_d.photo case final bytes?) p.photoId = await _s.addFile(bytes);
    if (!_s.canEdit) {
      if (mounted) setState(() => _busy = false);
      return showToast(messenger, 'বৃক্ষ বদলানোর অনুমতি আপনার নেই');
    }
    final undo = await _s.apply(ed);
    final word = _word(ed.graph, p.id);
    if (mounted) nav.pop();
    showToast(
      messenger,
      isNew
          ? '${p.short} যোগ হলেন${word.isEmpty ? '' : ' · $word'}'
          : 'রাখা হয়েছে',
      undo: undo,
    );
  }

  static const _gone = 'এই মানুষটি আর বৃক্ষে নেই।';

  /// Someone already in the tree turns out to be the one.
  Future<void> _link(String id) async {
    final ed = TreeEditor(_s.graph.all);
    final error = ed.wire(_rel!, widget.anchorId!, id, share: _share);
    final messenger = ScaffoldMessenger.of(context);
    if (error != null) return showToast(messenger, error);
    final nav = Navigator.of(context);
    final a = _anchor!;
    final undo = await _s.apply(ed);
    if (mounted) nav.pop();
    final word = _rel!.isSibling ? _share.label(_rel!) : _rel!.wordFor(a);
    showToast(
      messenger,
      '${ed[id]!.short} এখন ${bnGenitive(a.short)} $word',
      undo: undo,
    );
  }

  Future<void> _photo() async {
    final bytes = await choosePhoto(context);
    if (bytes != null && mounted) setState(() => _d.photo = bytes);
  }

  // ── The page ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    context.watch<Store>();
    final a = _anchor;
    final p = _person;
    if (a == null && p == null) {
      return const SubPage(title: 'আত্মীয়', children: [EmptyLine(_gone)]);
    }
    final step = _steps[_at];
    final last = _at == _steps.length - 1;
    final title = a != null
        ? '${bnGenitive(a.short)} ${_rel?.wordFor(a) ?? 'আত্মীয়'} যোগ'
        : p!.placeholder
        ? '${relativeName(p)}: নাম দিন'
        : '${p.short}: এডিট';
    return PopScope(
      canPop: _at == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_at - 1);
      },
      child: SubPage(
        title: title,
        subtitle: 'ধাপ ${bn(_at + 1)} / ${bn(_steps.length)} · ${step.title}',
        controller: _scroll,
        action: IconTap(
          LucideIcons.x,
          label: 'বন্ধ করুন',
          color: AppColors.ink3,
          onTap: () => Navigator.of(context).pop(),
        ),
        top: Padding(
          padding: EdgeInsets.fromLTRB(Gap.page, 4, Gap.page, 8),
          child: StepBar(_at, _steps.length),
        ),
        footer: step == _Step.rel || step == _Step.who
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Semantics(
                        liveRegion: true,
                        child: Txt(_error!, color: AppColors.red),
                      ),
                    ),
                  Row(
                    children: [
                      // A change to one thing needs no walk to the end.
                      if (_editing && !last) ...[
                        Expanded(
                          child: AppButton(
                            'সংরক্ষণ',
                            key: const ValueKey('save_now'),
                            kind: ButtonKind.soft,
                            onTap: _busy ? null : _save,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        flex: 2,
                        child: AppButton(
                          last ? 'সংরক্ষণ করুন' : 'পরের ধাপ',
                          key: ValueKey(last ? 'save' : 'next'),
                          busy: _busy,
                          onTap: last ? _save : _next,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        children: switch (step) {
          _Step.rel => _relStep(a!),
          _Step.who => _whoStep(a!),
          _Step.name => _nameStep(a),
          _Step.dates => [DatesStep(_d)],
          _Step.contact => [ContactStep(_d, personId: widget.personId)],
        },
      ),
    );
  }

  List<Widget> _relStep(Relative a) {
    Widget row(RelKind k, IconData icon) {
      final now = !k.isParent
          ? null
          : _s.graph[k == RelKind.father ? a.fatherId : a.motherId];
      final taken = now != null && !now.placeholder;
      return Opacity(
        opacity: taken ? 0.45 : 1,
        child: LedgerRow(
          key: ValueKey('rel_${k.name}'),
          leading: IconTile(icon, fg: AppColors.green),
          title: k.wordFor(a),
          detail: taken
              ? '${now.name} আগে থেকেই আছেন'
              : now != null
              ? 'এখন অজানা, নাম দিন'
              : '',
          trailing: taken ? null : rowArrow,
          onTap: taken ? null : () => _pickRel(k),
        ),
      );
    }

    return [
      Txt(
        '${bnGenitive(a.short)} কে হবেন?',
        color: AppColors.ink2,
        size: AppText.bodyLg,
      ),
      const SizedBox(height: 8),
      row(RelKind.father, LucideIcons.user),
      row(RelKind.mother, LucideIcons.userRound),
      row(RelKind.brother, LucideIcons.users),
      row(RelKind.sister, LucideIcons.usersRound),
      row(RelKind.spouse, LucideIcons.heart),
      row(RelKind.son, LucideIcons.baby),
      row(RelKind.daughter, LucideIcons.baby),
    ];
  }

  List<Widget> _whoStep(Relative a) {
    final g = _s.graph;
    final never = {
      a.id,
      if (_rel!.isParent) ...g.descendantsOf(a.id),
      if (_rel!.isChild) ...g.ancestorsOf(a.id),
    };
    final could = [
      for (final p in g.real)
        if (p.gender == _d.gender && !never.contains(p.id)) p,
    ]..sort(byBirth);
    return [
      Txt(
        '${bnGenitive(a.short)} ${_rel!.wordFor(a)} কি নতুন কেউ, নাকি তালিকায় আগে থেকেই আছেন?',
        color: AppColors.ink2,
        size: AppText.bodyLg,
        height: 1.45,
      ),
      if (_rel!.isSibling) ..._sharePicker(a, withOther: false),
      const SizedBox(height: 8),
      LedgerRow(
        key: const ValueKey('who_new'),
        leading: const IconTile(LucideIcons.userPlus, fg: AppColors.green),
        title: 'নতুন মানুষ',
        detail: 'নাম, ছবি, তারিখ আর নম্বর দিয়ে যোগ করুন',
        trailing: rowArrow,
        onTap: () => _go(_at + 1),
      ),
      if (could.isNotEmpty)
        LedgerRow(
          key: const ValueKey('who_old'),
          leading: const IconTile(LucideIcons.link2, fg: AppColors.green),
          title: 'তালিকায় আগে থেকেই আছেন',
          detail: 'বেছে নিলে একই মানুষ দুবার তৈরি হবে না',
          trailing: rowArrow,
          onTap: () async {
            final id = await pickPerson(
              context,
              title: 'কে তিনি?',
              people: could,
              look: TreeLook(g, _s.kin, _s.today),
              icon: LucideIcons.link2,
            );
            if (id != null && mounted) await _link(id);
          },
        ),
    ];
  }

  List<Widget> _nameStep(Relative? a) {
    final willBe = _willBe();
    final spouses = _rel?.isChild ?? false
        ? _s.graph.spousesOf(a!.id)
        : const <Relative>[];
    final alike = _editing ? const <Relative>[] : _alike();
    return [
      _photoRow(),
      const SizedBox(height: 10),
      FieldRow(
        'নাম',
        _d.name,
        key: const ValueKey('f_name'),
        hint: 'যেমন: আব্দুর রহিম',
        max: 100,
        onChanged: (_) => setState(() => _error = null),
      ),
      FieldRow(
        'ডাকনাম (না দিলেও চলবে)',
        _d.nick,
        key: const ValueKey('f_nick'),
        hint: 'যেমন: মিন্টু',
        max: 60,
      ),
      if (_editing) ...[
        const FieldTitle('পুরুষ না মহিলা'),
        Segmented(
          options: const [('m', 'পুরুষ'), ('f', 'মহিলা')],
          value: _d.gender,
          onChanged: (v) => setState(() => _d.gender = v),
        ),
      ],
      if (_rel?.isSibling ?? false) ..._sharePicker(a!),
      if (spouses.isNotEmpty)
        ..._parentPicker(
          a!.isMale ? 'মা' : 'বাবা',
          spouses,
          _other,
          (v) => _other = v,
        ),
      if (_mothers.isNotEmpty)
        ..._parentPicker('মা', _mothers, _mother, (v) {
          _mother = v;
          _motherSet = true;
        }),
      if (_fathers.isNotEmpty)
        ..._parentPicker('বাবা', _fathers, _father, (v) {
          _father = v;
          _fatherSet = true;
        }),
      if (alike.isNotEmpty) _alikeBox(alike),
      if (willBe.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: NoteBox(
            tone: Tone.ok,
            icon: LucideIcons.treeDeciduous,
            title: willBe == 'যোগসূত্র নেই'
                ? 'আপনার সাথে যোগসূত্র এখনো নেই'
                : 'হবেন আপনার $willBe',
          ),
        ),
    ];
  }

  Widget _photoRow() {
    final has = _d.photo != null || _d.photoId != null;
    return Row(
      children: [
        Tap(
          key: const ValueKey('photo'),
          label: has ? 'ছবি বদলান' : 'ছবি দিন',
          onTap: _photo,
          child: _d.photo != null
              ? ClipOval(
                  child: Image.memory(
                    _d.photo!,
                    width: 84,
                    height: 84,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                  ),
                )
              : _d.photoId != null
              ? PersonAvatar(Relative(id: '', photoId: _d.photoId), size: 84)
              : Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                    color: AppColors.posSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.camera,
                    size: 28,
                    color: AppColors.green,
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            children: [
              LinkText(has ? 'ছবি বদলান' : 'ছবি দিন', onTap: _photo),
              if (has)
                LinkText(
                  'সরান',
                  onTap: () => setState(() => _d.photo = _d.photoId = null),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Others of the same name: most likely the same person.
  List<Relative> _alike() {
    final n = _d.cleanName;
    if (n.length < 2) return const [];
    final first = n.split(' ').first;
    return [
      for (final p in _s.graph.real)
        if (p.id != widget.anchorId &&
            p.gender == _d.gender &&
            (p.name == n ||
                (first.length >= 3 && p.name.split(' ').first == first)))
          p,
    ].take(5).toList();
  }

  Widget _alikeBox(List<Relative> alike) {
    final look = TreeLook(_s.graph, _s.kin, _s.today);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Txt.b(
            'একই রকম নাম আগে থেকে আছে',
            size: AppText.label,
            color: AppColors.amberInk,
          ),
          for (final p in alike)
            PersonRow(
              p,
              detail: look.line(p),
              trailing: [
                AppButton(
                  'ইনিই',
                  key: ValueKey('same_${p.id}'),
                  kind: ButtonKind.onTint,
                  small: true,
                  onTap: () => _link(p.id),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Full, by one parent, or by bond; and for a half brother or sister, the
  /// parent they do not share.
  List<Widget> _sharePicker(Relative a, {bool withOther = true}) {
    final word = _rel!.wordFor(a);
    final byFather = _share == SibShare.father;
    final shared = byFather ? a.fatherId : a.motherId;
    final own = byFather ? a.motherId : a.fatherId;
    final others = [
      if (withOther &&
          shared != null &&
          (byFather || _share == SibShare.mother))
        for (final x in _s.graph.spousesOf(shared))
          if (x.id != own && !x.placeholder) x,
    ];
    return [
      FieldTitle('কেমন $word?'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, text) in const [
            (SibShare.both, 'আপন'),
            (SibShare.father, 'বাবা এক (সৎ)'),
            (SibShare.mother, 'মা এক (সৎ)'),
            (SibShare.none, 'ধর্ম'),
          ])
            AppChip(
              text,
              key: ValueKey('share_${v.name}'),
              on: _share == v,
              onTap: () => setState(() {
                _share = v;
                _other = null;
              }),
            ),
        ],
      ),
      if (_share != SibShare.both)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Txt.sub(
            _share == SibShare.none
                ? 'বাবা-মা ভিন্ন, যেমন উকিল বাপের ছেলে-মেয়ে।'
                : byFather
                ? 'বাবা একই, মা আলাদা।'
                : 'মা একই, বাবা আলাদা।',
            size: AppText.label,
          ),
        ),
      if (others.isNotEmpty)
        ..._parentPicker(
          byFather ? 'মা' : 'বাবা',
          others,
          _other,
          (v) => _other = v,
        ),
    ];
  }

  List<Widget> _parentPicker(
    String word,
    List<Relative> from,
    String? now,
    ValueChanged<String?> on,
  ) => [
    FieldTitle('$word কে?'),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final x in from)
          AppChip(
            x.placeholder ? relativeName(x) : x.short,
            key: ValueKey('parent_${x.id}'),
            on: now == x.id,
            onTap: () => setState(() => on(x.id)),
          ),
        AppChip(
          'জানা নেই',
          key: ValueKey('parent_none_$word'),
          on: now == null,
          onTap: () => setState(() => on(null)),
        ),
      ],
    ),
  ];
}
