import 'dart:async';
import 'dart:convert';
import 'dart:math' show max;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models.dart';
import '../util/fmt.dart';
import '../util/kinship.dart';
import '../util/tree_edit.dart';
import '../util/tree_file.dart';
import 'api.dart';
import 'files.dart';
import 'local_db.dart';
import 'session.dart';

enum SyncStatus { idle, syncing, offline, failed }

/// What the signed-in person should see: a wait for the server to say which
/// tree is theirs, the first steps, or the app.
enum Stage { loading, start, ready }

/// What a phone reminds of.
enum Remind { birthday, dayBefore, death }

/// All of the app's data. Every change lands here first and is sent
/// to the server when it can be reached.
///
/// An account works in one tree at a time: its own, or one it joined. What is
/// kept here is only ever that tree; when it turns out to be another, all of
/// it goes and the other is fetched.
class Store extends ChangeNotifier {
  static const _type = 'relatives';
  static const _pushLimit = 400;

  final LocalDb _db;
  final Session session;
  final FileBox files;
  Api get _api => session.api;

  Map<String, Map<String, Row>> _rows = {};
  Map<String, String> _meta = {};

  /// Everyone in the tree, unnamed parents too.
  FamilyGraph graph = FamilyGraph(const []);
  Kinship? _kin;

  SyncStatus status = SyncStatus.idle;
  String? syncError;
  Future<void>? _running;
  Timer? _timer;
  bool _disposed = false;

  /// Said once, when the tree changed without this device asking.
  String? _notice;

  Store(this._db, this.session, this.files);

  static const _uuid = Uuid();

  Future<void> load() async {
    _rows = await _db.loadRows();
    _meta = await _db.loadMeta();
    _rebuild();
  }

  /// After sign-in: another person's data never mixes with what is here.
  Future<void> attach() async {
    final id = '${session.account!.id}';
    if (_meta['user'] != id) {
      await _wipe(keep: {'user': id});
    }
    unawaited(sync());
  }

  /// Leaves nothing behind.
  Future<void> detach() async {
    _timer?.cancel();
    await _running;
    await _wipe();
    notifyListeners();
  }

  /// What is in memory goes at once, so that nothing written meanwhile is
  /// taken for what was here before.
  Future<void> _wipe({Map<String, String> keep = const {}}) async {
    _rows = {};
    _meta = {...keep};
    status = SyncStatus.idle;
    syncError = null;
    _rebuild();
    await _db.clear();
    await files.clear();
    await _db.save(meta: {..._meta});
  }

  // ── Reading the data ────────────────────────────────────────────────────

  String get today => todayStr();

  /// Has everything look again, for when the day may have changed.
  void touch() => notifyListeners();

  int get _tree => int.parse(_meta['tree']!);

  Role get role => Role.values.byName(_meta['role'] ?? 'owner');
  bool get isOwner => role == Role.owner;
  bool get canEdit => role != Role.viewer;

  /// The code others join with; only its owner has it.
  String? get code => _meta['code'];

  /// The accounts in the tree, its owner first.
  List<Member> get members => [
    for (final m in jsonDecode(_meta['members'] ?? '[]') as List)
      Member.fromJson(m as Map<String, dynamic>),
  ];

  /// The person in the tree this account is, once they have said so.
  Relative? get me {
    final p = graph[_meta['self']];
    return p == null || p.placeholder ? null : p;
  }

  /// Kinship words from [me]'s place.
  Kinship? get kin => me == null ? null : _kin ??= Kinship(graph, me!.id);

  /// Changes not on the server yet, and those it refused.
  int get pending => _pendingRows + _uploads.length;
  int get _pendingRows => _all.where((r) => r.dirty && r.error == null).length;
  int get refused =>
      _all.where((r) => r.error != null).length + _refusedUploads.length;

  Iterable<Row> get _all => _rows.values.expand((m) => m.values);

