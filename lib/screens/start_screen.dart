import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/session.dart';
import '../data/store.dart';
import '../models.dart';
import '../platform.dart';
import '../sheets/join_sheet.dart';
import '../sheets/tree_file_sheets.dart';
import '../theme.dart';
import '../util/tree_edit.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';

/// While a new sign-in's tree is being fetched.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  Future<void> _leave(BuildContext context) async {
    final store = context.read<Store>();
    await context.read<Session>().logout();
    await store.detach();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final stuck =
        s.status == SyncStatus.offline || s.status == SyncStatus.failed;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppMark(size: 60),
              const SizedBox(height: 24),
              if (stuck) ...[
                Txt(
                  s.syncError ?? 'আপনার বৃক্ষ আনা গেল না।',
                  align: TextAlign.center,
                  height: 1.45,
                ),
                const SizedBox(height: 16),
                AppButton(
                  'আবার চেষ্টা করুন',
                  key: const ValueKey('retry'),
                  small: true,
                  onTap: s.sync,
                ),
                const SizedBox(height: 8),
                LinkText('লগআউট', onTap: () => _leave(context)),
              ] else ...[
                const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(height: 12),
                const Txt('আপনার বৃক্ষ আনা হচ্ছে…', color: AppColors.ink2),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The first page of an empty tree: begin one with oneself, or go into a
/// relative's with their code.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  final _name = TextEditingController();
  final _keys = FocusNode();
  String? _gender;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _keys.dispose();
    super.dispose();
  }

  Future<void> _begin() async {
    if (_busy) return;
    final name = _name.text.trim();
    final error = name.isEmpty
        ? 'আপনার নাম লিখুন'
        : _gender == null
        ? 'পুরুষ না নারী, বেছে নিন'
        : null;
    setState(() => _error = error);
    if (error != null) return;
    setState(() => _busy = true);
    final s = context.read<Store>();
    final me = Relative(id: newRelativeId(), name: name, gender: _gender!);
    // Saying who one is first keeps this page until both are done.
    await s.setSelf(me.id);
    await s.apply(TreeEditor(s.graph.all)..add(me));
  }

  @override
  Widget build(BuildContext context) {
    final page = ListView(
      shrinkWrap: isDesktop,
      padding: isDesktop
          ? const EdgeInsets.symmetric(vertical: 32)
          : const EdgeInsets.fromLTRB(24, 40, 24, 32),
      children: [
        const Align(alignment: Alignment.centerLeft, child: AppMark(size: 60)),
        const SizedBox(height: 20),
        const Txt.b(
          'নিজেকে দিয়ে শুরু করুন',
          size: AppText.pageTitle,
          height: 1.25,
        ),
        const SizedBox(height: 4),
        const Txt(
          'এরপর বাবা, মা, ভাই-বোন একে একে যোগ করবেন। কে আপনার কী হন, অ্যাপ নিজেই বলে দেবে।',
          size: AppText.bodyLg,
          color: AppColors.ink2,
          height: 1.45,
        ),
        const SizedBox(height: 24),
        FieldRow(
          'আপনার নাম',
          _name,
          key: const ValueKey('start_name'),
          hint: 'পুরো নাম',
          max: 120,
        ),
        const SizedBox(height: 12),
        Segmented<String?>(
          options: const [('m', 'পুরুষ'), ('f', 'নারী')],
          value: _gender,
          onChanged: (v) => setState(() => _gender = v),
        ),
        FormError(_error),
        AppButton(
          'বৃক্ষ শুরু করুন',
          key: const ValueKey('start'),
          busy: _busy,
          onTap: _begin,
        ),
        const SizedBox(height: 32),
        const Divider(height: 1),
        const SizedBox(height: 8),
        LedgerRow(
          key: const ValueKey('join'),
          leading: const IconTile(LucideIcons.keyRound, fg: AppColors.green),
          title: 'কোড দিয়ে যোগ দিন',
          detail:
              'কোনো আত্মীয় আগেই বৃক্ষ তৈরি করে থাকলে তাঁর কাছ থেকে কোড নিন।',
          trailing: rowArrow,
          onTap: () => openJoinSheet(context),
        ),
        LedgerRow(
          key: const ValueKey('import'),
          leading: const IconTile(LucideIcons.fileInput, fg: AppColors.green),
          title: 'ফাইল থেকে আনুন',
          detail: 'অন্য অ্যাপ থেকে বৃক্ষের ফাইল নামিয়ে থাকলে সেটি দিন।',
          trailing: rowArrow,
          onTap: () => openImportSheet(context),
        ),
      ],
    );
    return Scaffold(
      body: isDesktop
          ? EnterScope(
              focusNode: _keys,
              child: Center(child: SizedBox(width: 440, child: page)),
            )
          : SafeArea(child: page),
    );
  }
}
