import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/occasion_wish.dart';
import 'person_parts.dart';

/// A card's colours: what is behind, the words, and what stands out.
class WishLook {
  final String label;
  final List<Color> wash;
  final Color ink;
  final Color accent;

  const WishLook(this.label, this.wash, this.ink, this.accent);
}

const birthdayLooks = [
  WishLook(
    'উৎসব',
    [Color(0xFFFFE6D6), Color(0xFFFFC4D3)],
    Color(0xFF5A1F33),
    Color(0xFFD9577A),
  ),
  WishLook(
    'সবুজ',
    [Color(0xFFE8F3EA), Color(0xFFC6E3CF)],
    Color(0xFF17402B),
    Color(0xFF1F7A4D),
  ),
  WishLook(
    'রাতের আকাশ',
    [Color(0xFF1D2B53), Color(0xFF4B2A6B)],
    Color(0xFFFFFFFF),
    Color(0xFFFFD27A),
  ),
  WishLook(
    'রোদ',
    [Color(0xFFFFF5D9), Color(0xFFFFD98A)],
    Color(0xFF4A3510),
    Color(0xFFE08A00),
  ),
];

const remembranceLooks = [
  WishLook(
    'শান্ত',
    [Color(0xFF16352A), Color(0xFF26523F)],
    Color(0xFFF3EEDF),
    Color(0xFFD8C48A),
  ),
  WishLook(
    'শুভ্র',
    [Color(0xFFF8F6F0), Color(0xFFE6E1D3)],
    Color(0xFF2B3330),
    Color(0xFF6B7A6F),
  ),
  WishLook(
    'ধূসর',
    [Color(0xFF39424B), Color(0xFF5A646E)],
    Color(0xFFFFFFFF),
    Color(0xFFCFD8E0),
  ),
];

/// Over a picture, which is always darkened a little.
const _overPicture = WishLook(
  '',
  [Colors.black, Colors.black],
  Colors.white,
  Color(0xFFFFD27A),
);

/// The shapes of a card.
enum WishShape {
  letter('চিঠি', 'ব্যক্তিগত'),
  post('পোস্ট', 'ফেসবুক'),
  story('স্টোরি', 'স্ট্যাটাস'),
  frame('ফ্রেম', 'বড় ছবি');

  final String label;
  final String detail;
  const WishShape(this.label, this.detail);
}

/// A card's own width; at three pixels to one, its picture is 1080 wide.
const wishWidth = 360.0;
const _tall = wishWidth * 5 / 4;
const _face = 92.0;
const _shade = [Shadow(color: Color(0x99000000), blurRadius: 8)];

/// All that is on a card, whatever its shape.
class WishData {
  final FamilyOccasion occasion;

  /// The colours chosen; a [picture] takes their place.
  final WishLook wash;

  /// One of `kBackgroundImages`.
  final String? picture;

  /// The person's own photo.
  final Uint8List? photo;
  final bool showDates;
  final String title;
  final String message;
  final String signature;

  const WishData({
    required this.occasion,
    required this.wash,
    this.picture,
    this.photo,
    this.showDates = true,
    required this.title,
    required this.message,
    required this.signature,
  });

  WishLook get look => picture == null ? wash : _overPicture;
  bool get birthday => occasion.birthday;
  String get head => birthday ? 'শুভ জন্মদিন' : 'স্মরণে';

  /// "১২ মার্চ · ৪০ বছরে পা", or from the birth to the death.
  String get dates {
    final p = occasion.person;
    if (birthday) {
      return [
        bnDayMonth(occasion.date.substring(5)),
        if (occasion.count > 0) '${bn(occasion.count)} বছরে পা',
      ].join(' · ');
    }
    return [
      if (p.birth != null)
        bnFullDate(p.birth!)
      else if (p.birthYear != null)
        bn(p.birthYear!),
      bnFullDate(p.death!),
    ].join(' — ');
  }
}

class WishCard extends StatelessWidget {
  final WishShape shape;
  final WishData data;

  const WishCard(this.shape, this.data, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: wishWidth,
    // A picture to send: the same whatever text size this device uses.
    child: MediaQuery.withNoTextScaling(
      child: switch (shape) {
        WishShape.letter => _Letter(data),
        WishShape.post => _Post(data),
        WishShape.story => _Story(data),
        WishShape.frame => data.photo == null ? _BigFace(data) : _Framed(data),
      },
    ),
  );
}

