import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../platform.dart';
import '../theme.dart';
import '../util/fmt.dart';

enum Tone { ok, warn, bad }

/// Text with its style inline; the app's one way to write a line.
class Txt extends StatelessWidget {
  final String text;
  final double size;
  final FontWeight weight;
  final Color color;
  final TextAlign? align;
  final int? maxLines;
  final double? height;

  const Txt(
    this.text, {
    super.key,
    this.size = AppText.body,
    this.weight = FontWeight.w400,
    this.color = AppColors.ink,
    this.align,
    this.maxLines,
    this.height,
  });

  /// The stronger line: bold in running text, light once it is large.
  const Txt.b(
    this.text, {
    super.key,
    this.size = AppText.body,
    this.color = AppColors.ink,
    this.align,
    this.maxLines,
    this.height,
  }) : weight = size >= AppText.display ? FontWeight.w400 : FontWeight.w700;

  /// Small and quiet, for the line under a figure.
  const Txt.sub(
    this.text, {
    super.key,
    this.size = AppText.meta,
    this.color = AppColors.ink3,
    this.align,
    this.maxLines,
    this.height,
  }) : weight = FontWeight.w400;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    ),
  );
}

/// Anything to press. On a phone it shrinks a little under the finger and
/// buzzes; on a computer it lights up under the pointer and has a ring around
/// it while the keyboard is on it.
class Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  /// For a row on a computer: a tint behind it under the pointer, a little
  /// wider than it is.
  final bool wash;

  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.label,
    this.wash = false,
  });

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;
  bool _over = false;
  bool _focused = false;

  void _set(bool v) {
    if (widget.onTap != null) setState(() => _down = v);
  }

  /// Handled here, so that Enter on a button never reaches [EnterScope].
  static const _keys = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    enabled: widget.onTap != null,
    label: widget.label,
    child: isDesktop ? _desktop() : _phone(),
  );

  Widget _phone() => _press(
    onTap: widget.onTap == null
        ? null
        : () {
            HapticFeedback.lightImpact();
            widget.onTap!();
          },
    small: 0.97,
    child: widget.child,
  );

  Widget _desktop() {
    final live = widget.onTap != null;
    return FocusableActionDetector(
      enabled: live,
      mouseCursor: live ? SystemMouseCursors.click : MouseCursor.defer,
      shortcuts: _keys,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onTap?.call(),
        ),
      },
      onShowHoverHighlight: (v) => setState(() => _over = v),
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      child: _press(
        onTap: widget.onTap,
        small: widget.wash ? 1 : 0.98,
        child: CustomPaint(
          painter: widget.wash && _over ? const RowTint(AppColors.soft) : null,
          foregroundPainter: _focused ? const _Ring() : null,
          child: AnimatedOpacity(
            opacity: _over && live && !widget.wash ? 0.8 : 1,
            duration: motion(context, tapDuration),
            child: widget.child,
          ),
        ),
      ),
    );
  }

  Widget _press({
    required VoidCallback? onTap,
    required double small,
    required Widget child,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: onTap,
    child: AnimatedScale(
      scale: _down ? small : 1,
      duration: motion(context, tapDuration),
      child: child,
    ),
  );
}

/// Colour behind a row, reaching past its sides.
class RowTint extends CustomPainter {
  final Color color;

  const RowTint(this.color);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(-10, 0, size.width + 10, size.height),
      const Radius.circular(AppRadius.inner),
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(RowTint old) => old.color != color;
}

class _Ring extends CustomPainter {
  const _Ring();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(3),
      const Radius.circular(AppRadius.inner),
    ),
    Paint()
      ..color = AppColors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );

  @override
  bool shouldRepaint(_Ring old) => false;
}

/// On a computer, Enter anywhere in a form presses its main button.
class EnterScope extends StatefulWidget {
  final Widget child;

  /// Give it one to hold the keyboard when no field does.
  final FocusNode? focusNode;

  const EnterScope({super.key, required this.child, this.focusNode});

  @override
  State<EnterScope> createState() => _EnterScopeState();
}