  void _rebuild() {
    graph = FamilyGraph([
      for (final r in (_rows[_type] ?? const <String, Row>{}).values)
        if (!r.deleted) Relative.fromJson(r.id, r.data),
    ]);
    _kin = null;
  }

  // ── Changing it ─────────────────────────────────────────────────────────

  /// Saves what [edit] changed. Returns how to take it back.
  Future<Future<void> Function()> apply(TreeEditor edit) async {
    if (!canEdit) throw StateError('a viewer changed the tree');
    final (:put, :remove) = edit.changes;
    final tree = _meta['tree'];
    final before = {
      for (final id in [for (final p in put) p.id, ...remove])
        id: _rows[_type]?[id],
    };
    await _write([
      for (final p in put) (_type, _edited(_type, p.id, p.toJson())),
      for (final id in remove)
        (_type, _edited(_type, id, _rows[_type]![id]!.data, deleted: true)),
    ]);
    // A person may have been refused only for what is now put right.
    if (_all.any((r) => r.error != null)) await retryRefused();
    return () async {
      // Moved to another tree since: these people are not of that one.
      if (_meta['tree'] != tree || !canEdit) return;
      await _write([
        for (final MapEntry(key: id, value: old) in before.entries)
          (
            _type,
            _edited(
              _type,
              id,
              old?.data ?? _rows[_type]![id]!.data,
              deleted: old?.deleted ?? true,
            ),
          ),
      ]);
    };
  }

  /// What bringing [file] in would do.
  TreeMerge mergeFile(TreeFile file) => mergeTreeFile(graph.all, file, _tree);

  /// Brings [file] into the tree. [photo] makes one of its pictures ready to
  /// keep, or gives null when it cannot be read; those are left out and
  /// counted in `lost`.
  Future<({TreeMerge merge, int lost, Future<void> Function() undo})>
  importTree(
    TreeFile file, {
    required Future<Uint8List?> Function(String base64) photo,
    void Function(int done, int of)? onPhoto,
  }) async {
    final tree = _tree;
    final ready = <String, String>{};
    final wanted = mergeFile(file).photos.values.toSet();
    for (final (i, key) in wanted.indexed) {
      onPhoto?.call(i, wanted.length);
      final bytes = await photo(file.photos[key]!);
      if (bytes == null) continue;
      ready[key] = await addFile(
        bytes,
        id: treeFileId(tree, 'photo/${file.photos[key]}'),
      );
    }
    // The pictures took a while: the tree may have changed under them.
    if (_meta['tree'] != '$tree' || !canEdit) {
      throw StateError('the tree changed during an import');
    }
    final merge = mergeFile(file);
    for (final MapEntry(key: id, value: key) in merge.photos.entries) {
      merge.edit[id]!.photoId = ready[key];
    }
    // Saying who one is first keeps the first page until both are done.
    if (me == null && merge.self != null) await setSelf(merge.self);
    final undo = await apply(merge.edit);
    return (merge: merge, lost: wanted.length - ready.length, undo: undo);
  }

  /// The whole tree as a file. Pictures that are neither here nor to be had
  /// from the server now are left out and counted in `lost`.
  Future<({TreeFile file, int lost})> exportTree({
    void Function(int done, int of)? onPhoto,
  }) async {
    final people = [for (final p in graph.all) p.copy()];
    final self = me?.id;
    final wanted = {for (final p in people) ?p.photoId};
    final photos = <String, String>{};
    for (final (i, id) in wanted.indexed) {
      onPhoto?.call(i, wanted.length);
      try {
        photos[id] = base64Encode(await files.get(id));
      } on ApiException catch (e) {
        debugPrint('export photo: $e');
      }
    }
    return (
      file: TreeFile(people: people, self: self, photos: photos),
      lost: wanted.length - photos.length,
    );
  }

  /// Says who this account is in the tree.
  Future<void> setSelf(String? id) async {
    _meta['self'] = id ?? '';
    _meta['self_unsent'] = '1';
    _kin = null;
    notifyListeners();
    await _db.save(meta: {'self': id ?? '', 'self_unsent': '1'});
    _schedule(const Duration(seconds: 2));
  }

