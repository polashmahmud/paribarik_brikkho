import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/api.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';

/// Goes into a relative's tree with the code they sent.
Future<void> openJoinSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  // Joining takes away the page this was opened from.
  final store = context.read<Store>();
  final done = await showAppSheet<bool>(context, (_) => _JoinForm(store));
  if (done == true) showToast(messenger, 'আপনি এখন এই বৃক্ষে আছেন');
}

class _JoinForm extends StatefulWidget {
  final Store store;

  const _JoinForm(this.store);

  @override
  State<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends State<_JoinForm> {
  final _code = TextEditingController();
  late final _hasOwn =
      widget.store.isOwner && widget.store.graph.real.isNotEmpty;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (_busy) return;
    if (_code.text.trim().isEmpty) {
      return setState(() => _error = 'কোডটি লিখুন');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      await widget.store.join(_code.text.trim());
      if (mounted) nav.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetHead(
        'কোড দিয়ে যোগ দিন',
        'বৃক্ষের মালিক সেটিং-এর “কারা আছেন” পাতায় কোডটি পাবেন।',
      ),
      FieldRow(
        'কোড',
        _code,
        key: const ValueKey('join_code'),
        hint: 'ABCDE-FGH23',
        max: 20,
      ),
      if (_hasOwn) ...[
        const SizedBox(height: 10),
        const Txt.sub(
          'আপনার নিজের বৃক্ষ সার্ভারে থাকবে। এই বৃক্ষ ছেড়ে দিলে সেটি আবার ফিরে পাবেন।',
          size: AppText.label,
          height: 1.4,
        ),
      ],
      FormError(_error),
      AppButton(
        'যোগ দিন',
        key: const ValueKey('join_ok'),
        busy: _busy,
        onTap: _join,
      ),
    ],
  );
}