class _EnterScopeState extends State<EnterScope> {
  final _buttons = <_AppButtonState>[];

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent ||
        (e.logicalKey != LogicalKeyboardKey.enter &&
            e.logicalKey != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    // In a message Enter starts a new line.
    final field = primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>();
    if (field != null && field.maxLines != 1) return KeyEventResult.ignored;
    final press = _buttons.where((b) => b._live).lastOrNull?.widget.onTap;
    if (press == null) return KeyEventResult.ignored;
    press();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => !isDesktop
      ? widget.child
      : Focus(
          focusNode: widget.focusNode,
          autofocus: widget.focusNode != null,
          canRequestFocus: widget.focusNode != null,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: widget.child,
        );
}

/// A hairline card, for the few things that need an edge.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  const AppCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    padding: padding,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppColors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// Rows one under another. No box and no lines: each row's own space is what
/// separates it.
class RowList extends StatelessWidget {
  final List<Widget> rows;

  const RowList({super.key, required this.rows});

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}

/// [primary] is the one next thing on a page; the rest are [soft], or
/// [onTint] when they sit on a coloured card. [danger] is quiet red text at
/// the end of an editor, [destroy] the answer to "are you sure".
enum ButtonKind { primary, soft, onTint, danger, destroy }

class AppButton extends StatefulWidget {
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final ButtonKind kind;
  final bool busy;

  /// As wide as its words, for inside a card.
  final bool small;

