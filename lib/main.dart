import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/api.dart';
import 'data/device_io.dart'
    if (dart.library.js_interop) 'data/device_web.dart';
import 'data/files.dart';
import 'data/session.dart';
import 'data/store.dart';
import 'nav.dart';
import 'platform.dart';
import 'screens/auth_screen.dart';
import 'screens/desktop_shell.dart';
import 'screens/home_shell.dart';
import 'screens/start_screen.dart';
import 'services/reminder.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) webLayout.start();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  final session = Session(Api(apiUrl), DeviceSecretStore());
  await session.load();
  final (db, files) = await openDevice();
  final store = Store(db, session, FileBox(files, session.api));
  await store.load();
  if (session.signedIn) await store.attach();
  Reminder.follow(store);
  runApp(BrikkhoApp(session: session, store: store));
}

class BrikkhoApp extends StatelessWidget {
  final Session session;
  final Store store;

  const BrikkhoApp({super.key, required this.session, required this.store});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      ChangeNotifierProvider.value(value: store),
      ChangeNotifierProvider(create: (_) => TreeNav()),
    ],
    child: ListenableBuilder(
      listenable: webLayout,
      builder: (context, _) => MaterialApp(
        key: ValueKey(webLayout.wide),
        scrollBehavior: kIsWeb ? const _WebScroll() : null,
        title: 'পারিবারিক বৃক্ষ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('bn'),
        supportedLocales: const [Locale('bn'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const _Gate(),
      ),
    ),
  );
}

/// Sign-in, the first steps, or the app. When a sign-in ends by itself,
/// whatever is open over the app is closed so the sign-in page is what shows.
class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  bool _wasIn = false;

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select<Session, bool>((s) => s.signedIn);
    if (_wasIn && !signedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
    _wasIn = signedIn;
    final stage = context.select<Store, Stage>((s) => s.stage);
    if (!signedIn) return const AuthScreen();
    return switch (stage) {
      Stage.loading => const LoadingScreen(),
      Stage.start => const StartScreen(),
      Stage.ready => isDesktop ? const DesktopShell() : const HomeShell(),
    };
  }
}

/// Lets a mouse drag what scrolls sideways, as a finger does.
class _WebScroll extends MaterialScrollBehavior {
  const _WebScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
