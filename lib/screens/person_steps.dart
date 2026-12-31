import 'package:flutter/cupertino.dart'
    show CupertinoPicker, CupertinoPickerDefaultSelectionOverlay;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/contacts.dart';
import '../sheets/contacts_sheet.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/social_links.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/social_badge.dart';
import 'person_draft.dart';

/// When they were born, and whether they are still here.
class DatesStep extends StatefulWidget {
  final PersonDraft draft;

  const DatesStep(this.draft, {super.key});

  @override
  State<DatesStep> createState() => _DatesStepState();
}

class _DatesStepState extends State<DatesStep> {
  PersonDraft get _d => widget.draft;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const FieldTitle('জন্ম'),
      Segmented(
        options: const [
          (Known.date, 'পুরো তারিখ'),
          (Known.day, 'দিন-মাস'),
          (Known.year, 'শুধু বছর'),
          (Known.none, 'জানা নেই'),
        ],
        value: _d.birthKnown,
        onChanged: (v) => setState(() => _d.birthKnown = v),
      ),
      const SizedBox(height: 6),
      ...switch (_d.birthKnown) {
        Known.date => [_date('জন্মতারিখ', _d.birth, (v) => _d.birth = v)],
        Known.day => [
          DateRow(
            'জন্মদিন',
            _d.birthDay == null
                ? 'দিন ও মাস বেছে নিন'
                : bnDayMonth(_d.birthDay!),
            key: const ValueKey('f_birth_day'),
            onTap: () async {
              final v = await showAppSheet<String>(
                context,
                (_) => _DayMonth(_d.birthDay ?? todayStr().substring(5)),
              );
              if (v != null && mounted) setState(() => _d.birthDay = v);
            },
          ),
          const Txt.sub('বছর ছাড়াই প্রতি বছর মনে করিয়ে দেওয়া হবে।'),
        ],
        Known.year => [
          FieldRow(
            'জন্মসাল',
            _d.birthYear,
            key: const ValueKey('f_birth_year'),
            hint: 'যেমন: ১৯৫০',
            number: true,
            max: 4,
          ),
          SwitchRow(
            'আনুমানিক',
            on: _d.approx,
            onChanged: (v) => setState(() => _d.approx = v),
          ),
        ],
        Known.none => const [EmptyLine('পরে জানলে এডিট করে যোগ করতে পারবেন।')],
      },
      const SizedBox(height: 14),
      SwitchRow(
        'জীবিত আছেন',
        key: const ValueKey('f_alive'),
        detail: _d.alive ? null : 'নামের আগে মরহুম বা মরহুমা বসবে',
        on: _d.alive,
        onChanged: (v) => setState(() => _d.alive = v),
      ),
      if (!_d.alive) ...[
        const FieldTitle('ইন্তেকাল'),
        Segmented(
          options: const [
            (Known.date, 'পুরো তারিখ'),
            (Known.year, 'শুধু বছর'),
            (Known.none, 'জানা নেই'),
          ],
          value: _d.deathKnown,
          onChanged: (v) => setState(() => _d.deathKnown = v),
        ),
        const SizedBox(height: 6),
        if (_d.deathKnown == Known.date)
          _date('মৃত্যুর তারিখ', _d.death, (v) => _d.death = v),
        if (_d.deathKnown == Known.year)
          FieldRow(
            'মৃত্যুর সাল',
            _d.deathYear,
            key: const ValueKey('f_death_year'),
            hint: 'যেমন: ২০১৯',
            number: true,
            max: 4,
          ),
        const SizedBox(height: 4),
        const Txt.sub(
          'পুরো তারিখ দিলে প্রতি বছর ওই দিন দোয়ার কথা মনে করিয়ে দেওয়া হবে।',
        ),
      ],
    ],
  );

  Widget _date(String label, String? value, ValueChanged<String?> on) =>
      DateRow(
        label,
        value == null ? 'তারিখ বেছে নিন' : bnFullDate(value),
        onTap: () async {
          final v = await pickDate(context, value);
          if (v != null && mounted) setState(() => on(v));
        },
        onClear: value == null ? null : () => setState(() => on(null)),
      );
}

/// A birthday without its year: a wheel of days and one of months.
class _DayMonth extends StatefulWidget {
  final String initial;

  const _DayMonth(this.initial);

  @override
  State<_DayMonth> createState() => _DayMonthState();
}

class _DayMonthState extends State<_DayMonth> {
  /// February with its 29th, on which some are born.
  static const _lengths = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

  late int _month = int.parse(widget.initial.substring(0, 2));
  late int _day = int.parse(widget.initial.substring(3, 5));
  late final _months = FixedExtentScrollController(initialItem: _month - 1);
  late final _days = FixedExtentScrollController(initialItem: _day - 1);

