import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/tree_edit.dart';

import 'support/driver.dart';
import 'support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  const theirs = '01812345678';

  /// Another account's phone, with no screen.
  Future<Phone> other(Driver d) async {
    final p = (await d.t.runAsync(() async {
      final p = await Phone.start(d.server.client);
      await p.login(theirs);
      return p;
    }))!;
    addTearDown(p.store.dispose);
    return p;
  }

  appTest('the owner lets someone in and says what they may do', (d) async {
    await d.family();
    await d.tap('tab_3');
    await d.tap('members');
    await d.tap('make_code');
    final code = d.store.code!;
    expect(find.text('${code.substring(0, 5)}-${code.substring(5)}'), findsOne);

    final b = await other(d);
    await d.t.runAsync(() => b.store.join(code));
    await d.t.runAsync(d.store.sync);
    await d.settle();
    await d.tap('member_2');
    expect(find.text('০১৮১২৩৪৫৬৭৮'), findsWidgets);
    await d.tap('seg_Role.editor');
    expect(d.store.members.last.role, Role.editor);
    await d.tap('member_link');
    await d.tap('pick_b');
    expect(d.store.members.last.selfId, 'b');
    await d.t.runAsync(b.store.sync);
    expect(b.store.me!.id, 'b');
    expect(b.store.canEdit, isTrue);

    // Said in place when there is no internet.
    d.server.offline = true;
    await d.tap('seg_Role.viewer');
    expect(d.store.members.last.role, Role.editor);
    expect(find.textContaining('ইন্টারনেট'), findsWidgets);
    d.server.offline = false;
    await d.tap('member_remove');
    await d.tap(find.text('সরিয়ে দিন'));
    expect(d.store.members, hasLength(1));
    expect(d.store.code, isNot(code));
    await d.tap('new_code');
    await d.tap(find.text('নতুন কোড নিন'));
    await d.tap('stop_code');
    await d.tap(find.text('বন্ধ করুন').last);
    expect(d.store.code, isNull);
    expect(key('make_code'), findsOneWidget);
  });

  appTest('a viewer joins, looks around and leaves', (d) async {
    await d.signUp(number: '০১৯১২৩৪৫৬৭৮');
    final b = await other(d);
    await d.t.runAsync(() async {
      final s = b.store;
      await s.apply(
        TreeEditor(const [])
          ..add(Relative(id: 'x', name: 'করিম'))
          ..add(Relative(id: 'y', name: 'পলাশ', fatherId: 'x')),
      );
      await s.sync();
      await s.renewCode();
    });
    await d.tap('join');
    await d.type('join_code', 'ভুল');
    await d.tap('join_ok');
    expect(find.textContaining('কোনো বৃক্ষ নেই'), findsOneWidget);
    await d.type('join_code', b.store.code!.toLowerCase());
    await d.tap('join_ok');
    expect(d.store.role, Role.viewer);

    // The first thing asked is who they are; nothing offers to change it.
    await d.tap('pick_self');
    await d.tap('pick_y');
    expect(d.store.me!.id, 'y');
    for (final k in ['add_any', 'add_mother', 'add_son', 'add_spouse']) {
      expect(key(k), findsNothing);
    }
    await d.tap('middle');
    expect(key('edit'), findsNothing);
    expect(key('delete'), findsNothing);
    await d.back();
    await d.tap('tab_1');
    expect(key('add'), findsNothing);
    await d.tap('tab_3');
    expect(key('reset'), findsNothing);
    await d.tap('members');
    expect(key('make_code'), findsNothing);
    await d.tap('leave');
    await d.tap(find.text('ছেড়ে যান').last);
    expect(d.store.isOwner, isTrue);
    expect(key('start_name'), findsOneWidget);
  });

  appTest('taken out while looking, one is told so', (d) async {
    await d.signUp();
    final b = await other(d);
    await d.t.runAsync(() async {
      await b.store.apply(
        TreeEditor(const [])..add(Relative(id: 'x', name: 'করিম')),
      );
      await b.store.sync();
      await b.store.renewCode();
      await d.store.join(b.store.code!);
    });
    await d.settle();
    await d.t.runAsync(() async {
      await b.store.sync();
      await b.store.removeMember(b.store.members.last);
      await d.store.sync();
    });
    await d.settle();
    expect(d.store.graph.all, isEmpty);
    expect(key('start_name'), findsOneWidget);
  });

  appTest('a sign-in ended by the server asks for the PIN again', (d) async {
    await d.family();
    d.server.revoked = true;
    await d.t.runAsync(d.store.sync);
    await d.settle();
    expect(find.textContaining('মেয়াদ শেষ'), findsOneWidget);
    d.server.revoked = false;
    await d.type('pin', '482915');
    await d.tap('submit');
    expect(key('middle'), findsOneWidget);
  });

  testWidgets('the keyboard, in a window', (t) async {
    final d = Driver(t);
    await d.open();
    await d.family();
    Future<void> ctrl(LogicalKeyboardKey k) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.control);
      await t.sendKeyEvent(k);
      await t.sendKeyUpEvent(LogicalKeyboardKey.control);
      await d.settle();
    }

    await ctrl(LogicalKeyboardKey.keyN);
    expect(key('rel_son'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await d.settle();
    expect(key('rel_son'), findsNothing);
    await ctrl(LogicalKeyboardKey.digit3);
    expect(find.text('আসন্ন জন্মদিন'), findsOneWidget);
    await ctrl(LogicalKeyboardKey.keyF);
    final box = t.widget<EditableText>(
      find.descendant(of: key('search'), matching: find.byType(EditableText)),
    );
    expect(box.focusNode.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
