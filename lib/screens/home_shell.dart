import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../nav.dart';
import '../services/reminder.dart';
import '../theme.dart';
import '../widgets/parts.dart';
import 'days_screen.dart';
import 'people_screen.dart';
import 'settings_screen.dart';
import 'tree_screen.dart';

/// The parts of the app, in the order `TreeNav` numbers them.
const tabs = <(IconData, String, Widget)>[
  (LucideIcons.treeDeciduous, 'বৃক্ষ', TreeScreen()),
  (LucideIcons.users, 'তালিকা', PeopleScreen()),
  (LucideIcons.cake, 'দিন', DaysScreen()),
  (LucideIcons.settings2, 'সেটিং', SettingsScreen()),
];

/// What both shells do: start at the tree, say what the store has to say,
/// and ask once whether this device may remind.
mixin ShellStart<T extends StatefulWidget> on State<T> {
  late final Store _store = context.read<Store>();

  @override
  void initState() {
    super.initState();
    context.read<TreeNav>().reset();
    _store.addListener(_tell);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tell();
      if (_store.askedToNotify) return;
      _store.setAskedToNotify();
      Reminder.askPermission();
    });
  }

  void _tell() {
    if (!mounted) return;
    if (_store.takeNotice() case final notice?) {
      showToast(ScaffoldMessenger.of(context), notice);
    }
  }

  @override
  void dispose() {
    _store.removeListener(_tell);
    super.dispose();
  }
}

/// The app on a phone: the tabs along the bottom. In a window it is
/// `DesktopShell`.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with ShellStart {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Coming back to the app: fetch what other devices added, and turn the
    // day over if it changed.
    _life = AppLifecycleListener(
      onResume: () {
        // The date is not in the store, so ask everything to look again.
        context.read<Store>()
          ..touch()
          ..sync();
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final nav = context.watch<TreeNav>();
    final back = nav.tab == TreeNav.tree && nav.canGoBack(s);
    return PopScope(
      canPop: nav.tab == TreeNav.tree && !back,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        back ? nav.goBack(s) : nav.go(TreeNav.tree);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: nav.tab,
            children: [for (final t in tabs) t.$3],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.raised,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: AppColors.shadow,
            ),
            child: Row(
              children: [
                for (final (i, t) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == nav.tab,
                      child: Tap(
                        key: ValueKey('tab_$i'),
                        onTap: () => nav.go(i),
                        child: AnimatedContainer(
                          duration: motion(context, tapDuration),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: i == nav.tab ? AppColors.greenSoft : null,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                t.$1,
                                size: AppIcon.s20,
                                color: i == nav.tab
                                    ? AppColors.green
                                    : AppColors.ink3,
                              ),
                              const SizedBox(height: 3),
                              Txt(
                                t.$2,
                                size: AppText.meta,
                                maxLines: 1,
                                color: i == nav.tab
                                    ? AppColors.green
                                    : AppColors.ink3,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tab's own heading, with its one tool.
class TabTitle extends StatelessWidget {
  final String title;
  final String detail;
  final Widget? action;

  const TabTitle(this.title, this.detail, {super.key, this.action});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.b(title, size: AppText.pageTitle, height: 1.25),
              Txt(detail, color: AppColors.ink2, height: 1.4),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    ),
  );
}
