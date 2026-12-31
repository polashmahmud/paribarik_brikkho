import 'dart:math' show min;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../models.dart';
import '../nav.dart';
import '../theme.dart';
import '../util/kinship.dart';
import 'parts.dart';

/// The tree as whoever is looking sees it.
class TreeLook {
  final FamilyGraph graph;

  /// Null until the account has said who it is in the tree.
  final Kinship? kin;
  final String today;

  const TreeLook(this.graph, this.kin, this.today);

  factory TreeLook.of(BuildContext context) {
    final s = context.watch<Store>();
    return TreeLook(s.graph, context.watch<TreeNav>().kin(s), s.today);
  }

  /// "চাচা", or nothing while it is not known who is looking.
  String rel(String id) => kin?.short(id) ?? '';
  String life(Relative p) => lifeLine(p, today);

  /// "চাচা · ১৯৫০ – ২০১৯".
  String line(Relative p) =>
      [rel(p.id), life(p)].where((x) => x.isNotEmpty).join(' · ');
}

// ── Faces ──────────────────────────────────────────────────────────────────

const _men = (Color(0xFFDDE8E1), AppColors.green);
const _women = (Color(0xFFF3E4D6), Color(0xFF8A4F2C));
const _unnamed = (AppColors.soft, AppColors.ink3);

/// The first letter with its vowel sign: "আ" of আব্দুল, "মি" of মিন্টু.
String initialOf(String name) {
  final t = name.trim();
  return t.isEmpty ? '?' : t.characters.first;
}

/// A round photo, or the first letter until there is one. Gray for the dead,
/// with a broken edge for someone whose name is not known.
class PersonAvatar extends StatefulWidget {
  final Relative person;
  final double size;

  const PersonAvatar(this.person, {super.key, this.size = 44});

  @override
  State<PersonAvatar> createState() => _PersonAvatarState();
}

class _PersonAvatarState extends State<PersonAvatar> {
  Future<Uint8List>? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PersonAvatar old) {
    super.didUpdateWidget(old);
    if (old.person.photoId != widget.person.photoId) _load();
  }

  void _load() {
    final id = widget.person.photoId;
    _photo = id == null
        ? null
        : (context.read<Store>().files.get(id)..ignore());
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final face = FutureBuilder<Uint8List>(
      future: _photo,
      builder: (context, snap) => ClipOval(
        child: _photo != null && snap.data != null
            ? Image.memory(
                snap.data!,
                width: widget.size,
                height: widget.size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                cacheWidth:
                    (widget.size * MediaQuery.devicePixelRatioOf(context) * 1.5)
                        .round(),
                errorBuilder: (_, _, _) => _letter(),
              )
            : _letter(),
      ),
    );
    if (p.placeholder) {
      return DashedEdge(radius: widget.size / 2, child: face);
    }
    if (!p.dead) return face;
    return Opacity(
      opacity: 0.8,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: face,
      ),
    );
  }

  Widget _letter() {
    final p = widget.person;
    final (bg, fg) = p.placeholder
        ? _unnamed
        : p.isMale
        ? _men
        : _women;
    return SizedBox.square(
      dimension: widget.size,
      child: ColoredBox(
        color: bg,
        child: Center(
          child: p.placeholder
              ? Icon(LucideIcons.userRound, size: widget.size / 2, color: fg)
              : MediaQuery.withNoTextScaling(
                  child: Text(
                    initialOf(p.name),
                    style: TextStyle(
                      fontSize: widget.size * 0.4,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: fg,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A broken line around something that is not there yet.
class DashedEdge extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color color;

  const DashedEdge({
    super.key,
    required this.child,
    this.radius = AppRadius.tile,
    this.color = const Color(0xFFB9B1AA),
  });

  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _Dashes(radius, color), child: child);
}

class _Dashes extends CustomPainter {
  final double radius;
  final Color color;

  const _Dashes(this.radius, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    for (final m in edge.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += 9) {
        canvas.drawPath(m.extractPath(at, min(at + 5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.radius != radius || old.color != color;
}

/// "মরহুম" beside a name.
class DeadTag extends StatelessWidget {
  final Relative person;

  const DeadTag(this.person, {super.key});

  @override
  Widget build(BuildContext context) => person.dead
      ? Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Pill(deadWord(person)),
        )
      : const SizedBox.shrink();
}

// ── Rows ───────────────────────────────────────────────────────────────────

/// A person in a list: face, name and one quiet line.
class PersonRow extends StatelessWidget {
  final Relative person;
  final String detail;

  /// "মরহুম রহিম" in the name itself instead of a tag after it.
  final bool honor;
  final VoidCallback? onTap;
  final List<Widget> trailing;

  const PersonRow(
    this.person, {
    super.key,
    required this.detail,
    this.honor = false,
    this.onTap,
    this.trailing = const [],
  });

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    wash: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          PersonAvatar(person),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Txt(
                        '${honor ? honorOf(person) : ''}${person.name}',
                        size: AppText.bodyLg,
                        maxLines: 1,
                      ),
                    ),
                    if (!honor) DeadTag(person),
                  ],
                ),
                if (detail.isNotEmpty)
                  Txt.sub(
                    detail,
                    size: AppText.label,
                    maxLines: 2,
                    height: 1.35,
                  ),
              ],
            ),
          ),
          for (final t in trailing) ...[const SizedBox(width: 8), t],
        ],
      ),
    ),
  );
}

/// A round button at the end of a row.
class RoundTap extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const RoundTap(this.icon, {super.key, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: Tap(
      onTap: onTap,
      label: label,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.posSoft,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: AppIcon.s18, color: AppColors.green),
      ),
    ),
  );
}

/// One of a few buttons side by side, each as wide as its share.
class SideButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  final bool primary;

  const SideButton(
    this.icon,
    this.text, {
    super.key,
    this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AppColors.ink;
    return Expanded(
      child: Tap(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: primary ? AppColors.green : AppColors.soft,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: AppIcon.s16,
                    color: primary ? Colors.white : AppColors.green,
                  ),
                  const SizedBox(width: 6),
                  Txt(text, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A few figures side by side.
class Figures extends StatelessWidget {
  final List<(String, String)> items;

  const Figures(this.items, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
    decoration: BoxDecoration(
      color: AppColors.even,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (value, label) in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Txt(value, size: AppText.display, height: 1.3),
                  ),
                  Txt.sub(label, align: TextAlign.center, height: 1.3),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
