import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;

import '../models.dart';
import '../util/social_links.dart';

/// Only a phone has contacts to read.
bool get hasContacts =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Asks the first time, unless told not to. False when they may not be read.
Future<bool> contactsAllowed({bool ask = true}) async {
  try {
    if (await fc.FlutterContacts.permissions.has(fc.PermissionType.read)) {
      return true;
    }
    if (!ask) return false;
    final said = await fc.FlutterContacts.permissions.request(
      fc.PermissionType.read,
    );
    return said == fc.PermissionStatus.granted ||
        said == fc.PermissionStatus.limited;
  } catch (e) {
    debugPrint('contacts: $e');
    return false;
  }
}

Future<void> openContactSettings() async {
  try {
    await fc.FlutterContacts.permissions.openSettings();
  } catch (e) {
    debugPrint('contacts: $e');
  }
}

/// Every number in the phone's contacts with its name, by name.
Future<List<({String name, String phone})>> allNumbers() async {
  try {
    final all = await fc.FlutterContacts.getAll(
      properties: {fc.ContactProperty.name, fc.ContactProperty.phone},
    );
    return {
        for (final c in all)
          for (final p in c.phones)
            if (p.number.trim() case final n when n.isNotEmpty)
              (
                name: switch ((c.displayName ?? '').trim()) {
                  '' => n,
                  final name => name,
                },
                phone: n,
              ),
      }.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  } catch (e) {
    debugPrint('contacts: $e');
    return const [];
  }
}

/// What could be told about a mobile number without asking any online
/// service: its operator, this phone's own contact card for it, and who in
/// the tree already has it.
class PhoneLookup {
  final String phone;
  final String? operator;

  /// The phone's contacts could not be read.
  bool denied = false;

  String contactName = '';
  final phones = <String>[];
  final emails = <String>[];
  final social = <String, String>{};

  /// The apps the contact is synced with on this phone: proof that the
  /// number is on them.
  final apps = <String>{};
  String place = '';
  String job = '';
  String? birth;

  /// A birthday saved without its year: `MM-dd`.
  String? birthDay;
  Uint8List? photo;

  /// Others in the tree with this number.
  final sameNumber = <Relative>[];

  PhoneLookup(this.phone) : operator = bdOperator(phone);

  /// Anything that can go into the form.
  bool get useful =>
      phones.isNotEmpty ||
      emails.isNotEmpty ||
      social.isNotEmpty ||
      place.isNotEmpty ||
      job.isNotEmpty ||
      birth != null ||
      birthDay != null ||
      photo != null;
}

/// Everything this phone and the tree know about [phone]. [selfId] is the
/// person being edited, who may of course have it.
Future<PhoneLookup> lookupPhone(
  Iterable<Relative> people,
  String phone, {
  String? selfId,
  bool ask = true,
}) async {
  final r = PhoneLookup(phone.trim());
  for (final p in people) {
    if (p.id != selfId && p.phones.any((n) => samePhone(n, phone))) {
      r.sameNumber.add(p);
    }
  }
  if (!hasContacts) return r;
  if (!await contactsAllowed(ask: ask)) return r..denied = true;
  for (final c in await _contactsWith(phone)) {
    _read(r, c);
  }
  for (final a in r.apps) {
    r.social.putIfAbsent(a, () => phone.trim());
  }
  return r;
}

const _properties = {
  fc.ContactProperty.name,
  fc.ContactProperty.phone,
  fc.ContactProperty.email,
  fc.ContactProperty.address,
  fc.ContactProperty.organization,
  fc.ContactProperty.website,
  fc.ContactProperty.socialMedia,
  fc.ContactProperty.event,
  fc.ContactProperty.photoThumbnail,
  fc.ContactProperty.identifiers,
};