  /// Keeps a picture here and lines it up for the server.
  Future<String> addFile(Uint8List bytes, {String? id}) async {
    id ??= _uuid.v4();
    await files.put(id, bytes);
    await _saveUploads({..._uploads, id});
    return id;
  }

  /// Sends the rows the server refused once more.
  Future<void> retryRefused() async {
    final again = [
      for (final MapEntry(key: type, value: rows) in _rows.entries)
        for (final r in rows.values)
          if (r.error != null)
            (type, _edited(type, r.id, r.data, deleted: r.deleted)),
    ];
    if (again.isNotEmpty) await _write(again);
    if (_refusedUploads.isNotEmpty) {
      await _saveUploads({..._uploads, ..._refusedUploads.keys}, {});
      notifyListeners();
      _schedule(const Duration(seconds: 2));
    }
  }

  /// Always later than the copy it replaces, even if this device's clock is
  /// behind the one that wrote it.
  Row _edited(
    String type,
    String id,
    Map<String, dynamic> data, {
    bool deleted = false,
  }) {
    final now = clock.now().millisecondsSinceEpoch;
    final old = _rows[type]?[id]?.updatedAt ?? 0;
    return Row(
      id: id,
      data: data,
      updatedAt: now > old ? now : old + 1,
      deleted: deleted,
      dirty: true,
    );
  }

  Future<void> _write(List<(String, Row)> rows) async {
    for (final (type, r) in rows) {
      (_rows[type] ??= {})[r.id] = r;
    }
    _rebuild();
    notifyListeners();
    await _db.save(rows: rows);
    _schedule(const Duration(seconds: 2));
  }

  // ── Sync ────────────────────────────────────────────────────────────────

  void _schedule(Duration after) {
    _timer?.cancel();
    if (_disposed) return;
    _timer = Timer(after, sync);
  }

  /// Sends what changed here and brings what changed elsewhere. Safe to call
  /// at any time; a call during a sync waits for that one.
  Future<void> sync() => _running ??= _sync().whenComplete(() {
    _running = null;
  });

  Future<void> _sync() async {
    _timer?.cancel();
    if (!session.signedIn) return;
    _setStatus(SyncStatus.syncing);
    try {
      await _enter(await _api.get('tree'));
      await _exchangeAll();
      await _sendSelf();
      _meta['synced_at'] = '${clock.now().millisecondsSinceEpoch}';
      await _db.save(meta: {'synced_at': _meta['synced_at']!});
      await _sendFiles();
      _setStatus(SyncStatus.idle);
    } on ApiException catch (e) {
      if (e.signedOut) {
        _setStatus(SyncStatus.failed, e.message);
        await session.expire();
        return;
      }
      _setStatus(e.offline ? SyncStatus.offline : SyncStatus.failed, e.message);
      _schedule(
        // 409: moved to another tree just now, so look again at once.
        e.status == 409 ? Duration.zero : const Duration(minutes: 1),
      );
    } catch (e, st) {
      debugPrint('sync: $e\n$st');
      _setStatus(SyncStatus.failed, 'সিঙ্ক করতে সমস্যা হয়েছে।');
      _schedule(const Duration(minutes: 5));
    }
  }

  Future<void> _exchangeAll() async {
    while (await _exchange()) {}
  }

  /// Takes in what the server says about the tree. If it is not the one kept
  /// here, everything of that one goes: it must never be sent to this one.
  Future<void> _enter(Map<String, dynamic> state) async {
    final tree = '${state['tree']}';
    final moved = _meta['tree'] != null && _meta['tree'] != tree;
    final next = {
      'tree': tree,
      'role': '${state['role']}',
      'code': ?state['code'] as String?,
      'members': jsonEncode(state['members']),
      if (moved || _meta['self_unsent'] != '1')
        'self': '${state['self_id'] ?? ''}',
    };
    if (moved) {
      _notice = state['role'] == 'owner'
          ? 'আপনি আর আগের বৃক্ষে নেই, এটি আপনার নিজের বৃক্ষ'
          : 'এখন আপনি অন্য একটি বৃক্ষে আছেন';
      await _wipe(keep: {'user': _meta['user']!, ..._ownSettings, ...next});
    } else {
      if (state['code'] == null) _meta.remove('code');
      _meta.addAll(next);
      _kin = null;
      await _db.save(meta: next);
      if (state['code'] == null) await _db.forget('code');
    }
    notifyListeners();
  }