// ── What every shape is made of ────────────────────────────────────────────

/// Words on a card, darkened around where they lie on a picture.
class _Words extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final bool bold;
  final bool shade;
  final int? maxLines;
  final double height;

  const _Words(
    this.text,
    this.size,
    this.color, {
    this.bold = false,
    this.shade = false,
    this.maxLines,
    this.height = 1.35,
  });

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      color: color,
      height: height,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      shadows: shade ? _shade : null,
    ),
  );
}

extension on WishData {
  bool get _onPicture => picture != null;

  Widget headText(double size) =>
      _Words(head, size, look.accent, bold: true, shade: _onPicture);

  Widget titleText(double size, {int maxLines = 2}) => _Words(
    title.trim(),
    size,
    look.ink,
    bold: true,
    shade: _onPicture,
    maxLines: maxLines,
    height: 1.25,
  );

  Widget datesText(double size) => _Words(
    dates,
    size,
    _onPicture ? look.ink : look.ink.withValues(alpha: 0.75),
    shade: _onPicture,
  );

  Widget signatureText(double size) => _Words(
    signature.trim(),
    size,
    look.accent,
    bold: true,
    shade: _onPicture,
    maxLines: 2,
  );

  Widget face(double size) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: look.accent, width: 2),
    ),
    child: PersonAvatar(occasion.person, size: size),
  );

  Widget dots() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final w in [5.0, 18.0, 5.0])
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: w,
          height: 5,
          decoration: BoxDecoration(
            color: look.accent,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
    ],
  );

  Widget messageText(double size) {
    final words = _Words(message.trim(), size, look.ink, height: 1.6);
    if (!_onPicture) return words;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(AppRadius.inner),
      ),
      child: words,
    );
  }

  /// Made smaller instead of cut, where there is only so much room.
  Widget fittedMessage(double size) => LayoutBuilder(
    builder: (context, box) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: box.maxWidth, child: messageText(size)),
      ),
    ),
  );
}

/// The colours or the picture behind a card, with a few small drawings
/// where [drawings] says there is room for them.
class _Behind extends StatelessWidget {
  final WishData d;
  final Widget child;
  final double size;
  final bool Function(Alignment at)? drawings;

  const _Behind(this.d, {required this.child, this.size = 26, this.drawings});

  static const _birthday = [
    (LucideIcons.partyPopper, Alignment(-0.88, -0.9), 0.0),
    (LucideIcons.sparkles, Alignment(0.86, -0.82), 0.0),
    (LucideIcons.gift, Alignment(-0.9, 0.9), -0.2),
    (LucideIcons.cake, Alignment(0.9, 0.88), 0.15),
    (LucideIcons.star, Alignment(0.62, -0.42), 0.3),
    (LucideIcons.star, Alignment(-0.66, -0.3), -0.3),
  ];
  static const _remembrance = [
    (LucideIcons.moonStar, Alignment(0.86, -0.86), 0.0),
    (LucideIcons.flower2, Alignment(-0.88, 0.9), 0.0),
    (LucideIcons.flower2, Alignment(0.88, 0.9), 0.0),
    (LucideIcons.star, Alignment(-0.82, -0.8), 0.0),
  ];

  @override
  Widget build(BuildContext context) {
    final look = d.look;
    final picture = d.picture;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: picture == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: look.wash,
              )
            : null,
        image: picture == null
            ? null
            : DecorationImage(image: AssetImage(picture), fit: BoxFit.cover),
      ),
      child: Stack(
        children: [
          if (picture != null)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x40000000),
                      Color(0x26000000),
                      Color(0x8C000000),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            Positioned(top: -60, right: -40, child: _glow(look.accent, 200)),
            Positioned(bottom: -70, left: -50, child: _glow(look.accent, 220)),
            for (final (icon, at, turn)
                in d.birthday ? _birthday : _remembrance)
              if (drawings?.call(at) ?? true)
                Positioned.fill(
                  child: Align(
                    alignment: at,
                    child: Transform.rotate(
                      angle: turn,
                      child: Icon(
                        icon,
                        size: size,
                        color: look.accent.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
          ],
          child,
        ],
      ),
    );
  }

  static Widget _glow(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: 0.14),
    ),
  );
}