  const AppButton(
    this.text, {
    super.key,
    this.onTap,
    this.icon,
    this.kind = ButtonKind.primary,
    this.busy = false,
    this.small = false,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  _EnterScopeState? _scope;

  bool get _live =>
      widget.kind == ButtonKind.primary &&
      !widget.small &&
      !widget.busy &&
      widget.onTap != null;

  @override
  void initState() {
    super.initState();
    _scope = context.findAncestorStateOfType<_EnterScopeState>();
    _scope?._buttons.add(this);
  }

  @override
  void dispose() {
    _scope?._buttons.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppButton(:text, :onTap, :icon, :kind, :busy, :small) = widget;
    final (bg, fg) = switch (kind) {
      ButtonKind.primary => (AppColors.green, Colors.white),
      ButtonKind.soft => (AppColors.soft, AppColors.ink),
      ButtonKind.onTint => (const Color(0xC7FFFFFF), AppColors.ink),
      ButtonKind.danger => (Colors.transparent, AppColors.red),
      ButtonKind.destroy => (AppColors.red, Colors.white),
    };
    final live = onTap != null && !busy;
    return Tap(
      onTap: live ? onTap : null,
      child: Opacity(
        opacity: live || busy ? 1 : 0.45,
        child: Container(
          constraints: BoxConstraints(
            minHeight: isDesktop ? (small ? 40 : 48) : (small ? 44 : 54),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: small ? 18 : 20,
            vertical: isDesktop ? (small ? 7 : 10) : (small ? 8 : 12),
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else if (icon != null)
                Icon(icon, size: AppIcon.s18, color: fg),
              if (busy || icon != null) const SizedBox(width: 8),
              Flexible(
                child: Txt(
                  text,
                  size: small ? AppText.body : AppText.bodyLg,
                  weight: kind == ButtonKind.primary
                      ? FontWeight.w700
                      : FontWeight.w400,
                  color: fg,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A filter or a quick pick. Ink when on.
class AppChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Sits after the words: what a tap takes away.
  final IconData? after;

  const AppChip(
    this.label, {
    super.key,
    this.on = false,
    this.onTap,
    this.icon,
    this.after,
  });

  @override
  Widget build(BuildContext context) {
    final fg = on ? Colors.white : AppColors.ink;
    return Semantics(
      selected: on,
      child: Tap(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppColors.green : AppColors.soft,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: AppIcon.s16, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(child: Txt(label, color: fg)),
              if (after != null) ...[
                const SizedBox(width: 6),
                Icon(after, size: AppIcon.s14, color: AppColors.ink3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Chips side by side: on a phone in one sideways-scrolling line, on a computer
/// going on to a new line when they must.
class ChipLine extends StatelessWidget {
  final List<Widget> children;

  const ChipLine({super.key, required this.children});

  @override
  Widget build(BuildContext context) => isDesktop
      ? Wrap(spacing: 8, runSpacing: 8, children: children)
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                c,
              ],
            ],
          ),
        );
}

/// One of a few, side by side in equal parts.
class Segmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.soft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      children: [
        for (final (v, text) in options)
          Expanded(
            child: Semantics(
              selected: v == value,
              child: Tap(
                key: ValueKey('seg_$v'),
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: motion(context, tapDuration),
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: v == value ? AppColors.raised : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    boxShadow: v == value ? AppColors.shadow : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Txt(
                      text,
                      color: v == value ? AppColors.green : AppColors.ink2,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// How far along a few steps are.
class StepBar extends StatelessWidget {
  final int at;
  final int of;

  const StepBar(this.at, this.of, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < of; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: i <= at ? AppColors.green : AppColors.track,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ),
      ],
    ],
  );
}

(Color bg, Color fg) toneColors(Tone t) => switch (t) {
  Tone.ok => (AppColors.posSoft, AppColors.green),
  Tone.warn => (AppColors.amberSoft, AppColors.amberInk),
  Tone.bad => (AppColors.redSoft, AppColors.red),
};

class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color bg;
  final Color fg;

  const Pill(
    this.text, {
    super.key,
    this.icon,
    this.bg = AppColors.soft,
    this.fg = AppColors.ink2,
  });

  Pill.tone(this.text, Tone tone, {super.key, this.icon})
    : bg = toneColors(tone).$1,
      fg = toneColors(tone).$2;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: AppIcon.s12, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Txt(text, size: AppText.meta, color: fg),
        ),
      ],
    ),
  );
}

/// A tinted box that says how things stand, first line in bold.
class NoteBox extends StatelessWidget {
  final Tone tone;
  final IconData icon;
  final String title;
  final String? detail;

  const NoteBox({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(tone);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppIcon.s16, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.b(title, size: AppText.label, color: fg),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Txt(detail!, size: AppText.label, color: AppColors.ink2),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How much of something is done.
class ProgressBar extends StatelessWidget {
  final double percent;
  final Color color;

  const ProgressBar({
    super.key,
    required this.percent,
    this.color = AppColors.pos,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    child: LinearProgressIndicator(
      value: percent.clamp(0, 100) / 100,
      minHeight: 6,
      color: color,
      backgroundColor: const Color(0x142E2926),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? count;
  final Widget? trailing;

  /// Nothing above it to stand clear of.
  final bool first;

  const SectionTitle(
    this.title, {
    super.key,
    this.count,
    this.trailing,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 8 : 32, bottom: 6),
    child: Row(
      children: [
        Txt.b(title, size: AppText.section),
        const SizedBox(width: 6),
        Expanded(child: Txt.sub(count ?? '', maxLines: 1)),
        ?trailing,
      ],
    ),
  );
}

/// The small heading over a group of fields in a form.
class FieldTitle extends StatelessWidget {
  final String text;
  final String? hint;

  const FieldTitle(this.text, {super.key, this.hint});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Txt.sub(text, size: AppText.label, color: AppColors.ink2),
        ),
        if (hint != null) Txt.sub(hint!),
      ],
    ),
  );
}

class LinkText extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const LinkText(this.text, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Txt(text, color: AppColors.green),
    ),
  );
}

/// An icon on a soft rounded square.
class IconTile extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color bg;
  final Color fg;

  const IconTile(
    this.icon, {
    super.key,
    this.size = 44,
    this.bg = AppColors.soft,
    this.fg = AppColors.ink2,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Icon(icon, size: size * 0.45, color: fg),
  );
}

/// The app's own mark.
class AppMark extends StatelessWidget {
  final double size;

  const AppMark({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.green,
      borderRadius: BorderRadius.circular(size * 0.36),
    ),
    child: Icon(
      LucideIcons.treeDeciduous,
      size: size * 0.46,
      color: Colors.white,
    ),
  );
}

class IconTap extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;

  const IconTap(
    this.icon, {
    super.key,
    required this.label,
    this.onTap,
    this.color = AppColors.ink,
  });

  @override
  Widget build(BuildContext context) {
    final button = Tap(
      onTap: onTap,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: SizedBox.square(
          dimension: isDesktop ? 40 : 44,
          child: Icon(icon, size: AppIcon.s20, color: color),
        ),
      ),
    );
    return isDesktop
        ? Tooltip(message: label, excludeFromSemantics: true, child: button)
        : button;
  }
}

/// A page's list. In a window it runs down the middle of the space there is,
/// never too wide to read.
class PageList extends StatelessWidget {
  final List<Widget> children;
  final double width;
  final double? top;
  final ScrollController? controller;

  const PageList({
    super.key,
    required this.children,
    this.width = 720,
    this.top,
    this.controller,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        sidePadding(box.maxWidth, width),
        top ?? (isDesktop ? 28 : 20),
        sidePadding(box.maxWidth, width),
        40,
      ),
      children: children,
    ),
  );
}

double sidePadding(double space, double width) =>
    isDesktop && space - width > Gap.page * 2 ? (space - width) / 2 : Gap.page;

/// A page with a title and one tool. Opened over another it has a way back;
/// beside a list, in a window, it has none.
class SubPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  /// Stays under the title while the rest scrolls.
  final Widget? top;

  /// Stays at the foot; see [FootBar].
  final Widget? footer;
  final List<Widget> children;
  final ScrollController? controller;
  final bool back;

  /// The most it takes of a window.
  final double width;

  /// See [EnterScope].
  final FocusNode? focusNode;

  const SubPage({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.top,
    this.footer,
    required this.children,
    this.controller,
    this.back = true,
    this.width = 640,
    this.focusNode,
  });

  Widget _middle(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width + Gap.page * 2),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) =>
      isDesktop ? _desktop(context) : _phone(context);

  Widget _desktop(BuildContext context) => EnterScope(
    focusNode: focusNode,
    child: Scaffold(
      bottomNavigationBar: footer == null
          ? null
          : _middle(FootBar(child: footer!)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _middle(
            Padding(
              padding: EdgeInsets.fromLTRB(back ? 10 : Gap.page, 18, 12, 6),
              child: Row(
                children: [
                  if (back) ...[
                    IconTap(
                      LucideIcons.arrowLeft,
                      label: 'ফিরুন',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.b(
                          title,
                          size: AppText.display,
                          maxLines: 1,
                          height: 1.3,
                        ),
                        if (subtitle != null)
                          Txt.sub(subtitle!, size: AppText.label, maxLines: 1),
                      ],
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
          ),
          if (top != null) _middle(top!),
          Expanded(
            child: PageList(
              controller: controller,
              width: width,
              top: 12,
              children: children,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _phone(BuildContext context) => Scaffold(
    bottomNavigationBar: footer == null ? null : FootBar(child: footer!),
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconTap(
                  LucideIcons.arrowLeft,
                  label: 'ফিরুন',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Txt.b(title, size: AppText.bodyLg, maxLines: 1),
                      if (subtitle != null)
                        Txt.sub(
                          subtitle!,
                          maxLines: 1,
                          align: TextAlign.center,
                        ),
                    ],
                  ),
                ),
                action ?? const SizedBox(width: 44),
              ],
            ),
          ),
          ?top,
          Expanded(
            child: ListView(
              controller: controller,
              padding: EdgeInsets.fromLTRB(
                Gap.page,
                12,
                Gap.page,
                40 +
                    (footer == null ? MediaQuery.paddingOf(context).bottom : 0),
              ),
              children: children,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A page's own buttons, kept at its foot and over the keyboard. As the
/// scaffold's bottom bar, so that a toast comes up above them, not on them.
class FootBar extends StatelessWidget {
  final Widget child;

  const FootBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          Gap.page,
          8,
          Gap.page,
          isDesktop ? 20 : 14,
        ),
        child: child,
      ),
    ),
  );
}

/// The soft box of anything typed or picked, glowing while in use.
class SoftBox extends StatefulWidget {
  final Widget child;

  const SoftBox({super.key, required this.child});

  @override
  State<SoftBox> createState() => _SoftBoxState();
}

class _SoftBoxState extends State<SoftBox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (v) => setState(() => _focused = v),
    child: AnimatedContainer(
      duration: motion(context, tapDuration),
      constraints: BoxConstraints(minHeight: isDesktop ? 46 : 52),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        boxShadow: [
          BoxShadow(
            color: _focused ? AppColors.greenSoft : const Color(0x001F5C3F),
            spreadRadius: 3,
          ),
        ],
      ),
      child: widget.child,
    ),
  );
}

/// A label with its field under it.
class _Labelled extends StatelessWidget {
  final String? label;
  final Widget child;

  const _Labelled(this.label, this.child);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          Txt.sub(label!, size: AppText.label, color: AppColors.ink2),
          const SizedBox(height: 6),
        ],
        child,
      ],
    ),
  );
}

/// One labelled input.
class FieldRow extends StatelessWidget {
  final String? label;
  final TextEditingController controller;
  final String? hint;
  final bool number;
  final TextInputType? type;
  final int lines;

