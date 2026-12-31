import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../platform.dart';
import '../theme.dart';
import '../util/fmt.dart';
import 'parts.dart';

/// Label on the left, value on the right.
class Fact extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool bold;

  const Fact(
    this.label,
    this.value, {
    super.key,
    this.color = AppColors.ink,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: Txt(label, color: AppColors.ink2)),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Txt(
            value,
            align: TextAlign.right,
            color: color,
            weight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}

/// A thing or a person, and what it comes to.
class LedgerRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String detail;
  final String? value;
  final Color valueColor;

  /// Under the value: which way it goes, or how it stands.
  final String? valueDetail;
  final Widget? trailing;
  final Color color;
  final VoidCallback? onTap;

  const LedgerRow({
    super.key,
    this.leading,
    required this.title,
    this.detail = '',
    this.value,
    this.valueColor = AppColors.ink,
    this.valueDetail,
    this.trailing,
    this.color = AppColors.ink,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: BoxConstraints(minHeight: isDesktop ? 56 : 60),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt(title, size: AppText.bodyLg, color: color, maxLines: 2),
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
          if (value != null) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Txt.b(
                      value!,
                      size: AppText.bodyLg,
                      color: valueColor,
                    ),
                  ),
                  if (valueDetail != null)
                    Txt.sub(
                      valueDetail!,
                      size: AppText.label,
                      align: TextAlign.right,
                      maxLines: 2,
                    ),
                ],
              ),
            ),
          ],
          ?trailing,
        ],
      ),
    );
    return onTap == null ? row : Tap(onTap: onTap, wash: true, child: row);
  }
}

/// Points on, at the end of a row that opens something.
const rowArrow = Padding(
  padding: EdgeInsets.only(left: 8),
  child: Icon(
    LucideIcons.chevronRight,
    size: AppIcon.s18,
    color: AppColors.ink3,
  ),
);

class SheetHead extends StatelessWidget {
  final String title;
  final String detail;

  const SheetHead(this.title, this.detail, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle(title),
        const SizedBox(height: 4),
        Txt(detail, color: AppColors.ink2, height: 1.4),
      ],
    ),
  );
}

/// The line over a form's button that says what is wrong.
class FormError extends StatelessWidget {
  final String? text;

  const FormError(this.text, {super.key});

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox(height: 20)
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Semantics(
            liveRegion: true,
            child: Txt(text!, color: AppColors.red),
          ),
        );
}

/// A row with a switch.
class SwitchRow extends StatelessWidget {
  final String title;
  final String? detail;
  final bool on;
  final ValueChanged<bool> onChanged;

  const SwitchRow(
    this.title, {
    super.key,
    this.detail,
    required this.on,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt(title, size: AppText.bodyLg),
              if (detail != null)
                Txt.sub(detail!, size: AppText.label, height: 1.35),
            ],
          ),
        ),
        Semantics(
          label: title,
          child: Switch(value: on, onChanged: onChanged),
        ),
      ],
    ),
  );
}

/// One quiet line where a list would be.
class EmptyLine extends StatelessWidget {
  final String text;

  const EmptyLine(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Txt(text, color: AppColors.ink2, height: 1.45),
  );
}

/// Up to today, starting from [current] when there is one.
Future<String?> pickDate(BuildContext context, String? current) async {
  final now = DateTime.parse(todayStr());
  var start = current == null
      ? DateTime(now.year - 30)
      : DateTime.parse(current);
  if (start.isAfter(now)) start = now;
  final d = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: DateTime(1800),
    lastDate: now,
  );
  return d == null ? null : ymd(d);
}
