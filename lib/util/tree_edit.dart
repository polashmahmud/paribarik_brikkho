// Editing the tree, on copies: a change can be shown first ("উনি হবেন: আপনার
// ভাতিজা") or refused without touching what is on the screen.
// [TreeEditor.changes] says which people to save and which to delete.

import 'package:uuid/uuid.dart';

import '../models.dart';
import 'kinship.dart';

/// How a new person relates to the one they are added to.
enum RelKind { father, mother, brother, sister, spouse, son, daughter }

extension RelKindX on RelKind {
  /// The new person's gender, given the anchor's (for স্বামী/স্ত্রী).
  String genderFor(Relative anchor) => switch (this) {
    RelKind.father || RelKind.brother || RelKind.son => 'm',
    RelKind.mother || RelKind.sister || RelKind.daughter => 'f',
    RelKind.spouse => anchor.isMale ? 'f' : 'm',
  };

  String wordFor(Relative anchor) => switch (this) {
    RelKind.father => 'বাবা',
    RelKind.mother => 'মা',
    RelKind.brother => 'ভাই',
    RelKind.sister => 'বোন',
    RelKind.spouse => anchor.isMale ? 'স্ত্রী' : 'স্বামী',
    RelKind.son => 'ছেলে',
    RelKind.daughter => 'মেয়ে',
  };

  bool get isParent => this == RelKind.father || this == RelKind.mother;
  bool get isChild => this == RelKind.son || this == RelKind.daughter;
  bool get isSibling => this == RelKind.brother || this == RelKind.sister;
}

/// Which parents a new brother/sister shares with the anchor: both (আপন),
/// only the father (মা আলাদা), only the mother (বাবা আলাদা) — or none: a
/// ধর্ম ভাই-বোন (an উকিল বাপের ছেলে-মেয়ে), linked by `bonds`.
enum SibShare { both, father, mother, none }

extension SibShareX on SibShare {
  /// "সৎ ভাই (বাবা এক, মা আলাদা)" — for a toast.
  String label(RelKind rel) {
    final w = rel == RelKind.brother ? 'ভাই' : 'বোন';
    return switch (this) {
      SibShare.both => w,
      SibShare.father => 'সৎ $w (বাবা এক, মা আলাদা)',
      SibShare.mother => 'সৎ $w (মা এক, বাবা আলাদা)',
      SibShare.none => 'ধর্ম $w (বাবা-মা ভিন্ন)',
    };
  }
}

const _uuid = Uuid();
String newRelativeId() => _uuid.v4();

class TreeEditor {
  final Map<String, Map<String, dynamic>> _before;
  final Map<String, Relative> people;

  TreeEditor(Iterable<Relative> current)
    : _before = {for (final p in current) p.id: p.toJson()},
      people = {for (final p in current) p.id: p.copy()};

  FamilyGraph get graph => FamilyGraph(people.values);

  Relative? operator [](String? id) => id == null ? null : people[id];

  /// People to save (new or changed) and ids to delete.
  ({List<Relative> put, List<String> remove}) get changes {
    final put = <Relative>[];
    for (final p in people.values) {
      final b = _before[p.id];
      if (b == null || !_sameJson(b, p.toJson())) put.add(p);
    }
    final remove = [
      for (final id in _before.keys)
        if (!people.containsKey(id)) id,
    ];
    return (put: put, remove: remove);
  }