  Future<void> _sendSelf() async {
    if (_meta['self_unsent'] != '1') return;
    final id = _meta['self']!;
    try {
      await _enter(await _putSelf(id.isEmpty ? null : id));
    } on ApiException catch (e) {
      // The person never got there; whatever the server has is right.
      if (e.status != 422) rethrow;
      _meta['self_unsent'] = '0';
      await _enter(await _api.get('tree'));
    }
    await _db.save(meta: {'self_unsent': _meta['self_unsent']!});
  }

  /// Unless it was changed again on the way.
  Future<Map<String, dynamic>> _putSelf(String? id) async {
    final state = await _api.put('tree/self', {'relative_id': id});
    if (_meta['self'] == (id ?? '')) _meta['self_unsent'] = '0';
    return state;
  }

  /// One round trip; true when there is more to send or fetch.
  Future<bool> _exchange() async {
    final sent = <(String, Row)>[];
    for (final r in (_rows[_type] ?? const <String, Row>{}).values) {
      if (r.dirty && r.error == null && sent.length < _pushLimit) {
        sent.add((_type, r));
      }
    }
    final changes = <String, List<Map<String, dynamic>>>{};
    for (final (type, r) in sent) {
      (changes[type] ??= []).add({
        'id': r.id,
        'updated_at': r.updatedAt,
        'deleted': r.deleted,
        if (!r.deleted) ...r.data,
      });
    }

    final res = await _api.post('tree/sync', {
      'tree': _tree,
      'since': int.parse(_meta['cursor'] ?? '0'),
      'changes': changes,
    });

    final refusals = {
      for (final x in res['rejected'] as List)
        (x['type'] as String, x['id'] as String): '${x['message']}',
    };
    final touched = <(String, Row)>[];
    void set(String type, Row r) {
      (_rows[type] ??= {})[r.id] = r;
      touched.add((type, r));
    }

    for (final (type, r) in sent) {
      // Edited again while the request was on its way: still to be sent.
      if (!identical(_rows[type]?[r.id], r)) continue;
      final why = refusals[(type, r.id)];
      set(type, why == null ? r.synced() : r.refused(why));
    }

    final incoming = res['changes'];
    if (incoming is Map<String, dynamic>) {
      for (final MapEntry(key: type, value: list) in incoming.entries) {
        for (final j in list as List) {
          final data = Map<String, dynamic>.of(j as Map<String, dynamic>);
          final row = Row(
            id: data.remove('id') as String,
            updatedAt: data.remove('updated_at') as int,
            deleted: data.remove('deleted') as bool,
            data: data,
          );
          final mine = _rows[type]?[row.id];
          if (mine != null && mine.dirty && mine.updatedAt >= row.updatedAt) {
            continue;
          }
          set(type, row);
        }
      }
    }

    _meta['cursor'] = '${res['cursor']}';
    _rebuild();
    notifyListeners();
    await _db.save(rows: touched, meta: {'cursor': _meta['cursor']!});
    return res['has_more'] == true || _pendingRows > 0;
  }

  // ── Sharing the tree ────────────────────────────────────────────────────

  /// Each asks the server and answers with an [ApiException] when it says no.
  Future<void> renewCode() => _ask(() => _api.post('tree/code'));
  Future<void> removeCode() => _ask(() => _api.delete('tree/code'));
  Future<void> setRole(Member m, Role role) =>
      _ask(() => _api.patch('tree/members/${m.id}', {'role': role.name}));
  Future<void> setMemberSelf(Member m, String? relativeId) => _ask(
    () => _api.patch('tree/members/${m.id}', {'self_id': relativeId}),
    // The person picked must be on the server first.
    send: true,
  );
  Future<void> removeMember(Member m) =>
      _ask(() => _api.delete('tree/members/${m.id}'));

