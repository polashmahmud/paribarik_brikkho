import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../platform.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../widgets/parts.dart';
import '../widgets/person_parts.dart';
import '../widgets/row_parts.dart';

/// Whether [q] is in a name, a kinship word or, as digits, a number.
bool personMatches(Relative p, String rel, String q) {
  if (q.isEmpty) return true;
  final low = q.toLowerCase();
  if ([p.name, p.nick, rel].any((x) => x.toLowerCase().contains(low))) {
    return true;
  }
  String digits(String s) => bnToEn(s).replaceAll(RegExp('[^0-9]'), '');
  final d = digits(q);
  return d.isNotEmpty && p.phones.any((n) => digits(n).contains(d));
}

/// Picks one of [people]; gives their id.
Future<String?> pickPerson(
  BuildContext context, {
  required String title,
  String? detail,
  required List<Relative> people,
  required TreeLook look,
  IconData icon = LucideIcons.chevronRight,
}) => showAppSheet<String>(
  context,
  (_) => _PeopleSheet(title, detail, people, look, icon),
);

class _PeopleSheet extends StatefulWidget {
  final String title;
  final String? detail;
  final List<Relative> people;
  final TreeLook look;
  final IconData icon;

  const _PeopleSheet(
    this.title,
    this.detail,
    this.people,
    this.look,
    this.icon,
  );

  @override
  State<_PeopleSheet> createState() => _PeopleSheetState();
}

class _PeopleSheetState extends State<_PeopleSheet> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final look = widget.look;
    final found = [
      for (final p in widget.people)
        if (personMatches(p, look.rel(p.id), q)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(widget.title),
        if (widget.detail != null) ...[
          const SizedBox(height: 4),
          Txt(widget.detail!, color: AppColors.ink2, height: 1.4),
        ],
        const SizedBox(height: 8),
        FieldRow(
          null,
          _q,
          key: const ValueKey('people_q'),
          hint: 'নাম বা সম্পর্ক, যেমন: মামা',
          icon: LucideIcons.search,
          onChanged: (_) => setState(() {}),
        ),
        // As tall whatever is found, so the sheet does not jump about.
        SizedBox(
          height: MediaQuery.sizeOf(context).height * (isDesktop ? 0.5 : 0.45),
          child: found.isEmpty
              ? const EmptyLine('কাউকে পাওয়া যায়নি।')
              : ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (_, i) => PersonRow(
                    found[i],
                    key: ValueKey('pick_${found[i].id}'),
                    detail: look.line(found[i]),
                    onTap: () => Navigator.pop(context, found[i].id),
                    trailing: [
                      Icon(
                        widget.icon,
                        size: AppIcon.s18,
                        color: AppColors.ink3,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
