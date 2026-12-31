import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/fmt.dart';
import 'parts.dart';

/// A step's number in a circle.
class StepNumber extends StatelessWidget {
  final int number;
  final double size;

  const StepNumber(this.number, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(color: AppColors.soft, shape: BoxShape.circle),
      child: Center(
        child: MediaQuery.withNoTextScaling(
          child: Txt.b(bn(number), size: size * 0.5, color: AppColors.ink2),
        ),
      ),
    ),
  );
}

/// What to do, in order.
class NumberedSteps extends StatelessWidget {
  final List<String> steps;

  const NumberedSteps(this.steps, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, text) in steps.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StepNumber(i + 1),
              const SizedBox(width: 10),
              Expanded(child: Txt(text, color: AppColors.ink2, height: 1.45)),
            ],
          ),
        ),
    ],
  );
}
