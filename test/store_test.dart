import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paribarik_brikkho/data/api.dart';
import 'package:paribarik_brikkho/data/store.dart';
import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/tree_edit.dart';

import 'support/fakes.dart';

Relative person(String id, String name, {String g = 'm', String? photo}) =>
    Relative(id: id, name: name, gender: g, photoId: photo);

extension on Store {
  Future<Future<void> Function()> put(Relative p) =>
      apply(TreeEditor(graph.all)..add(p));
  List<String> get names => [for (final p in graph.real) p.name]..sort();
}

void main() {
  const theirs = '01812345678';
  late FakeServer server;
  late Phone a;
  setUp(() async {
    server = FakeServer();
    a = await Phone.start(server.client);
    await a.login();
  });
  tearDown(() => a.store.dispose());

  Future<Phone> other([String phone = ownPhone]) async {
    final b = await Phone.start(server.client);
    addTearDown(b.store.dispose);
    await b.login(phone);
    return b;
  }

  Future<Phone> joined({String role = 'viewer'}) async {
    await a.store.put(person('p1', 'করিম'));
    await a.store.sync();
    await a.store.renewCode();
    final b = await other(theirs);
    await b.store.join(a.store.code!);
    if (role == 'editor') {
      await a.store.sync();
      await a.store.setRole(a.store.members.last, Role.editor);
      await b.store.sync();
    }
    return b;
  }

  test('written offline, then seen on the other phone', () async {
    server.offline = true;
    await a.store.put(person('p1', 'করিম'));
    await a.store.setSelf('p1');
    await a.store.sync();
    expect(a.store.status, SyncStatus.offline);
    expect(a.store.pending, 1);

    server.offline = false;
    await a.store.sync();
    expect(a.store.pending, 0);
    final b = await other();
    expect(b.store.me!.name, 'করিম');
    expect(b.store.stage, Stage.ready);
  });

  test('a delete unlinks everyone, and undo returns them', () async {
    final ed = TreeEditor(const [])
      ..add(person('f', 'করিম'))
      ..add(person('m', 'রাবেয়া', g: 'f'))
      ..add(person('c', 'পলাশ'))
      ..wire(RelKind.father, 'c', 'f')
      ..wire(RelKind.mother, 'c', 'm');
    await a.store.apply(ed);
    final undo = await a.store.apply(
      TreeEditor(a.store.graph.all)..delete('c'),
    );
    expect(a.store.names, ['করিম', 'রাবেয়া']);
    await a.store.sync();
    expect(server.rows['c']!['deleted'], isTrue);
    await undo();
    expect(a.store.graph['c']!.fatherId, 'f');
    await a.store.sync();
    expect(server.rows['c']!['deleted'], isFalse);
  });

  test('what the server refused can go again, or be given up', () async {
    server.refuse.add('p1');
    await a.store.put(person('p1', 'করিম'));
    await a.store.sync();
    expect([a.store.refused, a.store.pending], [1, 0]);
    server.refuse.clear();
    await a.store.retryRefused();
    await a.store.sync();
    expect([a.store.refused, a.store.pending], [0, 0]);

    server.refuse.add('p1');
    await a.store.put(person('p1', 'বদলানো'));
    await a.store.sync();
    expect(a.store.names, ['বদলানো']);
    await a.store.dropRefused();
    expect(a.store.names, ['করিম']);
    expect(a.store.refused, 0);
  });

  group('sharing', () {
    test('a code lets another in to look, and the owner to edit', () async {
      final b = await joined();
      expect(b.store.names, ['করিম']);
      expect(b.store.role, Role.viewer);
      expect(b.store.code, isNull);
      expect(b.store.members.first.phone, isNull);
      expect(() => b.store.put(person('x', 'না')), throwsStateError);

      await a.store.sync();
      expect(a.store.members.last.phone, theirs);
      await a.store.setRole(a.store.members.last, Role.editor);
      await b.store.sync();
      await b.store.put(person('p2', 'মিতু', g: 'f'));
      await b.store.setSelf('p2');
      await b.store.sync();
      await a.store.sync();
      expect(a.store.names, ['করিম', 'মিতু']);
      // Each is someone else in it.
      expect(a.store.me, isNull);
      expect(a.store.members.last.selfId, 'p2');
    });

    test("one's own tree waits, and comes back on leaving", () async {
      await a.store.put(person('p1', 'করিম'));
      await a.store.sync();
      await a.store.renewCode();
      final b = await other(theirs);
      await b.store.put(person('q1', 'নিজের'));
      // Not sent yet: joining sends it first.
      await b.store.join(a.store.code!);
      expect(server.treeOf(theirs).rows.keys, ['q1']);
      expect(server.treeOf(ownPhone).rows.keys, ['p1']);
      expect(b.store.names, ['করিম']);
      expect(b.store.takeNotice(), isNull);
      await b.store.leave();
      expect(b.store.names, ['নিজের']);
      expect(b.store.isOwner, isTrue);
    });

    test('a wrong code changes nothing', () async {
      await a.store.put(person('p1', 'করিম'));
      await expectLater(
        a.store.join('ZZZZZ-ZZZZZ'),
        throwsA(isA<ApiException>()),
      );
      expect(a.store.names, ['করিম']);
      expect(a.store.isOwner, isTrue);
    });

    test('someone taken out loses it all, and nothing of it leaks', () async {
      final b = await joined(role: 'editor');
      final code = a.store.code;
      await b.store.setReminds(Remind.death, false);
      // Still to be sent when they are taken out.
      server.offline = true;
      final undo = await b.store.put(person('p9', 'শেষ লেখা'));
      server.offline = false;
      await a.store.removeMember(a.store.members.last);
      expect(a.store.code, isNot(code));
      await b.store.sync();
      expect(b.store.names, isEmpty);
      expect(b.store.isOwner, isTrue);
      expect(b.store.takeNotice(), contains('নিজের বৃক্ষ'));
      expect(b.store.takeNotice(), isNull);
      expect(b.store.reminds(Remind.death), isFalse);
      await undo();
      await b.store.sync();
      expect(server.treeOf(theirs).rows, isEmpty);
      expect(server.treeOf(ownPhone).rows.keys, ['p1']);
    });

    test('an editor made a viewer keeps what was refused in sight', () async {
      final b = await joined(role: 'editor');
      await b.store.put(person('p2', 'মিতু', g: 'f'));
      await a.store.setRole(a.store.members.last, Role.viewer);
      await b.store.sync();
      expect(b.store.canEdit, isFalse);
      expect(b.store.refused, 1);
      await b.store.dropRefused();
      expect(b.store.names, ['করিম']);
    });
  });

  group('files', () {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 13, 10, 13, 10, 45, 45, 0]);

    test('wait on the phone while offline, then reach the other', () async {
      server.offline = true;
      final id = await a.store.addFile(bytes);
      await a.store.put(person('p1', 'করিম', photo: id));
      await a.store.sync();
      expect(a.store.pending, 2);
      expect(await a.store.files.get(id), bytes);

      server.offline = false;
      await a.store.sync();
      expect(a.store.pending, 0);
      final b = await other();
      expect(await b.store.files.get(b.store.graph['p1']!.photoId!), bytes);
      // Once seen it opens with no internet.
      server.offline = true;
      expect(await b.store.files.get(id), bytes);
    });

    test('one refused blocks nothing and can be sent again', () async {
      server.refuseFiles = 422;
      final id = await a.store.addFile(bytes);
      await a.store.put(person('p1', 'করিম'));
      await a.store.sync();
      expect([a.store.refused, a.store.pending], [1, 0]);
      expect(server.rows.keys, ['p1']);
      server.refuseFiles = null;
      await a.store.retryRefused();
      await a.store.sync();
      expect(a.store.refused, 0);
      expect(server.files.keys, [id]);
    });

    test('leave with the account', () async {
      final id = await a.store.addFile(bytes);
      await a.store.sync();
      server.files.clear();
      await a.session.logout();
      await a.store.detach();
      await expectLater(a.store.files.get(id), throwsA(anything));
    });
  });

  test('another account starts empty', () async {
    await a.store.put(person('p1', 'করিম'));
    await a.store.sync();
    await a.session.logout();
    await a.login(theirs);
    expect(a.store.graph.all, isEmpty);
    expect(a.store.stage, Stage.start);
  });

  test('nothing is taken for empty before the server answers', () async {
    final b = await Phone.start(server.client);
    addTearDown(b.store.dispose);
    await b.session.login(theirs, '482915');
    server.offline = true;
    await b.store.attach();
    await b.store.sync();
    expect(b.store.stage, Stage.loading);
    server.offline = false;
    await b.store.sync();
    expect(b.store.stage, Stage.start);
  });

  test('a reset empties the tree for all who share it', () async {
    final b = await joined();
    await a.store.setSelf('p1');
    await a.store.apply(
      TreeEditor(a.store.graph.all)
        ..people.addAll({
          for (var i = 0; i < 900; i++) 'n$i': person('n$i', 'জন $i'),
        }),
    );
    server.offline = true;
    await expectLater(a.store.reset((_) {}), throwsA(isA<ApiException>()));
    expect(a.store.graph.all, hasLength(901));
    server.offline = false;

    final steps = <double>[];
    await a.store.reset(steps.add);
    expect((steps.first, steps.last), (0, 1));
    expect([...steps]..sort(), steps);
    expect(server.rows.values, everyElement(containsPair('deleted', true)));
    expect(a.store.stage, Stage.start);
    expect(a.store.members, hasLength(2));
    await b.store.sync();
    expect(b.store.graph.all, isEmpty);
    // Nobody to begin with, and not theirs to begin.
    expect(b.store.stage, Stage.ready);
    await expectLater(b.store.reset((_) {}), throwsA(isA<ApiException>()));

    await a.store.put(person('z', 'নতুন'));
    await a.store.sync();
    await b.store.sync();
    expect(b.store.names, ['নতুন']);
  });
}