  /// The most letters core-api takes here.
  final int? max;
  final IconData? icon;
  final Widget? trailing;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  const FieldRow(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.number = false,
    this.type,
    this.lines = 1,
    this.max,
    this.icon,
    this.trailing,
    this.focusNode,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => _Labelled(
    label,
    SoftBox(
      child: Row(
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Icon(icon, size: AppIcon.s18, color: AppColors.ink3),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: lines == 1 ? null : lines,
              maxLines: lines == 1 ? 1 : lines + 4,
              onChanged: onChanged,
              keyboardType: number
                  ? TextInputType.number
                  : lines > 1
                  ? TextInputType.multiline
                  : type,
              inputFormatters: [
                if (number) ...numberInput,
                if (max != null) LengthLimitingTextInputFormatter(max),
              ],
              style: const TextStyle(
                fontSize: AppText.bodyLg,
                color: AppColors.ink,
              ),
              decoration: bareInput(hint).copyWith(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: isDesktop ? 13 : 15,
                ),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// Digits typed in either script, shown in Bangla.
final numberInput = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp('[0-9০-৯]')),
  TextInputFormatter.withFunction((_, now) => now.copyWith(text: bn(now.text))),
];

InputDecoration bareInput(String? hint) => InputDecoration(
  border: InputBorder.none,
  isDense: true,
  hintText: hint,
  hintStyle: const TextStyle(
    color: AppColors.ink3,
    fontWeight: FontWeight.w400,
  ),
);

/// A row that opens a date picker.
class DateRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const DateRow(
    this.label,
    this.value, {
    super.key,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) => _Labelled(
    label,
    Tap(
      onTap: onTap,
      child: SoftBox(
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: [
              Expanded(child: Txt(value, size: AppText.bodyLg)),
              if (onClear != null)
                IconTap(
                  LucideIcons.x,
                  label: 'মুছুন',
                  onTap: onClear,
                  color: AppColors.ink3,
                )
              else
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: Icon(
                    LucideIcons.calendar,
                    size: AppIcon.s18,
                    color: AppColors.ink3,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A form over the page: a sheet from the bottom of a phone, a dialog in the
/// middle of a window. A [locked] one is closed only by what is in it.
Future<T?> showAppSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool locked = false,
}) => webLayout.during(
  isDesktop
      ? _showDialog<T>(context, builder, locked: locked)
      : _showBottomSheet<T>(context, builder, locked: locked),
);

/// Scrolls and rises with the keyboard.
Future<T?> _showBottomSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  required bool locked,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  isDismissible: !locked,
  enableDrag: !locked,
  useSafeArea: true,
  backgroundColor: AppColors.page,
  barrierColor: const Color(0x592E2926),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
  ),
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24 + MediaQuery.paddingOf(ctx).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!locked)
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.track,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          const SizedBox(height: 16),
          builder(ctx),
        ],
      ),
    ),
  ),
);

/// Escape, the cross or a click outside closes it.
Future<T?> _showDialog<T>(
  BuildContext context,
  WidgetBuilder builder, {
  required bool locked,
}) => showDialog<T>(
  context: context,
  barrierDismissible: !locked,
  barrierColor: const Color(0x592E2926),
  builder: (_) => Dialog(
    backgroundColor: AppColors.page,
    surfaceTintColor: Colors.transparent,
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.all(24),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.card)),
    ),
    child: SizedBox(width: 500, child: _DialogBody(builder, locked: locked)),
  ),
);