  /// Goes into the tree with this code. One's own stays on the server as it
  /// is, so everything has to be there before this device lets go of it.
  Future<void> join(String code) => _ask(
    () async {
      if (refused > 0) {
        throw const ApiException(
          422,
          'কিছু তথ্য সার্ভার নেয়নি। আগে সেটিং থেকে সেগুলো ঠিক করুন।',
        );
      }
      return _api.post('tree/join', {'code': code});
    },
    send: true,
    moves: true,
  );

  /// Back to one's own tree.
  Future<void> leave() =>
      _ask(() => _api.post('tree/leave'), send: canEdit, moves: true);

  Future<void> _ask(
    Future<Map<String, dynamic>> Function() request, {
    bool send = false,
    bool moves = false,
  }) => _alone(() async {
    _timer?.cancel();
    try {
      if (send) {
        await _enter(await _api.get('tree'));
        await _exchangeAll();
        await _sendSelf();
        await _sendFiles();
      }
      final res = await request();
      await _enter(res);
      if (moves) {
        _notice = null;
        await _exchangeAll();
      }
      _setStatus(SyncStatus.idle);
    } on ApiException catch (e) {
      if (e.signedOut) await session.expire();
      rethrow;
    } finally {
      _schedule(const Duration(seconds: 2));
    }
  });

  /// One thing at a time with the server.
  Future<void> _alone(Future<void> Function() work) async {
    while (_running != null) {
      await _running;
    }
    final job = work();
    // A sync asked for meanwhile waits for this and is not told of its errors.
    _running = job.then((_) {}, onError: (_) {}).whenComplete(() {
      _running = null;
    });
    await job;
  }

  /// Gives up the changes the server refused and takes its copy instead.
  Future<void> dropRefused() => _alone(() async {
    _timer?.cancel();
    await _exchangeAll();
    final keep = [
      for (final MapEntry(key: type, value: rows) in _rows.entries)
        for (final r in rows.values)
          if (r.error == null) (type, r),
    ];
    _meta
      ..['cursor'] = '0'
      ..['refused_uploads'] = '{}';
    _rows = {};
    for (final (type, r) in keep) {
      (_rows[type] ??= {})[r.id] = r;
    }
    await _db.clear();
    await _db.save(rows: keep, meta: _meta);
    await _exchangeAll();
  });

  // ── Starting over ───────────────────────────────────────────────────────

  /// Deletes everyone in the tree, on the server and so for all who share it.
  /// [onProgress] is told how far it is, 0 to 1.
  ///
  /// Nothing is deleted unless the server answers first. Cut short after
  /// that, the deletes still to be sent go with the next sync, and calling
  /// this again finishes the work.
  Future<void> reset(void Function(double) onProgress) =>
      _alone(() => _reset(onProgress));