  static bool _sameJson(Object? a, Object? b) {
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final k in a.keys) {
        if (!b.containsKey(k) || !_sameJson(a[k], b[k])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_sameJson(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  void add(Relative p) => people[p.id] = p;

  void addMarriage(String a, String b, [int? year]) {
    final x = people[a], y = people[b];
    if (x == null || y == null) return;
    if (!x.spouses.any((s) => s.id == b)) {
      x.spouses.add(RelativeSpouse(b, year));
    }
    if (!y.spouses.any((s) => s.id == a)) {
      y.spouses.add(RelativeSpouse(a, year));
    }
  }

  /// Gives [aid] "অজানা বাবা/মা" so a new sibling can share them.
  void ensureParents(String aid) {
    final a = people[aid]!;
    if (a.fatherId != null || a.motherId != null) return;
    final f = Relative(id: newRelativeId(), gender: 'm', placeholder: true);
    final m = Relative(id: newRelativeId(), gender: 'f', placeholder: true);
    add(f);
    add(m);
    addMarriage(f.id, m.id);
    a.fatherId = f.id;
    a.motherId = m.id;
  }

  String _first(Relative p) => p.short;

  /// Links [pid] to [aid] as [rel]. Returns an error message, or null.
  /// [otherParent] is the child's other parent (one of the anchor's
  /// spouses). For a half brother/sister ([share] father or mother) it is
  /// the parent they do NOT share with the anchor, if known.
  String? wire(
    RelKind rel,
    String aid,
    String pid, {
    String? otherParent,
    SibShare share = SibShare.both,
  }) {
    final a = people[aid], p = people[pid];
    if (a == null || p == null) return 'মানুষটিকে পাওয়া যায়নি';
    if (pid == aid) return 'নিজেকে নিজের আত্মীয় করা যায় না';
    final g = graph;
    switch (rel) {
      case RelKind.father:
      case RelKind.mother:
        if (g.descendantsOf(aid).contains(pid)) {
          return '${p.name} তো ${bnGenitive(_first(a))} বংশধর — বাবা/মা হতে পারেন না';
        }
        final isFather = rel == RelKind.father;
        String? slotOf(Relative r) => isFather ? r.fatherId : r.motherId;
        String? otherOf(Relative r) => isFather ? r.motherId : r.fatherId;
        void setSlot(Relative r, String? v) =>
            isFather ? r.fatherId = v : r.motherId = v;
        final cur = people[slotOf(a)];
        if (cur != null && cur.placeholder) {
          // The "অজানা বাবা/মা" becomes this real person everywhere.
          for (final x in people.values) {
            if (slotOf(x) == cur.id) setSlot(x, pid);
          }
          for (final s in cur.spouses) {
            people[s.id]?.spouses.removeWhere((z) => z.id == cur.id);
            addMarriage(pid, s.id, s.year);
          }
          people.remove(cur.id);
          return null;
        }
        if (cur != null) {
          return '${bnGenitive(_first(a))} ${rel.wordFor(a)} আগে থেকেই আছেন';
        }
        final other = otherOf(a);
        // Full siblings through the other parent get the same new parent.
        final group = [
          a,
          if (other != null)
            for (final s in g.siblingsOf(aid))
              if (otherOf(people[s.id]!) == other &&
                  slotOf(people[s.id]!) == null)
                people[s.id]!,
        ];
        for (final x in group) {
          setSlot(x, pid);
        }
        if (other != null) addMarriage(pid, other);
        return null;
      case RelKind.brother:
      case RelKind.sister:
        if (share == SibShare.none) return _wireBond(a, p);
        if (share != SibShare.both) return _wireHalf(a, p, share, otherParent);
        if (p.fatherId != null || p.motherId != null) {
          if (a.fatherId != null || a.motherId != null) {
            if (p.fatherId != a.fatherId && p.motherId != a.motherId) {
              return '${bnGenitive(p.name)} বাবা-মা আলাদা — ভাই-বোন করা যায় না';
            }
          } else {
            a.fatherId = p.fatherId;
            a.motherId = p.motherId;
          }
        } else {
          ensureParents(aid);
          p.fatherId = a.fatherId;
          p.motherId = a.motherId;
        }
        return null;
      case RelKind.spouse:
        if (p.gender == a.gender) return 'জীবনসঙ্গী বিপরীত লিঙ্গের হতে হবে';
        addMarriage(aid, pid);
        return null;
      case RelKind.son:
      case RelKind.daughter:
        if (g.ancestorsOf(aid).contains(pid)) {
          return '${p.name} তো ${bnGenitive(_first(a))} পূর্বপুরুষ — সন্তান হতে পারেন না';
        }
        final cur = a.isMale ? p.fatherId : p.motherId;
        if (cur != null && cur != aid && !(people[cur]?.placeholder ?? false)) {
          return '${bnGenitive(p.name)} ${a.isMale ? 'বাবা' : 'মা'} আগে থেকেই আছেন';
        }
        if (a.isMale) {
          p.fatherId = aid;
          if (otherParent != null && p.motherId == null) {
            p.motherId = otherParent;
          }
        } else {
          p.motherId = aid;
          if (otherParent != null && p.fatherId == null) {
            p.fatherId = otherParent;
          }
        }
        return null;
    }
  }

  /// A ধর্ম ভাই-বোন: no parent is touched, both keep the other in `bonds`.
  String? _wireBond(Relative a, Relative p) {
    if (graph.siblingsOf(a.id).any((x) => x.id == p.id)) {
      return '${p.name} তো আগে থেকেই ${bnGenitive(_first(a))} ভাই-বোন';
    }
    if (graph.ancestorsOf(a.id).contains(p.id) ||
        graph.descendantsOf(a.id).contains(p.id) ||
        graph.married(a.id, p.id)) {
      return '${p.name} ${bnGenitive(_first(a))} ভাই-বোন হতে পারেন না';
    }
    if (!a.bonds.contains(p.id)) a.bonds.add(p.id);
    if (!p.bonds.contains(a.id)) p.bonds.add(a.id);
    return null;
  }

  /// A half brother/sister: [p] gets [a]'s father (or mother) only. The
  /// parent they don't share is [other] (one of that parent's other
  /// spouses), or stays unknown.
  String? _wireHalf(Relative a, Relative p, SibShare share, String? other) {
    final byFather = share == SibShare.father;
    String? shared(Relative r) => byFather ? r.fatherId : r.motherId;
    String? unshared(Relative r) => byFather ? r.motherId : r.fatherId;
    void setShared(Relative r, String v) =>
        byFather ? r.fatherId = v : r.motherId = v;
    void setUnshared(Relative r, String v) =>
        byFather ? r.motherId = v : r.fatherId = v;
    final sharedWord = byFather ? 'বাবা' : 'মা';

    if (shared(p) != null || unshared(p) != null) {
      // Someone already in the tree: they must already share that parent.
      if (shared(a) == null || shared(p) != shared(a)) {
        return '${bnGenitive(p.name)} $sharedWord আলাদা — সৎ ভাই-বোন করা যায় না';
      }
      return null;
    }
    if (other != null && other == unshared(a)) {
      return '${people[other]?.short ?? 'উনি'} তো ${bnGenitive(_first(a))} ${byFather ? 'মা' : 'বাবা'} — তাহলে আপন ভাই-বোন হন';
    }
    if (shared(a) == null) {
      // The anchor needs that parent to share — an "অজানা বাবা/মা".
      final ph = Relative(
        id: newRelativeId(),
        gender: byFather ? 'm' : 'f',
        placeholder: true,
      );
      add(ph);
      setShared(a, ph.id);
      final mate = unshared(a);
      if (mate != null) addMarriage(ph.id, mate);
    }
    setShared(p, shared(a)!);
    if (other != null && people[other] != null) {
      setUnshared(p, other);
      addMarriage(shared(a)!, other);
    }
    return null;
  }

  /// Who can be chosen as [pid]'s mother (or father) when they are edited:
  /// the known parent's spouses, plus whoever is set now. Empty when the
  /// other parent is not known — then there is nobody to choose from.
  static List<Relative> parentChoices(
    FamilyGraph g,
    String pid, {
    required bool mother,
  }) {
    final p = g[pid];
    if (p == null) return const [];
    final known = g[mother ? p.fatherId : p.motherId];
    if (known == null) return const [];
    final cur = g[mother ? p.motherId : p.fatherId];
    final below = g.descendantsOf(pid);
    return [
      for (final x in {?cur, ...g.spousesOf(known.id)})
        if (!x.placeholder &&
            x.isMale != mother &&
            x.id != pid &&
            !below.contains(x.id))
          x,
    ];
  }

  /// Corrects who [pid]'s mother (or father) is; null for "not known". This
  /// is what makes a brother or sister full or half. Returns an error
  /// message, or null.
  String? setParent(String pid, String? to, {required bool mother}) {
    final p = people[pid];
    if (p == null || (to != null && people[to] == null)) {
      return 'মানুষটিকে পাওয়া যায়নি';
    }
    if (to != null && (to == pid || graph.descendantsOf(pid).contains(to))) {
      return '${people[to]!.name} ${bnGenitive(_first(p))} বাবা/মা হতে পারেন না';
    }
    final was = people[mother ? p.motherId : p.fatherId];
    // An "অজানা মা" already says "not known", and holds the siblings together.
    if (was?.id == to || (to == null && (was?.placeholder ?? false))) {
      return null;
    }
    if (to == null && people[mother ? p.fatherId : p.motherId] == null) {
      return 'বাবা-মা দুজনকেই অজানা রাখা যায় না';
    }
    mother ? p.motherId = to : p.fatherId = to;
    // An unnamed parent left with no children has nothing to hold up.
    if (was != null && was.placeholder && graph.childrenOf(was.id).isEmpty) {
      delete(was.id);
    }
    return null;
  }

  /// Deletes [id]. Someone with children stays as "অজানা বাবা/মা" so their
  /// children keep their sibling links. Returns whether they were kept.
  bool delete(String id) {
    final p = people[id];
    if (p == null) return false;
    // A ধর্ম ভাই-বোন link goes with the person.
    for (final x in people.values) {
      x.bonds.remove(id);
    }
    if (graph.childrenOf(id).isNotEmpty) {
      people[id] = Relative(
        id: id,
        gender: p.gender,
        fatherId: p.fatherId,
        motherId: p.motherId,
        spouses: p.spouses,
        placeholder: true,
      );
      return true;
    }
    people.remove(id);
    for (final x in people.values) {
      x.spouses.removeWhere((s) => s.id == id);
    }
    // A placeholder parent left with no children has nothing to hold up.
    for (final pid in [p.fatherId, p.motherId]) {
      final q = people[pid];
      if (q != null && q.placeholder && graph.childrenOf(q.id).isEmpty) {
        delete(q.id);
      }
    }
    return false;
  }
}
