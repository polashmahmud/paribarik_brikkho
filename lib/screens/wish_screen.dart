import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/save_picture.dart';
import '../theme.dart';
import '../util/backgrounds.dart';
import '../util/family_days.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/occasion_wish.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';
import '../widgets/wish_card.dart';

/// Makes a birthday or remembrance card to send as a picture. Its words are
/// chosen for what the two are to each other, and can be changed.
class WishScreen extends StatefulWidget {
  final FamilyOccasion occasion;

  const WishScreen(this.occasion, {super.key});

  @override
  State<WishScreen> createState() => _WishScreenState();
}

class _WishScreenState extends State<WishScreen> {
  /// The one in front is what is sent.
  final _cards = {for (final s in WishShape.values) s: GlobalKey()};
  final _pages = PageController();
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _signature = TextEditingController();
  late final ({WishTone tone, String relation, String signer}) _to;
  WishShape _shape = WishShape.letter;
  int _variant = 0;
  int _look = 0;
  String? _picture;
  Uint8List? _photo;
  bool _dates = true;
  bool _writing = false;
  bool _busy = false;

  FamilyOccasion get _o => widget.occasion;
  List<WishLook> get _looks => _o.birthday ? birthdayLooks : remembranceLooks;

  @override
  void initState() {
    super.initState();
    final s = context.read<Store>();
    _to = wishContext(s.graph, s.me, _o.person);
    _fill();
    for (final c in [_title, _message, _signature]) {
      c.addListener(() => setState(() {}));
    }
    if (_o.person.photoId case final id?) {
      s.files.get(id).then((bytes) {
        if (mounted) setState(() => _photo = bytes);
      }, onError: (Object e) => debugPrint('wish photo: $e'));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _title.dispose();
    _message.dispose();
    _signature.dispose();
    super.dispose();
  }

  void _fill() {
    final t = wishTemplate(_o, _to.tone, _to.relation, _to.signer, _variant);
    _title.text = t.title;
    _message.text = t.message;
    _signature.text = t.signature;
  }

  void _another() {
    _variant = (_variant + 1) % wishTemplateCount(_o.birthday, _to.tone);
    _fill();
  }

  /// The card in front at its full size, however small it is shown.
  Future<Uint8List> _png() async {
    FocusScope.of(context).unfocus();
    await WidgetsBinding.instance.endOfFrame;
    final card =
        _cards[_shape]!.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await card.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<void> _send(
    Future<String?> Function(Uint8List png, String name) how,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final said = await how(await _png(), 'card_${_o.date}_${_shape.name}');
      if (said != null) showToast(messenger, said);
    } catch (e, st) {
      debugPrint('wish: $e\n$st');
      showToast(messenger, 'কার্ডটি পাঠানো গেল না। আবার চেষ্টা করুন।');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _o.person;
    return SubPage(
      title: _o.birthday ? 'শুভেচ্ছা কার্ড' : 'স্মরণ কার্ড',
      subtitle: [
        _o.birthday ? p.short : '${honorOf(p)}${p.name}',
        if (_to.relation.isNotEmpty) _to.relation,
        dueLabel(_o.days),
      ].join(' · '),
      footer: Row(
        children: [
          Expanded(
            child: AppButton(
              'রাখুন',
              key: const ValueKey('wish_save'),
              icon: LucideIcons.download,
              kind: ButtonKind.soft,
              onTap: _busy ? null : () => _send(savePicture),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: AppButton(
              'শেয়ার করুন',
              key: const ValueKey('wish_share'),
              icon: LucideIcons.share2,
              busy: _busy,
              onTap: () => _send((png, name) async {
                await sharePicture(png, name);
                return null;
              }),
            ),
          ),
        ],
      ),
      children: [
        _preview(),
        const SizedBox(height: 12),
        _shapes(),
        const FieldTitle('রং'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (i, l) in _looks.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: _swatch(i, l),
                ),
            ],
          ),
        ),
        const FieldTitle('অথবা ছবির ওপর'),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: kBackgroundImages.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => _thumb(i, kBackgroundImages[i]),
          ),
        ),
        const SizedBox(height: 12),
        SwitchRow(
          _o.birthday ? 'তারিখ ও বয়স দেখান' : 'জন্ম ও মৃত্যুর তারিখ দেখান',
          key: const ValueKey('wish_dates'),
          on: _dates,
          onChanged: (v) => setState(() => _dates = v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppButton(
                'অন্য লেখা',
                key: const ValueKey('wish_another'),
                icon: LucideIcons.shuffle,
                kind: ButtonKind.soft,
                small: true,
                onTap: _another,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppButton(
                _writing ? 'লেখা লুকান' : 'নিজে লিখুন',
                key: const ValueKey('wish_write'),
                icon: LucideIcons.pencil,
                kind: ButtonKind.soft,
                small: true,
                onTap: () => setState(() => _writing = !_writing),
              ),
            ),
          ],
        ),
        if (_writing) ...[
          const SizedBox(height: 8),
          FieldRow(
            'শিরোনাম',
            _title,
            key: const ValueKey('wish_title'),
            max: 80,
          ),
          FieldRow(
            'বার্তা',
            _message,
            key: const ValueKey('wish_message'),
            lines: 3,
            max: 600,
          ),
          FieldRow(
            'নিচে আপনার নাম',
            _signature,
            key: const ValueKey('wish_signature'),
            hint: '— আপনার নাম',
            max: 80,
          ),
        ],
      ],
    );
  }

  /// Every shape beside the next, each made small enough to show whole.
  Widget _preview() {
    final data = WishData(
      occasion: _o,
      wash: _looks[_look],
      picture: _picture,
      photo: _photo,
      showDates: _dates,
      title: _title.text,
      message: _message.text,
      signature: _signature.text,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: AspectRatio(
          aspectRatio: 4 / 5,
          child: PageView(
            key: const ValueKey('wish_cards'),
            controller: _pages,
            onPageChanged: (i) => setState(() => _shape = WishShape.values[i]),
            children: [
              for (final shape in WishShape.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: _cards[shape],
                      child: WishCard(shape, data),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shapes() => Row(
    children: [
      for (final shape in WishShape.values)
        Expanded(
          child: Semantics(
            selected: shape == _shape,
            child: Tap(
              key: ValueKey('shape_${shape.name}'),
              onTap: () => _pages.animateToPage(
                shape.index,
                duration:
                    motion(context, const Duration(milliseconds: 300)) +
                    const Duration(milliseconds: 1),
                curve: Curves.easeOut,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: shape == _shape ? AppColors.green : AppColors.line,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Txt(
                      shape.label,
                      maxLines: 1,
                      color: shape == _shape ? AppColors.green : AppColors.ink2,
                    ),
                    Txt.sub(shape.detail, maxLines: 1),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _swatch(int i, WishLook l) {
    final on = _picture == null && i == _look;
    return Semantics(
      selected: on,
      child: Tap(
        key: ValueKey('look_$i'),
        onTap: () => setState(() {
          _look = i;
          _picture = null;
        }),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: l.wash),
                border: Border.all(
                  color: on ? AppColors.green : AppColors.line,
                  width: on ? 3 : 1,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Txt.sub(l.label, color: on ? AppColors.green : AppColors.ink3),
          ],
        ),
      ),
    );
  }

  Widget _thumb(int i, String asset) {
    final on = asset == _picture;
    return Semantics(
      selected: on,
      child: Tap(
        key: ValueKey('picture_$i'),
        label: 'ছবি ${bn(i + 1)}',
        onTap: () => setState(() => _picture = asset),
        child: Container(
          width: 48,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.inner),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.inner),
            border: on ? Border.all(color: AppColors.green, width: 3) : null,
          ),
          child: Image.asset(asset, fit: BoxFit.cover, cacheWidth: 144),
        ),
      ),
    );
  }
}
