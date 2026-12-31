import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/api.dart';
import '../data/session.dart';
import '../data/store.dart';
import '../platform.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../widgets/code_field.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';
import 'auth_screen.dart' show isPin;
import '../sheets/tree_file_sheets.dart';
import 'guide_screen.dart';
import 'home_shell.dart';
import 'members_screen.dart';
import 'tree_screen.dart' show pickSelf;

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final session = context.read<Session>();
    final store = context.read<Store>();
    if (store.pending > 0) await store.sync();
    if (!context.mounted || !session.signedIn) return;
    final unsent = store.pending + store.refused;
    final ok = await confirm(
      context,
      title: 'লগআউট করবেন?',
      detail: unsent == 0
          ? 'সব তথ্য সার্ভারে আছে। আবার লগইন করলে ফিরে পাবেন।'
          : '${bn(unsent)}টি তথ্য সার্ভারে যায়নি। লগআউট করলে সেগুলো হারিয়ে যাবে।',
      action: 'লগআউট',
      danger: unsent > 0,
    );
    if (!ok) return;
    await session.logout();
    await store.detach();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final session = context.read<Session>();
    final store = context.read<Store>();
    final done = await showAppSheet<bool>(
      context,
      (_) => _PinForm(
        title: 'অ্যাকাউন্ট মুছুন',
        detail:
            'আপনার নিজের বৃক্ষ আর তার সব ছবি সার্ভার থেকে চিরতরে মুছে যাবে, যাঁরা কোড দিয়ে যোগ দিয়েছেন তাঁদের কাছ থেকেও। '
            'এই নম্বরে আমাদের অন্য অ্যাপ চালালে সেখানকার তথ্যও মুছবে। আর ফেরানো যাবে না।',
        action: 'চিরতরে মুছুন',
        danger: true,
        submit: (current, _) => session.deleteAccount(current),
      ),
    );
    if (done == true) await store.detach();
  }

  Future<void> _reset(BuildContext context) async {
    final store = context.read<Store>();
    // An undo still on offer would bring a deleted record back.
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    final done = await showAppSheet<bool>(
      context,
      (_) => _ResetForm(store),
      locked: true,
    );
    if (done != true) return;
    showToast(messenger, 'সব তথ্য মুছে গেছে। নতুন করে শুরু করুন।');
  }

  Future<void> _changePin(BuildContext context) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final done = await showAppSheet<bool>(
      context,
      (_) => _PinForm(
        title: 'পিন বদলান',
        detail: 'অন্য ডিভাইসে লগইন থাকলে সেগুলো বেরিয়ে যাবে।',
        action: 'পিন বদলান',
        askNew: true,
        submit: session.changePin,
      ),
    );
    if (done == true) showToast(messenger, 'পিন বদলানো হয়েছে');
  }

  Future<void> _drop(BuildContext context) async {
    final store = context.read<Store>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      title: 'না-নেওয়া তথ্য বাদ দেবেন?',
      detail:
          '${bn(store.refused)}টি বদল মুছে যাবে, সার্ভারে যেমন আছে তেমনই থাকবে।',
      action: 'বাদ দিন',
      danger: true,
    );
    if (ok) await ask(messenger, store.dropRefused);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final account = context.watch<Session>().account;
    final when = s.syncedAt;
    final syncing = s.status == SyncStatus.syncing;
    return PageList(
      width: 640,
      children: [
        TabTitle('সেটিং', bn(account?.phone ?? '')),
        const Txt.b('বৃক্ষ', size: AppText.section),
        const SizedBox(height: 6),
        RowList(
          rows: [
            LedgerRow(
              key: const ValueKey('members'),
              leading: const IconTile(LucideIcons.usersRound),
              title: 'কারা আছেন',
              detail: s.isOwner
                  ? s.members.length > 1
                        ? '${bn(s.members.length)} জন এই বৃক্ষ দেখেন'
                        : 'আত্মীয়দের কোড দিয়ে যোগ করুন'
                  : s.canEdit
                  ? 'আপনি দেখতে ও বদলাতে পারেন'
                  : 'আপনি শুধু দেখতে পারেন',
              trailing: rowArrow,
              onTap: () => openPage(context, const MembersScreen()),
            ),
            if (s.graph.real.isNotEmpty)
              LedgerRow(
                key: const ValueKey('self'),
                leading: const IconTile(LucideIcons.user),
                title: 'বৃক্ষে আপনি কে',
                detail: s.me == null
                    ? 'এখনো বাছা হয়নি'
                    : '${honorOf(s.me!)}${s.me!.name}',
                trailing: rowArrow,
                onTap: () => pickSelf(context),
              ),
            if (s.canEdit) ...[
              LedgerRow(
                key: const ValueKey('import'),
                leading: const IconTile(LucideIcons.fileInput),
                title: 'ফাইল থেকে আনুন',
                detail: 'অন্য অ্যাপ বা আগের কপি থেকে',
                trailing: rowArrow,
                onTap: () => openImportSheet(context),
              ),
              if (s.graph.real.isNotEmpty)
                LedgerRow(
                  key: const ValueKey('export'),
                  leading: const IconTile(LucideIcons.fileOutput),
                  title: 'ফাইলে রাখুন',
                  detail: 'পুরো বৃক্ষ, ছবিসহ',
                  trailing: rowArrow,
                  onTap: () => openExportSheet(context),
                ),
            ],
          ],
        ),
        const SectionTitle('সাহায্য'),
        RowList(
          rows: [
            _Item(
              LucideIcons.circleQuestionMark,
              'কীভাবে ব্যবহার করবেন',
              () => openPage(context, const GuideScreen()),
              key: const ValueKey('guide'),
            ),
          ],
        ),
        const SectionTitle('সার্ভারে রাখা'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LedgerRow(
              leading: IconTile(
                s.pending + s.refused == 0
                    ? LucideIcons.cloudCheck
                    : LucideIcons.cloudUpload,
              ),
              title: syncing
                  ? 'মিলিয়ে নেওয়া হচ্ছে…'
                  : s.pending == 0
                  ? 'সব তথ্য সার্ভারে আছে'
                  : '${bn(s.pending)}টি তথ্য পাঠানো বাকি',
              detail:
                  s.syncError ??
                  (when == null
                      ? 'এখনো মেলানো হয়নি'
                      : 'শেষবার ${ago(ymd(when), s.today)}, '
                            '${bn(TimeOfDay.fromDateTime(when).format(context))}'),
              trailing: IconTap(
                LucideIcons.refreshCw,
                label: 'এখনই মিলিয়ে নিন',
                onTap: syncing ? null : s.sync,
              ),
            ),
            if (s.refused > 0) ...[
              const SizedBox(height: 12),
              NoteBox(
                tone: Tone.warn,
                icon: LucideIcons.triangleAlert,
                title: '${bn(s.refused)}টি তথ্য সার্ভার নেয়নি',
                detail:
                    'তথ্যগুলো এই $deviceNameে আছে। অ্যাপ আপডেট করে আবার পাঠান।',
              ),
              const SizedBox(height: 8),
              AppButton(
                'আবার পাঠান',
                kind: ButtonKind.soft,
                onTap: s.retryRefused,
              ),
              const SizedBox(height: 8),
              AppButton(
                'বদলগুলো বাদ দিন',
                kind: ButtonKind.danger,
                onTap: () => _drop(context),
              ),
            ],
          ],
        ),
        const SectionTitle('অ্যাকাউন্ট'),
        RowList(
          rows: [
            _Item(
              LucideIcons.lockKeyhole,
              'পিন বদলান',
              () => _changePin(context),
            ),
            _Item(LucideIcons.logOut, 'লগআউট', () => _logout(context)),
            if (s.isOwner)
              _Item(
                LucideIcons.rotateCcw,
                'সব তথ্য মুছে রিসেট',
                () => _reset(context),
                key: const ValueKey('reset'),
                color: AppColors.red,
              ),
            _Item(
              LucideIcons.trash2,
              'অ্যাকাউন্ট মুছুন',
              () => _deleteAccount(context),
              color: AppColors.red,
            ),
          ],
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _Item(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.color = AppColors.ink,
  });

  @override
  Widget build(BuildContext context) => LedgerRow(
    leading: IconTile(
      icon,
      fg: color == AppColors.ink ? AppColors.ink2 : color,
    ),
    title: label,
    color: color,
    trailing: rowArrow,
    onTap: onTap,
  );
}

