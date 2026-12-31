import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../data/session.dart';
import '../data/store.dart';
import '../nav.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../widgets/parts.dart';
import 'home_shell.dart';

/// The app in a window: the sidebar with the rest beside it.
class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key});

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell>
    with WidgetsBindingObserver, ShellStart {
  late final _nav = context.read<TreeNav>();
  late final AppLifecycleListener _life;
  late final Timer _often;
  ModalRoute<void>? _route;

  @override
  void initState() {
    super.initState();
    // Back at the window, and now and then while it is left open: fetch what
    // other devices added, and turn the day over if it changed.
    _life = AppLifecycleListener(onResume: _refresh);
    _often = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addObserver(this);
  }

  /// The browser's back button: closes the page open in this part, then goes
  /// to the first part, then leaves.
  @override
  Future<bool> didPopRoute() async {
    if (!(_route?.isCurrent ?? true)) return false;
    if (await _nav.pages[_nav.tab].currentState?.maybePop() ?? false) {
      return true;
    }
    if (_nav.tab != TreeNav.tree) {
      _nav.go(TreeNav.tree);
      return true;
    }
    if (!mounted) return false;
    final s = context.read<Store>();
    if (!_nav.canGoBack(s)) return false;
    _nav.goBack(s);
    return true;
  }

  void _refresh() {
    // The date is not in the store, so ask everything to look again.
    context.read<Store>().touch();
    context.read<Store>().sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _often.cancel();
    _life.dispose();
    super.dispose();
  }

  /// By the place of the key, not its letter: with a Bangla keyboard the
  /// letters are others.
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !(_route?.isCurrent ?? true)) return false;
    final key = e.physicalKey;
    final keys = HardwareKeyboard.instance;
    if (key == PhysicalKeyboardKey.escape) {
      _nav.pages[_nav.tab].currentState?.maybePop();
      return true;
    }
    if (!kIsWeb && key == PhysicalKeyboardKey.f5) {
      context.read<Store>().sync();
      return true;
    }
    // AltGr arrives as Ctrl and Alt together.
    final held = keys.isControlPressed || (kIsWeb && keys.isMetaPressed);
    if (!held || keys.isAltPressed || keys.isShiftPressed) return false;
    // A browser keeps the others for itself.
    if (kIsWeb && key != PhysicalKeyboardKey.keyF) return false;
    final tab = const [
      PhysicalKeyboardKey.digit1,
      PhysicalKeyboardKey.digit2,
      PhysicalKeyboardKey.digit3,
      PhysicalKeyboardKey.digit4,
    ].indexOf(key);
    if (tab >= 0) {
      if (tab != _nav.tab) _nav.go(tab);
      return true;
    }
    if (key == PhysicalKeyboardKey.keyN) {
      final s = context.read<Store>();
      final middle = _nav.middle(s);
      final pages = _nav.pages[TreeNav.tree].currentState!;
      if (_nav.tab != TreeNav.tree) _nav.go(TreeNav.tree);
      // A form may be open there already.
      if (s.canEdit && middle != null && !pages.canPop()) {
        addRelative(pages.context, middle);
      }
      return true;
    }
    if (key == PhysicalKeyboardKey.keyF) {
      if (_nav.pages[TreeNav.list].currentState!.canPop()) return true;
      if (_nav.tab != TreeNav.list) _nav.go(TreeNav.list);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _nav.search.requestFocus(),
      );
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.page,
    child: ListenableBuilder(
      listenable: _nav,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(_nav),
          Expanded(
            child: IndexedStack(
              index: _nav.tab,
              children: [
                for (final (i, t) in tabs.indexed)
                  // A part out of sight must not take the Tab key.
                  ExcludeFocus(
                    excluding: i != _nav.tab,
                    child: Navigator(
                      key: _nav.pages[i],
                      onGenerateRoute: (_) => PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => Scaffold(body: t.$3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Sidebar extends StatelessWidget {
  final TreeNav nav;

  const _Sidebar(this.nav);

  @override
  Widget build(BuildContext context) => Container(
    width: 212,
    color: AppColors.soft,
    padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              AppMark(size: 36),
              SizedBox(width: 10),
              Expanded(
                child: Txt.b(
                  'পারিবারিক বৃক্ষ',
                  size: AppText.section,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        for (final (i, t) in tabs.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              selected: i == nav.tab,
              child: Tooltip(
                message: kIsWeb ? '' : 'Ctrl+${i + 1}',
                excludeFromSemantics: true,
                child: Tap(
                  key: ValueKey('tab_$i'),
                  onTap: () => nav.go(i),
                  child: AnimatedContainer(
                    duration: motion(context, tapDuration),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: i == nav.tab
                          ? AppColors.greenSoft
                          : const Color(0x001F5C3F),
                      borderRadius: BorderRadius.circular(AppRadius.inner),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          t.$1,
                          size: AppIcon.s20,
                          color: i == nav.tab
                              ? AppColors.green
                              : AppColors.ink2,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Txt(
                            t.$2,
                            size: AppText.bodyLg,
                            maxLines: 1,
                            color: i == nav.tab
                                ? AppColors.green
                                : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        const Spacer(),
        const _SyncFoot(),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Txt.sub(
            bn(context.watch<Session>().account?.phone ?? ''),
            maxLines: 1,
          ),
        ),
      ],
    ),
  );
}

/// Whether what is here has reached the server. Pressing it tries again now.
class _SyncFoot extends StatelessWidget {
  const _SyncFoot();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    final (icon, text, warn) = switch (s) {
      Store(refused: > 0) => (
        LucideIcons.triangleAlert,
        '${bn(s.refused)}টি তথ্য সার্ভার নেয়নি, সেটিং দেখুন',
        true,
      ),
      Store(status: SyncStatus.offline) => (
        LucideIcons.cloudOff,
        s.pending == 0
            ? 'অফলাইনে আছেন। লেখা যাবে, পরে সার্ভারে যাবে'
            : 'অফলাইনে আছেন। ${bn(s.pending)}টি তথ্য পরে যাবে',
        true,
      ),
      Store(status: SyncStatus.failed) => (
        LucideIcons.cloudAlert,
        s.syncError ?? 'সিঙ্ক হয়নি',
        true,
      ),
      Store(status: SyncStatus.syncing) => (
        LucideIcons.refreshCw,
        'মিলিয়ে নেওয়া হচ্ছে…',
        false,
      ),
      Store(pending: > 0) => (
        LucideIcons.cloudUpload,
        '${bn(s.pending)}টি তথ্য পাঠানো বাকি',
        false,
      ),
      _ => (LucideIcons.cloudCheck, 'সব তথ্য সার্ভারে আছে', false),
    };
    final color = warn ? AppColors.amberInk : AppColors.ink2;
    return Tooltip(
      message: kIsWeb ? 'এখনই মিলিয়ে নিন' : 'এখনই মিলিয়ে নিন (F5)',
      excludeFromSemantics: true,
      child: Tap(
        key: const ValueKey('sync'),
        onTap: s.status == SyncStatus.syncing ? null : s.sync,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: warn ? AppColors.amberSoft : null,
            borderRadius: BorderRadius.circular(AppRadius.inner),
          ),
          child: Row(
            children: [
              Icon(icon, size: AppIcon.s16, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Txt(
                  text,
                  size: AppText.label,
                  color: color,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
