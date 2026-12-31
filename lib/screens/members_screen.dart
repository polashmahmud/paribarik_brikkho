import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/api.dart';
import '../data/store.dart';
import '../models.dart';
import '../services/save_picture.dart';
import '../sheets/join_sheet.dart';
import '../sheets/people_sheet.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';

/// "ABCDEFGH23" as people read it out.
String prettyCode(String code) =>
    code.length == 10 ? '${code.substring(0, 5)}-${code.substring(5)}' : code;

/// What to call an account: who it is in the tree, else its number.
String memberName(Store s, Member m) {
  final p = s.graph[m.selfId];
  if (p != null && !p.placeholder) return '${honorOf(p)}${p.name}';
  if (m.name.isNotEmpty) return m.name;
  if (m.phone != null) return bn(m.phone!);
  return m.role == Role.owner ? 'বৃক্ষের মালিক' : 'একজন সদস্য';
}

String roleName(Role r) => switch (r) {
  Role.owner => 'মালিক',
  Role.editor => 'দেখতে ও বদলাতে পারেন',
  Role.viewer => 'শুধু দেখতে পারেন',
};

/// The accounts that share this tree, and the code that lets others in.
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  bool _busy = false;

  /// One thing at a time, saying so when the server says no.
  Future<bool> _do(Future<void> Function() what, String done) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      return await ask(ScaffoldMessenger.of(context), what, done: done);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renew(Store s) async {
    if (s.code != null) {
      final ok = await confirm(
        context,
        title: 'নতুন কোড নেবেন?',
        detail: 'আগের কোডে আর কেউ যোগ দিতে পারবে না। যাঁরা আছেন তাঁরা থাকবেন।',
        action: 'নতুন কোড নিন',
      );
      if (!ok) return;
    }
    await _do(s.renewCode, 'নতুন কোড তৈরি হয়েছে');
  }

  Future<void> _stop(Store s) async {
    final ok = await confirm(
      context,
      title: 'কোড বন্ধ করবেন?',
      detail: 'নতুন কেউ আর যোগ দিতে পারবে না। যাঁরা আছেন তাঁরা থাকবেন।',
      action: 'বন্ধ করুন',
    );
    if (ok) await _do(s.removeCode, 'কোড বন্ধ করা হয়েছে');
  }

  Future<void> _leave(Store s) async {
    final nav = Navigator.of(context);
    final ok = await confirm(
      context,
      title: 'বৃক্ষ ছেড়ে যাবেন?',
      detail: 'এই বৃক্ষ আর দেখতে পাবেন না, আপনার নিজের বৃক্ষে ফিরে যাবেন। আবার আসতে মালিকের কোড লাগবে।',
      action: 'ছেড়ে যান',
      danger: true,
    );
    if (!ok) return;
    if (await _do(s.leave, 'আপনি নিজের বৃক্ষে ফিরেছেন') && mounted) {
      nav.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    return SubPage(
      title: 'কারা আছেন',
      children: [
        if (s.isOwner) ...[_code(s), const SizedBox(height: 8)],
        SectionTitle(
          'এই বৃক্ষ যাঁরা দেখেন',
          count: '${bn(s.members.length)} জন',
          first: !s.isOwner,
        ),
        for (final m in s.members) _row(s, m),
        const SizedBox(height: 28),
        const Divider(height: 1),
        const SizedBox(height: 8),
        if (!s.isOwner)
          LedgerRow(
            key: const ValueKey('leave'),
            leading: const IconTile(LucideIcons.logOut, fg: AppColors.red),
            title: 'বৃক্ষ ছেড়ে যান',
            detail: 'নিজের বৃক্ষে ফিরে যাবেন',
            color: AppColors.red,
            onTap: _busy ? null : () => _leave(s),
          )
        else
          LedgerRow(
            key: const ValueKey('join'),
            leading: const IconTile(LucideIcons.keyRound),
            title: 'অন্য বৃক্ষে যোগ দিন',
            detail: 'আত্মীয়ের পাঠানো কোড থাকলে',
            trailing: rowArrow,
            onTap: _busy
                ? null
                : () async {
                    final nav = Navigator.of(context);
                    await openJoinSheet(context);
                    if (mounted && !s.isOwner) {
                      nav.popUntil((r) => r.isFirst);
                    }
                  },
          ),
      ],
    );
  }

  Widget _code(Store s) {
    final code = s.code;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.posSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Txt.b('আত্মীয়দের যোগ করুন', size: AppText.section),
          const SizedBox(height: 4),
          const Txt(
            'যাঁর কাছে কোড থাকবে তিনি নিজের মোবাইল নম্বরে লগইন করে এই বৃক্ষ, সবার নম্বর আর ছবি দেখতে পাবেন। তাই শুধু আপনজনকে দিন।',
            color: AppColors.ink2,
            height: 1.45,
          ),
          const SizedBox(height: 14),
          if (code == null)
            AppButton(
              'কোড তৈরি করুন',
              key: const ValueKey('make_code'),
              small: true,
              busy: _busy,
              onTap: () => _renew(s),
            )
          else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SelectableText(
                prettyCode(code),
                key: const ValueKey('code'),
                style: const TextStyle(
                  fontSize: 32,
                  letterSpacing: 2,
                  color: AppColors.green,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton(
                  'পাঠান',
                  key: const ValueKey('send_code'),
                  icon: LucideIcons.share2,
                  small: true,
                  onTap: () => shareText(
                    'আমাদের পারিবারিক বৃক্ষ দেখতে “পারিবারিক বৃক্ষ” অ্যাপে '
                    'নিজের মোবাইল নম্বরে অ্যাকাউন্ট খুলুন, তারপর '
                    '“কোড দিয়ে যোগ দিন” চেপে এই কোডটি লিখুন: ${prettyCode(code)}',
                  ),
                ),
                AppButton(
                  'কপি',
                  key: const ValueKey('copy_code'),
                  icon: LucideIcons.copy,
                  kind: ButtonKind.onTint,
                  small: true,
                  onTap: () =>
                      copyText(context, prettyCode(code), 'কোড কপি হয়েছে'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              children: [
                LinkText(
                  'নতুন কোড',
                  key: const ValueKey('new_code'),
                  onTap: () => _renew(s),
                ),
                LinkText(
                  'কোড বন্ধ করুন',
                  key: const ValueKey('stop_code'),
                  onTap: () => _stop(s),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(Store s, Member m) {
    final p = s.graph[m.selfId];
    final open = s.isOwner && m.id != null;
    final name = memberName(s, m);
    final phone = m.phone == null ? '' : bn(m.phone!);
    return LedgerRow(
      key: ValueKey('member_${m.id ?? 'owner'}'),
      leading: p == null || p.placeholder
          ? const IconTile(LucideIcons.user)
          : PersonAvatar(p),
      title: m.me ? '$name (আপনি)' : name,
      detail: [
        roleName(m.role),
        if (phone.isNotEmpty && phone != name) phone,
      ].join(' · '),
      trailing: open ? rowArrow : null,
      onTap: open
          ? () => showAppSheet<void>(context, (_) => _MemberSheet(s, m.id!))
          : null,
    );
  }
}

/// What one member may do, and who they are in the tree. For the owner.
class _MemberSheet extends StatefulWidget {
  final Store store;
  final int id;

  const _MemberSheet(this.store, this.id);

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  bool _busy = false;
  String? _error;

  Store get _s => widget.store;

  Future<bool> _do(Future<void> Function() what) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await what();
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
    return error == null;
  }

  Future<void> _link(Member m) async {
    final id = await pickPerson(
      context,
      title: 'বৃক্ষে তিনি কে?',
      people: _s.graph.real.toList()..sort(byBirth),
      look: TreeLook(_s.graph, _s.kin, _s.today),
      icon: LucideIcons.check,
    );
    if (id != null) await _do(() => _s.setMemberSelf(m, id));
  }

  Future<void> _remove(Member m) async {
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      title: '${memberName(_s, m)}-কে সরাবেন?',
      detail: 'তিনি আর এই বৃক্ষ দেখতে পাবেন না। কোডটিও বদলে যাবে, যাতে পুরোনো কোডে আবার ঢুকতে না পারেন। বৃক্ষ থেকে কেউ মুছবে না।',
      action: 'সরিয়ে দিন',
      danger: true,
    );
    if (ok && await _do(() => _s.removeMember(m)) && mounted) {
      nav.pop();
      showToast(messenger, 'সরিয়ে দেওয়া হয়েছে');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) {
      final m = _s.members.where((m) => m.id == widget.id).firstOrNull;
      // They left while this was open.
      if (m == null) return const EmptyLine('তিনি আর এই বৃক্ষে নেই।');
      final p = _s.graph[m.selfId];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHead(memberName(_s, m), bn(m.phone ?? '')),
          const FieldTitle('কী করতে পারবেন'),
          Segmented<Role>(
            options: const [
              (Role.viewer, 'শুধু দেখবেন'),
              (Role.editor, 'বদলাতেও পারবেন'),
            ],
            value: m.role,
            onChanged: (r) {
              if (r != m.role) _do(() => _s.setRole(m, r));
            },
          ),
          const SizedBox(height: 8),
          LedgerRow(
            key: const ValueKey('member_link'),
            leading: p == null
                ? const IconTile(LucideIcons.user)
                : PersonAvatar(p),
            title: p == null ? 'বৃক্ষে তিনি কে?' : p.name,
            detail: p == null
                ? 'বেছে দিলে সম্পর্কের নাম তাঁর জায়গা থেকে দেখাবে'
                : 'অন্য কেউ হলে চেপে বদলান',
            trailing: rowArrow,
            onTap: _busy ? null : () => _link(m),
          ),
          FormError(_error),
          AppButton(
            'বৃক্ষ থেকে সরিয়ে দিন',
            key: const ValueKey('member_remove'),
            kind: ButtonKind.danger,
            busy: _busy,
            onTap: () => _remove(m),
          ),
        ],
      );
    },
  );
}