  Future<void> _reset(void Function(double) onProgress) async {
    _timer?.cancel();
    onProgress(0);
    _setStatus(SyncStatus.syncing);
    try {
      await _enter(await _api.get('tree'));
      if (!isOwner) throw const ApiException(403, 'এটি আপনার বৃক্ষ নয়।');
      // People another device added must go as well, so fetch them first.
      await _exchangeAll();
      onProgress(0.1);

      var total = 0;
      while (true) {
        final gone = [
          for (final MapEntry(key: type, value: rows) in _rows.entries)
            for (final r in rows.values)
              if (!r.deleted)
                (type, _edited(type, r.id, r.data, deleted: true)),
        ];
        if (gone.isEmpty && _pendingRows == 0) break;
        await _write(gone);
        _timer?.cancel();
        total += gone.length;
        var more = true;
        while (more) {
          more = await _exchange();
          onProgress(0.1 + 0.8 * (1 - _pendingRows / max(total, 1)));
        }
      }

      // The cursor stays: there is no need to fetch what was just deleted.
      final keep = {
        for (final k in ['user', 'cursor', 'tree', 'role', 'code', 'members'])
          k: ?_meta[k],
        ..._ownSettings,
        'self': '',
        'self_unsent': '1',
        'synced_at': '${clock.now().millisecondsSinceEpoch}',
      };
      await _wipe(keep: keep);
      onProgress(1);
      _setStatus(SyncStatus.idle);
    } on ApiException catch (e) {
      _setStatus(e.offline ? SyncStatus.offline : SyncStatus.failed, e.message);
      if (e.signedOut) {
        await session.expire();
      } else {
        _schedule(const Duration(minutes: 1));
      }
      rethrow;
    } catch (e, st) {
      debugPrint('reset: $e\n$st');
      _setStatus(SyncStatus.failed, 'রিসেট করতে সমস্যা হয়েছে।');
      _schedule(const Duration(minutes: 5));
      rethrow;
    }
  }

  // ── Files ───────────────────────────────────────────────────────────────

  Set<String> get _uploads => {
    ...?(jsonDecode(_meta['uploads'] ?? '[]') as List?)?.cast<String>(),
  };

  /// File id to the server's reason.
  Map<String, String> get _refusedUploads => {
    ...?(jsonDecode(_meta['refused_uploads'] ?? '{}') as Map?)
        ?.cast<String, String>(),
  };

  Future<void> _saveUploads(
    Set<String> waiting, [
    Map<String, String>? refused,
  ]) {
    final next = {
      'uploads': jsonEncode(waiting.toList()),
      if (refused != null) 'refused_uploads': jsonEncode(refused),
    };
    _meta.addAll(next);
    return _db.save(meta: next);
  }

  /// After the rows, so that a large picture never holds them up.
  Future<void> _sendFiles() async {
    for (final id in _uploads) {
      Map<String, String>? refused;
      try {
        await files.upload(id);
      } on ApiException catch (e) {
        // Too big, not a picture, or not allowed any more: sending it again will not help.
        if (!const {403, 413, 422}.contains(e.status)) rethrow;
        refused = {..._refusedUploads, id: e.message};
      }
      await _saveUploads(_uploads..remove(id), refused);
      notifyListeners();
    }
  }

  DateTime? get syncedAt => switch (_meta['synced_at']) {
    final s? => DateTime.fromMillisecondsSinceEpoch(int.parse(s)),
    null => null,
  };

  void _setStatus(SyncStatus s, [String? error]) {
    status = s;
    syncError = error;
    if (!_disposed) notifyListeners();
  }

  // ── This device only ─────────────────────────────────────────────────────

  /// The cursor comes with the first rows: before it, nothing here says
  /// whether the tree is empty.
  Stage get stage => _meta['cursor'] == null
      ? Stage.loading
      : canEdit && me == null && graph.real.isEmpty
      ? Stage.start
      : Stage.ready;

  /// On until switched off.
  bool reminds(Remind r) => _meta['remind_${r.name}'] != '0';

  Future<void> setReminds(Remind r, bool on) async {
    _meta['remind_${r.name}'] = on ? '1' : '0';
    notifyListeners();
    await _db.save(meta: {'remind_${r.name}': on ? '1' : '0'});
  }

  /// Whether this device was asked to allow notifications.
  bool get askedToNotify => _meta['asked_notify'] == '1';

  Future<void> setAskedToNotify() async {
    _meta['asked_notify'] = '1';
    await _db.save(meta: {'asked_notify': '1'});
  }

  /// What stays when the tree is another.
  Map<String, String> get _ownSettings => {
    'asked_notify': ?_meta['asked_notify'],
    for (final r in Remind.values)
      'remind_${r.name}': ?_meta['remind_${r.name}'],
  };

  /// Something to tell the person, once.
  String? takeNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
