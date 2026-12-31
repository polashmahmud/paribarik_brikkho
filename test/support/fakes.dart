import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paribarik_brikkho/data/api.dart';
import 'package:paribarik_brikkho/data/device_io.dart';
import 'package:paribarik_brikkho/data/files.dart';
import 'package:paribarik_brikkho/data/local_db.dart';
import 'package:paribarik_brikkho/data/session.dart';
import 'package:paribarik_brikkho/data/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const ownPhone = '01712345678';

class MemorySecrets implements SecretStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async =>
      value == null ? values.remove(key) : values[key] = value;
}

/// One account's own tree. Its id is ten times the account's.
class FakeTree {
  final int owner;
  final rows = <String, Map<String, dynamic>>{};
  String? code;
  String? self;

  /// Account id to `{role, self_id}`.
  final members = <int, Map<String, dynamic>>{};

  FakeTree(this.owner);

  int get id => owner * 10;
}

/// core-api in miniature: the same sync and sharing rules, held in memory.
/// An account's token is its number in [accounts].
class FakeServer {
  final accounts = <String>[];
  final trees = <int, FakeTree>{};
  int rev = 0;
  int _codes = 0;
  bool offline = false;
  bool revoked = false;
  final refuse = <String>{};

  /// File id to its bytes, and what to answer instead of taking one.
  final files = <String, List<int>>{};
  int? refuseFiles;

  /// Runs while a sync request is in the air.
  Future<void> Function()? during;

  FakeTree treeOf(String phone) => _own(accounts.indexOf(phone) + 1);

  /// The people in the tree of whoever signed up first.
  Map<String, Map<String, dynamic>> get rows => treeOf(accounts.first).rows;

  FakeTree _own(int user) => trees[user] ??= FakeTree(user);
  FakeTree _in(int user) =>
      trees.values.where((t) => t.members.containsKey(user)).firstOrNull ??
      _own(user);

  http.Client get client => MockClient((req) async {
    if (offline) throw http.ClientException('offline');
    final path = req.url.path.replaceFirst('/api/v1/', '');
    if (path == 'auth/login' || path == 'auth/register') {
      final phone = (jsonDecode(req.body) as Map)['phone'] as String;
      if (!accounts.contains(phone)) accounts.add(phone);
      final id = accounts.indexOf(phone) + 1;
      return _json({
        'token': '$id',
        'user': {'id': id, 'phone': phone, 'name': null},
      });
    }
    if (revoked) return _json({'message': 'Unauthenticated.'}, 401);
    if (path == 'auth/logout') return _json({});
    final user = int.parse(req.headers['Authorization']!.split(' ').last);
    if (path.startsWith('tree/files/')) return _file(req, path);
    final body = req.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(req.body) as Map<String, dynamic>;
    if (path == 'tree/sync') {
      final tree = _in(user);
      if (body['tree'] != tree.id) {
        return _json({'message': 'বৃক্ষ বদলে গেছে।'}, 409);
      }
      final res = _sync(tree, body, _role(tree, user) != 'viewer');
      final d = during;
      during = null;
      await d?.call();
      return _json(res);
    }
    return _tree(req.method, path, user, body);
  });

  String _role(FakeTree t, int user) =>
      t.owner == user ? 'owner' : t.members[user]!['role'] as String;

  http.Response _tree(
    String method,
    String path,
    int user,
    Map<String, dynamic> body,
  ) {
    final tree = _in(user);
    final id = int.tryParse(path.split('/').last);
    switch ((method, path)) {
      case ('GET', 'tree'):
        break;
      case ('POST', 'tree/code'):
        tree.code = 'ABCDEFGH${22 + _codes++}';
      case ('DELETE', 'tree/code'):
        tree.code = null;
      case ('POST', 'tree/join'):
        final code = (body['code'] as String).toUpperCase().replaceAll(
          RegExp('[^A-Z0-9]'),
          '',
        );
        final to = trees.values.where((t) => t.code == code).firstOrNull;
        if (to == null) {
          return _json({
            'message': 'এই কোডে কোনো বৃক্ষ নেই।',
            'errors': {
              'code': ['এই কোডে কোনো বৃক্ষ নেই।'],
            },
          }, 422);
        }
        to.members[user] = {'role': 'viewer', 'self_id': null};
      case ('POST', 'tree/leave'):
        tree.members.remove(user);
      case ('PUT', 'tree/self'):
        final to = body['relative_id'] as String?;
        if (to != null && tree.rows[to]?['deleted'] != false) {
          return _json({'message': 'নেই'}, 422);
        }
        tree.owner == user
            ? tree.self = to
            : tree.members[user]!['self_id'] = to;
      case ('PATCH', _) when id != null:
        tree.members[id]!.addAll(body);
      case ('DELETE', _) when id != null:
        tree.members.remove(id);
        if (tree.code != null) tree.code = 'ABCDEFGH${22 + _codes++}';
      default:
        return _json({'message': 'Not found'}, 404);
    }
    return _json(_state(user));
  }