  @override
  void dispose() {
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  /// The wheel of days always has 31; a shorter month ends earlier.
  String get _value {
    final day = _day.clamp(1, _lengths[_month - 1]);
    return '${_month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  Widget _wheel(
    FixedExtentScrollController c,
    List<String> items,
    ValueChanged<int> on,
  ) => CupertinoPicker(
    scrollController: c,
    itemExtent: 44,
    looping: true,
    selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(
      background: AppColors.greenSoft,
    ),
    onSelectedItemChanged: (i) => setState(() => on(i + 1)),
    children: [
      for (final text in items)
        Center(child: Txt(text, size: AppText.section, maxLines: 1)),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetTitle('জন্মদিন'),
      Txt(bnDayMonth(_value), color: AppColors.green, size: AppText.bodyLg),
      const SizedBox(height: 12),
      SizedBox(
        height: 190,
        child: Row(
          children: [
            Expanded(
              child: _wheel(_days, [
                for (var i = 1; i <= 31; i++) bn(i),
              ], (v) => _day = v),
            ),
            Expanded(
              flex: 2,
              child: _wheel(_months, kBnMonths, (v) => _month = v),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      AppButton(
        'ঠিক আছে',
        key: const ValueKey('day_ok'),
        onTap: () => Navigator.pop(context, _value),
      ),
    ],
  );
}

const _bloods = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

/// How to reach them, and whatever else is worth keeping.
class ContactStep extends StatefulWidget {
  final PersonDraft draft;

  /// Null for someone new.
  final String? personId;

  const ContactStep(this.draft, {super.key, this.personId});

  @override
  State<ContactStep> createState() => _ContactStepState();
}

class _ContactStepState extends State<ContactStep> {
  PersonDraft get _d => widget.draft;
  PhoneLookup? _found;
  bool _looking = false;
  bool _filled = false;
  String? _lookedFor;

  /// Once for each whole number typed. Nothing is asked of the person here:
  /// a question in the middle of typing is only in the way.
  void _typed(String text) {
    final n = bdMobile(text);
    if (n != null && n != _lookedFor) _look(text, ask: false);
  }

  Future<void> _look(String phone, {bool ask = true}) async {
    if (_looking) return;
    setState(() {
      _looking = true;
      _lookedFor = bdMobile(phone) ?? phone;
    });
    final r = await lookupPhone(
      context.read<Store>().graph.real,
      phone,
      selfId: widget.personId,
      ask: ask,
    );
    if (!mounted) return;
    setState(() {
      _looking = false;
      _filled = false;
      _found = r;
    });
  }

  Future<void> _fromContacts() async {
    final n = await pickNumber(context, name: _d.cleanName);
    if (n == null || !mounted) return;
    setState(() => _d.takePhone(n));
    await _look(n);
  }

  Widget _remove(VoidCallback onTap) => IconTap(
    LucideIcons.x,
    label: 'সরান',
    color: AppColors.ink3,
    onTap: () => setState(onTap),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_d.alive) ..._reach(),
      FieldRow(
        'ঠিকানা বা গ্রাম',
        _d.place,
        key: const ValueKey('f_place'),
        hint: 'যেমন: রায়পুরা, নরসিংদী',
        max: 200,
      ),
      FieldRow(
        'পেশা',
        _d.job,
        key: const ValueKey('f_job'),
        hint: 'যেমন: শিক্ষক',
        max: 200,
      ),
      const FieldTitle('রক্তের গ্রুপ'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final b in _bloods)
            AppChip(
              b,
              on: _d.blood == b,
              onTap: () => setState(() => _d.blood = _d.blood == b ? '' : b),
            ),
        ],
      ),
      const SizedBox(height: 8),
      FieldRow(
        'নোট',
        _d.note,
        key: const ValueKey('f_note'),
        hint: 'যা মনে রাখা দরকার: অসুখ, পছন্দ, স্মৃতি',
        lines: 3,
        max: 2000,
      ),
    ],
  );

  List<Widget> _reach() => [
    FieldTitle('মোবাইল নম্বর'),
    for (final (i, c) in _d.phones.indexed)
      FieldRow(
        null,
        c,
        key: ValueKey('f_phone_$i'),
        hint: '০১৭১২৩৪৫৬৭৮',
        type: TextInputType.phone,
        max: 40,
        onChanged: _typed,
        trailing: _d.phones.length == 1
            ? null
            : _remove(() => _d.phones.removeAt(i)),
      ),
    Wrap(
      spacing: 12,
      children: [
        if (hasContacts) LinkText('কন্টাক্ট থেকে নিন', onTap: _fromContacts),
        if (_d.phones.length < mostContacts)
          LinkText(
            'আরেকটি নম্বর',
            onTap: () => setState(() => _d.addPhone('')),
          ),
      ],
    ),
    if (_looking)
      const EmptyLine('খোঁজা হচ্ছে…')
    else if (_found case final r?)
      _FoundBox(
        r,
        filled: _filled,
        onFill: () => setState(() {
          _d.takeFrom(r);
          _filled = true;
        }),
        onAllow: () => _look(r.phone),
        onClose: () => setState(() => _found = null),
      ),
    const FieldTitle('ইমেইল'),
    for (final (i, c) in _d.emails.indexed)
      FieldRow(
        null,
        c,
        key: ValueKey('f_email_$i'),
        hint: 'name@example.com',
        type: TextInputType.emailAddress,
        max: 200,
        trailing: _d.emails.length == 1
            ? null
            : _remove(() => _d.emails.removeAt(i)),
      ),
    if (_d.emails.length < mostContacts)
      Align(
        alignment: Alignment.centerLeft,
        child: LinkText(
          'আরেকটি ইমেইল',
          onTap: () => setState(() => _d.addEmail('')),
        ),
      ),
    const FieldTitle('সোশ্যাল ও মেসেজিং'),
    for (final MapEntry(:key, value: c) in _d.social.entries)
      if (socialKind(key) case final k?)
        Row(
          children: [
            SocialBadge(k, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: FieldRow(
                null,
                c,
                key: ValueKey('f_social_$key'),
                hint: '${k.label}: ${k.hint}',
                type: k.byPhone ? TextInputType.phone : TextInputType.url,
                max: 300,
                trailing: _remove(() => _d.social.remove(key)),
              ),
            ),
          ],
        ),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final k in kSocialKinds)
          if (!_d.social.containsKey(k.key))
            AppChip(
              k.label,
              key: ValueKey('add_social_${k.key}'),
              icon: LucideIcons.plus,
              onTap: () =>
                  setState(() => _d.social[k.key] = TextEditingController()),
            ),
      ],
    ),
    const SizedBox(height: 12),
  ];
}