class _DialogBody extends StatefulWidget {
  final WidgetBuilder builder;
  final bool locked;

  const _DialogBody(this.builder, {required this.locked});

  @override
  State<_DialogBody> createState() => _DialogBodyState();
}

class _DialogBodyState extends State<_DialogBody> {
  @override
  void initState() {
    super.initState();
    // Ready to type in: the first field, or the first button if it has none.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scope = FocusScope.of(context);
      final field = scope.traversalDescendants
          .where(
            (n) =>
                n.context?.findAncestorWidgetOfExactType<EditableText>() !=
                null,
          )
          .firstOrNull;
      field == null ? scope.nextFocus() : field.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => EnterScope(
    child: Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 28),
          child: widget.builder(context),
        ),
        if (!widget.locked)
          Positioned(
            top: 14,
            right: 14,
            child: ExcludeFocus(
              child: IconTap(
                LucideIcons.x,
                label: 'বন্ধ করুন (Esc)',
                color: AppColors.ink3,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The heading of a sheet, clear of its cross.
class SheetTitle extends StatelessWidget {
  final String text;

  const SheetTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(right: isDesktop ? 32 : 0),
    child: Txt.b(text, size: AppText.display),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String detail,
  required String action,
  bool danger = false,
}) async =>
    await showAppSheet<bool>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(title),
          const SizedBox(height: 6),
          Txt(detail, color: AppColors.ink2, height: 1.45),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  'বাতিল',
                  kind: ButtonKind.soft,
                  onTap: () => Navigator.pop(ctx, false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  action,
                  kind: danger ? ButtonKind.destroy : ButtonKind.primary,
                  onTap: () => Navigator.pop(ctx, true),
                ),
              ),
            ],
          ),
        ],
      ),
    ) ??
    false;