/// Asks before deleting everything, then shows how far it is.
class _ResetForm extends StatefulWidget {
  final Store store;

  const _ResetForm(this.store);

  @override
  State<_ResetForm> createState() => _ResetFormState();
}

class _ResetFormState extends State<_ResetForm> {
  /// Null until it is started.
  double? _done;
  String? _error;

  Future<void> _start() async {
    setState(() {
      _done = 0;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      await widget.store.reset((v) {
        if (mounted) setState(() => _done = v);
      });
      // Long enough to see the bar fill.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) nav.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _done = null;
        _error = e is ApiException
            ? e.message
            : 'রিসেট করতে সমস্যা হয়েছে। আবার চেষ্টা করুন।';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _done;
    return PopScope(
      canPop: done == null || done == 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: done == null ? _ask() : _progress(done),
      ),
    );
  }

  List<Widget> _ask() => [
    const Txt.b('সব তথ্য মুছে ফেলবেন?', size: AppText.display),
    const SizedBox(height: 6),
    const Txt(
      'বৃক্ষের সব মানুষ, তাঁদের তথ্য আর ছবি মুছে গিয়ে অ্যাপ একদম নতুনের মতো '
      'হয়ে যাবে। যাঁরা কোড দিয়ে যোগ দিয়েছেন তাঁদের কাছ থেকেও মুছবে। '
      'আর ফেরানো যাবে না।',
      color: AppColors.ink2,
      height: 1.45,
    ),
    const SizedBox(height: 10),
    const Txt(
      'আপনার অ্যাকাউন্ট, মোবাইল নম্বর আর পিন আগের মতোই থাকবে।',
      color: AppColors.ink2,
      height: 1.45,
    ),
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Txt(_error!, color: AppColors.red, height: 1.4),
      ),
    const SizedBox(height: 24),
    Row(
      children: [
        Expanded(
          child: AppButton(
            'না, থাক',
            key: const ValueKey('reset_no'),
            kind: ButtonKind.soft,
            onTap: () => Navigator.pop(context, false),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppButton(
            'হ্যাঁ, মুছুন',
            key: const ValueKey('reset_yes'),
            kind: ButtonKind.destroy,
            onTap: _start,
          ),
        ),
      ],
    ),
  ];

  List<Widget> _progress(double done) => [
    Txt.b(
      done < 1 ? 'তথ্য মোছা হচ্ছে…' : 'সব মুছে গেছে',
      size: AppText.display,
    ),
    const SizedBox(height: 6),
    Txt(
      done < 1
          ? 'শেষ না হওয়া পর্যন্ত অ্যাপ বন্ধ করবেন না।'
          : 'এখন নতুন করে শুরু করতে পারবেন।',
      color: AppColors.ink2,
      height: 1.45,
    ),
    const SizedBox(height: 24),
    TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: done * 100),
      duration: const Duration(milliseconds: 350),
      builder: (_, percent, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProgressBar(percent: percent, color: AppColors.green),
          const SizedBox(height: 10),
          Txt('${bn(percent.round())}%', align: TextAlign.center),
        ],
      ),
    ),
    const SizedBox(height: 16),
  ];
}