/// What a number told, and a way to put it into the form.
class _FoundBox extends StatelessWidget {
  final PhoneLookup r;
  final bool filled;
  final VoidCallback onFill;
  final VoidCallback onAllow;
  final VoidCallback onClose;

  const _FoundBox(
    this.r, {
    required this.filled,
    required this.onFill,
    required this.onAllow,
    required this.onClose,
  });

  Widget _line(IconData icon, String text, [Color color = AppColors.ink2]) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: AppIcon.s16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Txt(text, color: color, size: AppText.label),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
    decoration: BoxDecoration(
      color: AppColors.even,
      borderRadius: BorderRadius.circular(AppRadius.tile),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Txt.b([bn(r.phone), ?r.operator].join(' · '))),
            IconTap(
              LucideIcons.x,
              label: 'বন্ধ করুন',
              color: AppColors.ink3,
              onTap: onClose,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in r.sameNumber)
                _line(
                  LucideIcons.triangleAlert,
                  'এই নম্বর বৃক্ষে আগে থেকেই ${bnGenitive(p.name)}',
                  AppColors.red,
                ),
              if (r.contactName.isNotEmpty)
                _line(LucideIcons.contact, 'ফোনের কন্টাক্টে: ${r.contactName}'),
              for (final n in r.phones)
                _line(LucideIcons.smartphone, 'আরেক নম্বর: ${bn(n)}'),
              for (final e in r.emails) _line(LucideIcons.mail, e),
              for (final MapEntry(:key, :value) in r.social.entries)
                if (socialKind(key) case final k?)
                  _line(
                    LucideIcons.atSign,
                    r.apps.contains(key)
                        ? '${k.label} চালু আছে'
                        : '${k.label}: ${socialShown(key, value)}',
                  ),
              if (r.place.isNotEmpty) _line(LucideIcons.mapPin, r.place),
              if (r.job.isNotEmpty) _line(LucideIcons.briefcase, r.job),
              if (r.birth ?? r.birthDay case final b?)
                _line(
                  LucideIcons.cake,
                  'জন্মদিন: ${b.length > 5 ? bnFullDate(b) : bnDayMonth(b)}',
                ),
              if (r.photo != null) _line(LucideIcons.image, 'কন্টাক্টের ছবি'),
              if (r.denied)
                _line(
                  LucideIcons.lock,
                  'কন্টাক্ট দেখার অনুমতি দিলে নাম, ইমেইল, ঠিকানা আর ছবি নিজে থেকে বসানো যাবে।',
                )
              else if (hasContacts && r.contactName.isEmpty)
                _line(LucideIcons.info, 'ফোনের কন্টাক্টে এই নম্বর নেই।'),
              if (r.denied || r.useful) ...[
                const SizedBox(height: 12),
                AppButton(
                  r.denied
                      ? 'অনুমতি দিন'
                      : filled
                      ? 'ফর্মে বসানো হয়েছে'
                      : 'সব ফর্মে বসান',
                  key: const ValueKey('fill'),
                  kind: ButtonKind.onTint,
                  small: true,
                  onTap: r.denied
                      ? onAllow
                      : filled
                      ? null
                      : onFill,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