// ── The shapes ─────────────────────────────────────────────────────────────

/// Four to five, and taller when the words need it.
class _Letter extends StatelessWidget {
  final WishData d;

  const _Letter(this.d);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _tall),
    child: IntrinsicHeight(
      child: _Behind(
        d,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
          child: Column(
            children: [
              d.headText(14),
              const SizedBox(height: 12),
              d.face(_face),
              const SizedBox(height: 12),
              d.titleText(24),
              if (d.showDates) ...[const SizedBox(height: 4), d.datesText(13)],
              const SizedBox(height: 10),
              d.dots(),
              const SizedBox(height: 10),
              Expanded(child: Center(child: d.messageText(15))),
              if (d.signature.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                d.signatureText(14),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// A square.
class _Post extends StatelessWidget {
  final WishData d;

  const _Post(this.d);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: wishWidth,
    child: _Behind(
      d,
      drawings: (at) => at.x.abs() > 0.8 && at.y.abs() > 0.8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 46, 24, 46),
        child: Row(
          children: [
            d.face(_face * 1.15),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  d.titleText(24, maxLines: 3),
                  if (d.showDates) ...[
                    const SizedBox(height: 4),
                    d.datesText(12),
                  ],
                  const SizedBox(height: 10),
                  Flexible(child: d.fittedMessage(13)),
                  if (d.signature.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    d.signatureText(13),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Nine to sixteen: a WhatsApp status or a Facebook story.
class _Story extends StatelessWidget {
  final WishData d;

  const _Story(this.d);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: wishWidth * 16 / 9,
    child: _Behind(
      d,
      size: 36,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(30, 48, 30, 44),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            d.headText(24),
            const SizedBox(height: 20),
            d.face(_face * 1.7),
            const SizedBox(height: 20),
            d.titleText(30),
            if (d.showDates) ...[const SizedBox(height: 6), d.datesText(15)],
            const SizedBox(height: 16),
            d.dots(),
            const SizedBox(height: 20),
            Flexible(child: d.fittedMessage(17)),
            if (d.signature.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              d.signatureText(16),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The words at the foot of a photo.
class _Foot extends StatelessWidget {
  final WishData d;

  /// On the person's own photo the words are always white.
  final bool onPhoto;

  const _Foot(this.d, {this.onPhoto = false});

  @override
  Widget build(BuildContext context) {
    final look = onPhoto ? _overPicture : d.look;
    final shade = onPhoto || d.picture != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Words(d.head, 14, look.accent, bold: true, shade: shade),
        const SizedBox(height: 4),
        _Words(
          d.title.trim(),
          27,
          look.ink,
          bold: true,
          shade: shade,
          maxLines: 2,
          height: 1.2,
        ),
        if (d.showDates) ...[
          const SizedBox(height: 4),
          _Words(d.dates, 13, look.ink, shade: shade),
        ],
        if (d.message.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: _tall * 0.3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: wishWidth - 48,
                child: _Words(
                  d.message.trim(),
                  13,
                  look.ink,
                  shade: shade,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
        if (d.signature.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          _Words(
            d.signature.trim(),
            13,
            look.accent,
            bold: true,
            shade: shade,
            maxLines: 2,
          ),
        ],
      ],
    );
  }
}

/// The frame of someone with no photo: a large face instead.
class _BigFace extends StatelessWidget {
  final WishData d;

  const _BigFace(this.d);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _tall,
    child: _Behind(
      d,
      drawings: (at) => at.y < -0.7,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: d.face(_face * 1.9),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _Foot(d),
          ],
        ),
      ),
    ),
  );
}

/// The person's photo over the whole card.
class _Framed extends StatelessWidget {
  final WishData d;

  const _Framed(this.d);

  @override
  Widget build(BuildContext context) => Container(
    height: _tall,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.black,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: d.picture == null
          ? Border.all(color: d.wash.wash.last, width: 8)
          : Border.all(color: _overPicture.accent, width: 3),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(d.photo!, fit: BoxFit.cover, gaplessPlayback: true),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.45, 1],
              colors: [Color(0x00000000), Color(0x14000000), Color(0xD9000000)],
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 24,
          child: _Foot(d, onPhoto: true),
        ),
      ],
    ),
  );
}