  Map<String, dynamic> _state(int user) {
    final t = _in(user);
    final owner = t.owner == user;
    Map<String, dynamic> person(int u, int? id, String role, Object? self) => {
      'id': id,
      'name': null,
      'phone': owner || u == user ? accounts[u - 1] : null,
      'role': role,
      'self_id': self,
      'me': u == user,
    };
    return {
      'tree': t.id,
      'role': _role(t, user),
      'self_id': owner ? t.self : t.members[user]!['self_id'],
      'code': owner ? t.code : null,
      'members': [
        person(t.owner, null, 'owner', t.self),
        for (final MapEntry(key: u, value: m) in t.members.entries)
          person(u, u, m['role'] as String, m['self_id']),
      ],
    };
  }

  http.Response _file(http.Request req, String path) {
    final id = path.split('/').last;
    if (req.method == 'POST') {
      if (refuseFiles case final status?) {
        return _json({
          'message': 'ফাইলটি বড়',
          'errors': {
            'file': ['ফাইলটি বড়'],
          },
        }, status);
      }
      files[id] = _fileIn(req.bodyBytes);
      return _json({'id': id}, 201);
    }
    final bytes = files[id];
    return bytes == null
        ? _json({'message': 'Not found'}, 404)
        : http.Response.bytes(bytes, 200);
  }

  Map<String, dynamic> _sync(
    FakeTree tree,
    Map<String, dynamic> body,
    bool mayEdit,
  ) {
    final rejected = <Object?>[];
    (body['changes'] as Map).forEach((type, list) {
      for (final r in list as List) {
        if (!mayEdit || refuse.contains(r['id'])) {
          rejected.add({'type': type, 'id': r['id'], 'message': 'না'});
          continue;
        }
        final old = tree.rows[r['id']];
        if (old != null && r['updated_at'] <= old['updated_at']) {
          if (r['updated_at'] < old['updated_at']) old['_rev'] = ++rev;
          continue;
        }
        tree.rows[r['id'] as String] = {...?old, ...r as Map, '_rev': ++rev};
      }
    });
    final out = [
      for (final r in tree.rows.values)
        if (r['_rev'] > body['since']) {...r}..remove('_rev'),
    ];
    return {
      'cursor': rev,
      'has_more': false,
      'changes': {if (out.isNotEmpty) 'relatives': out},
      'rejected': rejected,
    };
  }

  /// What is between the part's headers and the closing boundary.
  static List<int> _fileIn(List<int> body) {
    final text = latin1.decode(body);
    final start = text.indexOf('\r\n\r\n') + 4;
    return body.sublist(start, text.lastIndexOf('\r\n--'));
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
}

/// One phone: its own database and sign-in.
class Phone {
  final Session session;
  final LocalDb db;
  final Store store;

  Phone._(this.session, this.db, this.store);

  static Future<Phone> start(
    http.Client client, {
    String url = 'http://test',
    MemorySecrets? secrets,
  }) async {
    sqfliteFfiInit();
    final session = Session(
      Api(url, client: client),
      secrets ?? MemorySecrets(),
    );
    await session.load();
    final dir = Directory.systemTemp.createTempSync('brikkho');
    final db = await LocalDb.open(
      factory: databaseFactoryFfiNoIsolate,
      // A file each: phones opened at one in-memory path share it.
      path: '${dir.path}/t.db',
    );
    final store = Store(
      db,
      session,
      FileBox(FolderStore(Directory('${dir.path}/files')), session.api),
    );
    await store.load();
    return Phone._(session, db, store);
  }

  Future<void> login([String phone = ownPhone]) async {
    await session.login(phone, '482915');
    await store.attach();
    await store.sync();
  }
}
