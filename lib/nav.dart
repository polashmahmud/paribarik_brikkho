import 'package:flutter/material.dart';

import 'data/store.dart';
import 'util/kinship.dart';

/// Which part of the app shows, who is in the middle of the tree, and whose
/// eyes the kinship words are seen through.
class TreeNav extends ChangeNotifier {
  static const tree = 0, list = 1, days = 2, settings = 3;

  int tab = tree;

  /// The part of the family the list is narrowed to: a [KinSide]'s name,
  /// `dead`, or `all`.
  String side = 'all';

  String? _focus;
  final _back = <String>[];
  String? _eyes;

  /// The search box over the list.
  final search = FocusNode();

  /// In a window each part keeps its own pages, so the sidebar always stays.
  final pages = List.generate(4, (_) => GlobalKey<NavigatorState>());

  // ── Who is where ────────────────────────────────────────────────────────

  static bool _here(Store s, String? id) =>
      s.graph[id] != null && !s.graph[id]!.placeholder;

  /// Null until the account has said who it is in the tree.
  String? viewer(Store s) => _here(s, _eyes) ? _eyes : s.me?.id;

  /// Looking through another's eyes for now.
  bool borrowed(Store s) => _here(s, _eyes) && _eyes != s.me?.id;

  /// The person in the middle: the one chosen, else oneself, else the
  /// eldest. Null only when nobody in the tree has a name.
  String? middle(Store s) {
    if (_here(s, _focus)) return _focus;
    if (viewer(s) case final id?) return id;
    final all = s.graph.real.toList()..sort(byBirth);
    return all.firstOrNull?.id;
  }

  bool canGoBack(Store s) => _back.any((id) => _here(s, id));

  Kinship? _kin;

  /// The words from [viewer]'s place, worked out once for each state of the
  /// tree.
  Kinship? kin(Store s) {
    final id = viewer(s);
    if (id == null) return null;
    if (id == s.me?.id) return s.kin;
    if (_kin case final k? when k.viewer == id && identical(k.graph, s.graph)) {
      return k;
    }
    return _kin = Kinship(s.graph, id);
  }

  // ── Moving about ────────────────────────────────────────────────────────

  /// Pressing the part already open goes back to its first page.
  void go(int to) {
    if (to == tab) _first(to);
    tab = to;
    notifyListeners();
  }

  /// Puts [id] in the middle of the tree and shows it.
  void focusOn(Store s, String id) {
    final now = middle(s);
    if (id != now) {
      if (now != null) _back.add(now);
      _focus = id;
    }
    _first(tree);
    tab = tree;
    notifyListeners();
  }

  void goBack(Store s) {
    while (_back.isNotEmpty) {
      final id = _back.removeLast();
      if (!_here(s, id) || id == middle(s)) continue;
      _focus = id;
      break;
    }
    notifyListeners();
  }

  void lookAs(String id) {
    _eyes = id;
    _focus = null;
    _back.clear();
    notifyListeners();
  }

  void lookAsMyself() {
    _eyes = null;
    _focus = null;
    _back.clear();
    notifyListeners();
  }

  void showSide(String to) {
    side = to;
    notifyListeners();
  }

  /// Everyone without a birthday is in the list.
  void showList() {
    side = 'all';
    go(list);
  }

  /// For a new tree or a new sign-in. Called while nothing listens yet.
  void reset() {
    tab = tree;
    side = 'all';
    _focus = _eyes = null;
    _back.clear();
  }

  void _first(int i) => pages[i].currentState?.popUntil((r) => r.isFirst);

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}
