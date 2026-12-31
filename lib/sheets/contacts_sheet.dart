import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/contacts.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';

/// A number out of the phone's contacts.
Future<String?> pickNumber(BuildContext context, {String name = ''}) =>
    showAppSheet<String>(context, (_) => _NumberSheet(name));

class _NumberSheet extends StatefulWidget {
  final String name;

  const _NumberSheet(this.name);

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late final _q = TextEditingController(text: widget.name);
  List<({String name, String phone})>? _all;
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ok = await contactsAllowed();
    final all = ok ? await allNumbers() : null;
    if (!mounted) return;
    setState(() {
      _denied = !ok;
      _all = all;
      // Nobody by the name typed in the form: start from everyone.
      if (all != null && _found(all).isEmpty) _q.clear();
    });
  }

  List<({String name, String phone})> _found(
    List<({String name, String phone})> all,
  ) {
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return all;
    final digits = bnToEn(q).replaceAll(RegExp('[^0-9]'), '');
    return [
      for (final c in all)
        if (c.name.toLowerCase().contains(q) ||
            (digits.isNotEmpty &&
                c.phone.replaceAll(RegExp('[^0-9]'), '').contains(digits)))
          c,
    ];
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final found = all == null
        ? const <({String name, String phone})>[]
        : _found(all);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTitle('কন্টাক্ট থেকে নিন'),
        const SizedBox(height: 8),
        if (_denied) ...[
          const Txt(
            'ফোনের কন্টাক্ট দেখার অনুমতি নেই। সেটিং থেকে অনুমতি দিয়ে ফিরে আসুন।',
            color: AppColors.ink2,
            height: 1.45,
          ),
          const SizedBox(height: 20),
          AppButton(
            'সেটিং খুলুন',
            kind: ButtonKind.soft,
            onTap: openContactSettings,
          ),
          const SizedBox(height: 8),
          AppButton('আবার দেখুন', onTap: _load),
        ] else ...[
          FieldRow(
            null,
            _q,
            hint: 'নাম বা নম্বর',
            icon: LucideIcons.search,
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.45,
            child: all == null
                ? const Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : found.isEmpty
                ? const EmptyLine('কোনো কন্টাক্ট পাওয়া যায়নি।')
                : ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (_, i) => LedgerRow(
                      leading: const IconTile(LucideIcons.user, size: 40),
                      title: found[i].name,
                      detail: bn(found[i].phone),
                      onTap: () => Navigator.pop(context, found[i].phone),
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}
