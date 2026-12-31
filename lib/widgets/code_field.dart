import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'parts.dart';

/// A six-digit PIN: a box for each digit over one real input, so that pasting
/// and autofill work. The digits themselves are never shown.
class CodeField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String? autofill;
  final VoidCallback? onDone;

  const CodeField(
    this.label,
    this.controller, {
    super.key,
    this.autofill,
    this.onDone,
  });

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  static const _length = 6;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Txt.sub(widget.label, size: AppText.label, color: AppColors.ink2),
      const SizedBox(height: 6),
      Stack(
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([widget.controller, _focus]),
            builder: (context, _) {
              final typed = widget.controller.text.length;
              final at = typed < _length ? typed : _length - 1;
              return Row(
                children: [
                  for (var i = 0; i < _length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: AnimatedContainer(
                        duration: motion(context, tapDuration),
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(AppRadius.tile),
                          boxShadow: [
                            BoxShadow(
                              color: _focus.hasFocus && i == at
                                  ? AppColors.greenSoft
                                  : const Color(0x001F5C3F),
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: i < typed
                            ? const SizedBox.square(
                                dimension: 11,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: AppColors.ink,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: Semantics(
                label: widget.label,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  obscureText: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9০-৯]')),
                    LengthLimitingTextInputFormatter(_length),
                  ],
                  autofillHints: widget.autofill == null
                      ? null
                      : [widget.autofill!],
                  textInputAction: widget.onDone == null
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onSubmitted: widget.onDone == null
                      ? null
                      : (_) => widget.onDone!(),
                  decoration: bareInput(null),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
