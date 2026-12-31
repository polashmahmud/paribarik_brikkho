import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/social_links.dart';

/// A platform's mark. The icon set has none of the brands.
class SocialBadge extends StatelessWidget {
  final SocialKind kind;
  final double size;

  const SocialBadge(this.kind, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: AppColors.posSoft,
    child: MediaQuery.withNoTextScaling(
      child: Text(
        kind.badge,
        style: TextStyle(
          fontSize: size * (kind.badge.length > 2 ? 0.3 : 0.42),
          fontWeight: FontWeight.w700,
          color: AppColors.green,
        ),
      ),
    ),
  );
}
