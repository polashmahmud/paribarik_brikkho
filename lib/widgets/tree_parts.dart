import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../platform.dart';
import '../theme.dart';
import '../util/kinship.dart';
import 'parts.dart';
import 'person_parts.dart';

const _face = 46.0;

/// How many cards go side by side.
int get cardsInRow => isDesktop ? 5 : 3;

/// Cards in rows, each row as tall as its tallest.
class CardGrid extends StatelessWidget {
  final List<Widget> cards;

  const CardGrid(this.cards, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = cardsInRow;
    return Column(
      children: [
        for (var i = 0; i < cards.length; i += n)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = i; c < i + n; c++) ...[
                    if (c > i) const SizedBox(width: 8),
                    Expanded(
                      child: c < cards.length ? cards[c] : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The line between the generations.
class TreeLine extends StatelessWidget {
  const TreeLine({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(width: 2, height: 22, color: const Color(0xFFC9D8CF)),
  );
}

/// One person on the tree: face, name, the kinship word and their years.
class PersonCard extends StatelessWidget {
  final Relative person;
  final TreeLook look;
  final VoidCallback? onTap;

  /// The one in the middle, among their brothers and sisters.
  final bool on;

  /// Says that there are parents above.
  final bool up;

  const PersonCard(
    this.person, {
    super.key,
    required this.look,
    this.onTap,
    this.on = false,
    this.up = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = person;
    final rel = look.rel(p.id);
    final body = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      decoration: BoxDecoration(
        color: p.placeholder ? null : AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: on ? Border.all(color: AppColors.green, width: 2) : null,
        boxShadow: p.placeholder ? null : AppColors.shadow,
      ),
      child: Stack(
        children: [
          Column(
            children: [
              Center(child: PersonAvatar(p, size: _face)),
              const SizedBox(height: 8),
              Txt.b(
                relativeName(p),
                size: AppText.label,
                color: p.placeholder ? AppColors.ink2 : AppColors.ink,
                align: TextAlign.center,
                maxLines: 2,
                height: 1.3,
              ),
              const SizedBox(height: 2),
              if (p.placeholder)
                const Txt.sub(
                  'নাম জানা নেই',
                  align: TextAlign.center,
                  maxLines: 1,
                )
              else ...[
                if (rel.isNotEmpty)
                  Txt.sub(
                    rel,
                    color: AppColors.green,
                    align: TextAlign.center,
                    maxLines: 1,
                  ),
                Txt.sub(look.life(p), align: TextAlign.center, maxLines: 1),
              ],
            ],
          ),
          if (up && (p.fatherId != null || p.motherId != null))
            const Positioned(
              top: 0,
              right: 0,
              child: Icon(
                LucideIcons.chevronsUp,
                size: AppIcon.s14,
                color: AppColors.ink3,
              ),
            ),
        ],
      ),
    );
    return Semantics(
      selected: on,
      child: Tap(
        onTap: onTap,
        child: p.placeholder ? DashedEdge(child: body) : body,
      ),
    );
  }
}

/// Where someone could be: "+ বাবা যোগ করুন".
class AddCard extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  /// The plus beside the words, not over them.
  final bool flat;

  const AddCard(this.text, {super.key, required this.onTap, this.flat = false});

  @override
  Widget build(BuildContext context) {
    final words = Txt(
      text,
      size: AppText.label,
      color: AppColors.green,
      align: TextAlign.center,
      height: 1.3,
    );
    const plus = Icon(LucideIcons.plus, size: 20, color: AppColors.green);
    return Tap(
      onTap: onTap,
      child: DashedEdge(
        color: const Color(0xFFA9C2B4),
        child: Container(
          constraints: BoxConstraints(minHeight: flat ? 48 : 128),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.posSoft.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: flat
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    plus,
                    const SizedBox(width: 6),
                    Flexible(child: words),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [plus, const SizedBox(height: 8), words],
                ),
        ),
      ),
    );
  }
}

/// Where a parent would be, for someone who may not add one.
class NobodyCard extends StatelessWidget {
  final String text;

  const NobodyCard(this.text, {super.key});

  @override
  Widget build(BuildContext context) => DashedEdge(
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 128),
      padding: const EdgeInsets.all(10),
      alignment: Alignment.center,
      child: Txt.sub(text, size: AppText.label, align: TextAlign.center),
    ),
  );
}
