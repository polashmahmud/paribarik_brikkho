import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paribarik_brikkho/data/store.dart';
import 'package:paribarik_brikkho/main.dart';
import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/tree_edit.dart';

import 'fakes.dart';

Finder key(String k) => find.byKey(ValueKey(k));

Future<void> loadFonts() async {
  final font = FontLoader('Li Ador Noirrit')
    ..addFont(rootBundle.load('assets/fonts/LiAdorNoirrit-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/LiAdorNoirrit-Bold.ttf'));
  await font.load();
}

/// Runs [body] as the phone app and as the Windows app, each in its smallest
/// size, with ordinary and with large text. An overflow anywhere fails it.
void appTest(String name, Future<void> Function(Driver d) body) {
  for (final text in [1.0, 1.4]) {
    testWidgets(
      '$name (text ×$text)',
      (t) async {
        final d = Driver(t);
        await d.open(text: text);
        await body(d);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );
  }
}

/// Uses the app as a person would.
class Driver {
  final WidgetTester t;
  final server = FakeServer();
  late final Phone phone;

  Driver(this.t);

  Store get store => phone.store;
  bool get window => defaultTargetPlatform == TargetPlatform.windows;

  Relative named(String name) =>
      store.graph.all.singleWhere((p) => p.name == name);

  Future<void> open({double text = 1, Size? size}) async {
    t.view.physicalSize =
        size ?? (window ? const Size(1008, 600) : const Size(360, 640));
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    phone = (await t.runAsync(() => Phone.start(server.client)))!;
    addTearDown(store.dispose);
    await t.pumpWidget(BrikkhoApp(session: phone.session, store: store));
    await t.pumpAndSettle();
  }

  /// The database answers on real time, not on the test's clock.
  Future<void> settle() async {
    for (var i = 0; i < 15; i++) {
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pumpAndSettle();
  }

  /// Lists build only what is near the screen, so look down, then up.
  Future<void> reach(Finder f) async {
    final lists = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .hitTestable();
    for (var n = lists.evaluate().length - 1; n >= 0; n--) {
      for (final by in [-250.0, 250.0]) {
        for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
          if (n >= lists.evaluate().length) break;
          // By its edge, where no field takes the drag for itself.
          await t.dragFrom(
            t.getRect(lists.at(n)).centerLeft + const Offset(3, 0),
            Offset(0, by),
          );
          await t.pumpAndSettle();
        }
      }
    }
    expect(f, findsOneWidget);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  Future<void> tap(Object what) async {
    final f = what is Finder ? what : key('$what');
    await reach(f);
    await t.tap(f);
    await settle();
  }

  Future<void> type(String k, String text) async {
    final f = find.descendant(of: key(k), matching: find.byType(EditableText));
    await reach(f);
    await t.enterText(f, text);
    await t.pumpAndSettle();
  }

  Future<void> back() async {
    await t.runAsync(() => t.binding.handlePopRoute());
    await settle();
  }

  Future<void> signUp({String number = '০১৭১২৩৪৫৬৭৮'}) async {
    await tap(find.text('নতুন? অ্যাকাউন্ট খুলুন'));
    await type('phone', number);
    await type('pin', '482915');
    await type('pin_again', '482915');
    await tap('submit');
  }

  Future<void> begin() async {
    await signUp();
    await type('start_name', 'পলাশ মাহমুদ');
    await tap('seg_m');
    await tap('start');
  }

  /// A small family, put there without going through the forms.
  Future<void> family({Relative? also, bool signedIn = false}) async {
    if (!signedIn) await signUp();
    await t.runAsync(() async {
      final ed = TreeEditor(const [])
        ..add(Relative(id: 'me', name: 'পলাশ মাহমুদ'))
        ..add(Relative(id: 'f', name: 'আব্দুল করিম', phones: ['01711234567']))
        ..add(Relative(id: 'm', name: 'রাবেয়া খাতুন', gender: 'f'))
        ..add(Relative(id: 'm2', name: 'জোহরা বেগম', gender: 'f'))
        ..add(Relative(id: 'b', name: 'শাকিল আহমেদ'))
        ..add(Relative(id: 'fb', name: 'আব্দুর রহিম'))
        ..add(Relative(id: 'gf', name: 'মজিদ', dead: true, death: '2019-12-27'))
        ..addMarriage('f', 'm')
        ..addMarriage('f', 'm2')
        ..wire(RelKind.father, 'f', 'gf')
        ..wire(RelKind.brother, 'f', 'fb')
        ..wire(RelKind.son, 'f', 'me', otherParent: 'm')
        ..wire(RelKind.son, 'f', 'b', otherParent: 'm');
      if (also != null) ed.add(also);
      await store.setSelf('me');
      await store.apply(ed);
      await store.sync();
    });
    await settle();
  }
}