/// Asks for the current PIN, and the new one when changing it.
class _PinForm extends StatefulWidget {
  final String title;
  final String detail;
  final String action;
  final bool askNew;
  final bool danger;
  final Future<void> Function(String current, String next) submit;

  const _PinForm({
    required this.title,
    required this.detail,
    required this.action,
    this.askNew = false,
    this.danger = false,
    required this.submit,
  });

  @override
  State<_PinForm> createState() => _PinFormState();
}

class _PinFormState extends State<_PinForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = !isPin(_current.text)
        ? 'বর্তমান ৬ সংখ্যার পিন লিখুন'
        : widget.askNew && !isPin(_next.text)
        ? 'নতুন পিন ৬ সংখ্যার হতে হবে'
        : widget.askNew && bnToEn(_next.text) != bnToEn(_again.text)
        ? 'দুবার লেখা নতুন পিন এক নয়'
        : null;
    setState(() => _error = error);
    if (error != null) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await widget.submit(bnToEn(_current.text), bnToEn(_next.text));
      if (mounted) nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetTitle(widget.title),
      const SizedBox(height: 6),
      Txt(widget.detail, color: AppColors.ink2, height: 1.45),
      const SizedBox(height: 16),
      RowList(
        rows: [
          _field('বর্তমান পিন', _current),
          if (widget.askNew) ...[
            _field('নতুন পিন', _next),
            _field('আবার লিখুন', _again),
          ],
        ],
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Txt(_error!, color: AppColors.red),
        ),
      const SizedBox(height: 20),
      AppButton(
        widget.action,
        kind: widget.danger ? ButtonKind.destroy : ButtonKind.primary,
        busy: _busy,
        onTap: _submit,
      ),
    ],
  );

  Widget _field(String label, TextEditingController c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: CodeField(label, c),
  );
}
