import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/api.dart';
import 'data/store.dart';
import 'nav.dart';
import 'screens/person_form.dart';
import 'screens/person_screen.dart';
import 'util/fmt.dart';
import 'util/tree_edit.dart';
import 'widgets/parts.dart';

// What the pages have in common to do with a person.

void focusOn(BuildContext context, String id) {
  // On a phone every page lies over the tabs.
  Navigator.of(context).popUntil((r) => r.isFirst);
  context.read<TreeNav>().focusOn(context.read<Store>(), id);
}

/// Someone unnamed has no page yet, only a name to be given.
void openPerson(BuildContext context, String id) {
  final s = context.read<Store>();
  final p = s.graph[id];
  if (p == null) return;
  if (!p.placeholder) {
    openPage(context, PersonScreen(id));
  } else if (s.canEdit) {
    editPerson(context, id);
  }
}

void editPerson(BuildContext context, String id) =>
    openPage(context, PersonForm.edit(id));

/// Adds a relative of [anchorId]; which one is asked when [rel] is not given.
void addRelative(BuildContext context, String anchorId, [RelKind? rel]) {
  final graph = context.read<Store>().graph;
  final a = graph[anchorId]!;
  if (rel != null && rel.isParent) {
    final now = graph[rel == RelKind.father ? a.fatherId : a.motherId];
    // Unnamed but there: what is missing is the name.
    if (now != null && now.placeholder) return editPerson(context, now.id);
  }
  openPage(context, PersonForm.add(anchorId, rel: rel));
}

/// True when they were deleted.
Future<bool> deletePerson(BuildContext context, String id) async {
  final s = context.read<Store>();
  final messenger = ScaffoldMessenger.of(context);
  final p = s.graph[id]!;
  if (id == s.me?.id) {
    showToast(messenger, 'নিজেকে মোছা যায় না');
    return false;
  }
  final kids = s.graph.childrenOf(id).length;
  final ok = await confirm(
    context,
    title: '${p.name}-কে মুছবেন?',
    detail: kids == 0
        ? 'তাঁর তথ্য, ছবি আর বিয়ের যোগসূত্র মুছে যাবে।'
        : 'তাঁর মাধ্যমে ${bn(kids)} জন সন্তান আর তাদের ভাই-বোনের যোগসূত্র আছে। '
              'তাই তিনি “অজানা ${p.isMale ? 'বাবা' : 'মা'}” হিসেবে থাকবেন, পরে নাম দেওয়া যাবে।',
    action: 'মুছে ফেলুন',
    danger: true,
  );
  if (!ok || !s.canEdit) return false;
  final undo = await s.apply(TreeEditor(s.graph.all)..delete(id));
  showToast(messenger, '${p.name} মুছে ফেলা হয়েছে', undo: undo);
  return true;
}

/// Asks the server for something, saying so when it could not be done.
Future<bool> ask(
  ScaffoldMessengerState messenger,
  Future<void> Function() what, {
  String? done,
}) async {
  try {
    await what();
    if (done != null) showToast(messenger, done);
    return true;
  } on ApiException catch (e) {
    showToast(messenger, e.message);
    return false;
  }
}