void showToast(
  ScaffoldMessengerState messenger,
  String text, {
  VoidCallback? undo,
  (String, VoidCallback)? action,
}) {
  final (label, onPressed) = action ?? ('ফিরিয়ে আনুন', undo);
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text, style: const TextStyle(fontFamily: appFont)),
        behavior: SnackBarBehavior.floating,
        width: isDesktop ? 460 : null,
        backgroundColor: AppColors.ink,
        duration: Duration(seconds: onPressed == null ? 3 : 6),
        persist: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
        ),
        action: onPressed == null
            ? null
            : SnackBarAction(
                label: label,
                textColor: AppColors.posSoft,
                onPressed: onPressed,
              ),
      ),
    );
}

Future<void> copyText(BuildContext context, String text, String done) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: text));
  showToast(messenger, done);
}

Future<void> openPage(BuildContext context, Widget page) => webLayout.during(
  Navigator.of(context).push<void>(
    isDesktop
        ? PageRouteBuilder(
            transitionDuration: motion(context, tapDuration),
            reverseTransitionDuration: motion(context, tapDuration),
            pageBuilder: (_, _, _) => page,
            transitionsBuilder: (_, a, _, child) =>
                FadeTransition(opacity: a, child: child),
          )
        : MaterialPageRoute(builder: (_) => page),
  ),
);