Future<List<fc.Contact>> _contactsWith(String phone) async {
  bool has(fc.Contact c) => c.phones.any((p) => samePhone(p.number, phone));
  try {
    final quick = await fc.FlutterContacts.getAll(
      properties: _properties,
      filter: fc.ContactFilter.phone(bdMobile(phone) ?? phone),
    );
    final found = quick.where(has).toList();
    if (found.isNotEmpty) return found;
  } catch (e) {
    debugPrint('contacts: $e');
  }
  // Some phones take `+880…` and `01…` for two numbers: look at them all.
  try {
    final all = await fc.FlutterContacts.getAll(
      properties: {fc.ContactProperty.phone},
    );
    final ids = [
      for (final c in all)
        if (c.id != null && has(c)) c.id!,
    ];
    if (ids.isEmpty) return const [];
    return await fc.FlutterContacts.getAll(
      properties: _properties,
      filter: fc.ContactFilter.ids(ids),
    );
  } catch (e) {
    debugPrint('contacts: $e');
    return const [];
  }
}

String? _socialOf(fc.SocialMedia m) => switch (m.label.label) {
  fc.SocialMediaLabel.facebook => 'facebook',
  fc.SocialMediaLabel.linkedIn => 'linkedin',
  fc.SocialMediaLabel.twitter => 'x',
  _ => socialKeyOfLabel(m.label.customLabel ?? ''),
};

/// The app whose account a contact is synced with.
String? _appOf(String account) {
  final t = account.toLowerCase();
  if (t.contains('challegram')) return 'telegram';
  for (final app in const ['whatsapp', 'telegram', 'viber', 'imo']) {
    if (t.contains(app)) return app;
  }
  return null;
}

String _joined(Iterable<String?> parts) =>
    [for (final p in parts) (p ?? '').trim()]
        .where((x) => x.isNotEmpty)
        .join(', ');

void _read(PhoneLookup r, fc.Contact c) {
  final name = (c.displayName ?? '').trim();
  if (r.contactName.isEmpty) r.contactName = name;
  for (final p in c.phones) {
    final n = p.number.trim();
    if (n.isEmpty || samePhone(n, r.phone)) continue;
    if (!r.phones.any((o) => samePhone(o, n))) r.phones.add(n);
  }
  for (final e in c.emails) {
    final a = e.address.trim();
    if (!looksLikeEmail(a)) continue;
    if (!r.emails.any((x) => x.toLowerCase() == a.toLowerCase())) {
      r.emails.add(a);
    }
  }
  for (final m in c.socialMedias) {
    final key = _socialOf(m);
    final v = m.username.trim();
    if (key != null && v.isNotEmpty) r.social.putIfAbsent(key, () => v);
  }
  for (final w in c.websites) {
    final u = w.url.trim();
    if (u.isNotEmpty) {
      r.social.putIfAbsent(socialKeyOfUrl(u) ?? 'website', () => u);
    }
  }
  for (final a in c.addresses) {
    if (r.place.isNotEmpty) break;
    final whole = (a.formatted ?? '').split('\n');
    r.place = _joined(whole);
    if (r.place.isEmpty) {
      r.place = _joined([
        a.street,
        a.neighborhood,
        a.subLocality,
        a.city,
        a.state,
      ]);
    }
  }
  for (final o in c.organizations) {
    if (r.job.isEmpty) r.job = _joined([o.jobTitle, o.name]);
  }
  for (final e in c.events) {
    if (r.birth != null || e.label.label != fc.EventLabel.birthday) continue;
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${two(e.month)}-${two(e.day)}';
    if (e.year case final y?) {
      r.birth = '${y.toString().padLeft(4, '0')}-$day';
      r.birthDay = null;
    } else {
      r.birthDay ??= day;
    }
  }
  final thumb = c.photo?.thumbnail;
  if (thumb != null && thumb.isNotEmpty) r.photo ??= thumb;
  for (final raw in c.android?.identifiers?.rawContacts ?? const []) {
    if (_appOf(raw.account?.type ?? '') case final app?) r.apps.add(app);
  }
}
