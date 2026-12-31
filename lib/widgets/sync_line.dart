import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/fmt.dart';
import 'parts.dart';

/// Says when something here has not reached the server. Nothing to say, and
/// it takes no room.
class SyncLine extends StatelessWidget {
  const SyncLine({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final (icon, text) = switch (s) {
      Store(refused: > 0) => (
        LucideIcons.triangleAlert,
        '${bn(s.refused)}টি তথ্য সার্ভার নেয়নি · সেটিং দেখুন',
      ),
      Store(status: SyncStatus.offline) => (
        LucideIcons.cloudOff,
        s.pending == 0
            ? 'অফলাইনে আছেন · লেখা যাবে, পরে সার্ভারে যাবে'
            : 'অফলাইনে আছেন · ${bn(s.pending)}টি তথ্য পরে যাবে',
      ),
      Store(status: SyncStatus.failed) => (
        LucideIcons.cloudAlert,
        s.syncError ?? 'সিঙ্ক হয়নি',
      ),
      _ => (null, ''),
    };
    if (icon == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Pill(
          text,
          icon: icon,
          bg: AppColors.amberSoft,
          fg: AppColors.amberInk,
        ),
      ),
    );
  }
}
