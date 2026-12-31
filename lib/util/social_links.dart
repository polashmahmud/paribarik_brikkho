/// Social and messaging handles, and what a Bangladeshi mobile number itself
/// tells, without asking any online service.
library;

import 'fmt.dart' show bnToEn;

/// One platform a person can have a handle on.
class SocialKind {
  /// The key stored in `Relative.social`.
  final String key;
  final String label;

  /// A short mark drawn in a round badge — Lucide has no brand icons.
  final String badge;
  final String hint;

  /// Reached by the phone number itself (WhatsApp, Telegram, imo, Viber):
  /// when no handle is saved, the person's first mobile number is used.
  final bool byPhone;

  const SocialKind(
    this.key,
    this.label,
    this.badge,
    this.hint, {
    this.byPhone = false,
  });
}

const kSocialKinds = <SocialKind>[
  SocialKind('facebook', 'Facebook', 'f', 'facebook.com/… বা ইউজারনেম'),
  SocialKind('messenger', 'Messenger', 'm', 'ইউজারনেম'),
  SocialKind(
    'whatsapp',
    'WhatsApp',
    'W',
    'মোবাইল নম্বর থেকে আলাদা হলে নম্বর দিন',
    byPhone: true,
  ),
  SocialKind('telegram', 'Telegram', 'T', '@ইউজারনেম বা নম্বর', byPhone: true),
  SocialKind('imo', 'imo', 'i', 'নম্বর', byPhone: true),
  SocialKind('viber', 'Viber', 'V', 'নম্বর', byPhone: true),
  SocialKind('instagram', 'Instagram', 'IG', '@ইউজারনেম'),
  SocialKind('linkedin', 'LinkedIn', 'in', 'লিংক বা ইউজারনেম'),
  SocialKind('x', 'X (Twitter)', 'X', '@ইউজারনেম'),
  SocialKind('youtube', 'YouTube', 'YT', '@চ্যানেল বা লিংক'),
  SocialKind('tiktok', 'TikTok', 'TT', '@ইউজারনেম'),
  SocialKind('website', 'ওয়েবসাইট', 'www', 'example.com'),
];

SocialKind? socialKind(String key) {
  for (final k in kSocialKinds) {
    if (k.key == key) return k;
  }
  return null;
}

/// `01711-234567` → `8801711234567`; anything starting with `+` keeps its
/// own country code.
String intlDigits(String phone) {
  final t = bnToEn(phone).trim();
  final d = t.replaceAll(RegExp(r'[^0-9]'), '');
  if (t.startsWith('+')) return d;
  if (d.startsWith('880')) return d;
  if (d.startsWith('0')) return '88$d';
  return d;
}

/// A Bangladeshi mobile number as `01XXXXXXXXX`, or null when [phone] is
/// not one (`+880 1711-234567`, `8801711234567` and `1711234567` all work).
String? bdMobile(String phone) {
  var d = bnToEn(phone).replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('880')) d = d.substring(2);
  if (d.length == 10 && d.startsWith('1')) d = '0$d';
  return RegExp(r'^01[3-9]\d{8}$').hasMatch(d) ? d : null;
}

/// The operator a Bangladeshi number was issued by, from its prefix. A
/// number ported to another operator (MNP) keeps its old prefix, so this
/// is the original operator.
String? bdOperator(String phone) {
  final n = bdMobile(phone);
  if (n == null) return null;
  return switch (n.substring(0, 3)) {
    '013' || '017' => 'গ্রামীণফোন',
    '014' || '019' => 'বাংলালিংক',
    '018' => 'রবি',
    '016' => 'এয়ারটেল',
    '015' => 'টেলিটক',
    _ => null,
  };
}

/// Whether two numbers are the same line: the last 10 digits match.
bool samePhone(String a, String b) {
  final x = bnToEn(a).replaceAll(RegExp(r'[^0-9]'), '');
  final y = bnToEn(b).replaceAll(RegExp(r'[^0-9]'), '');
  if (x.length < 7 || y.length < 7) return false;
  final n = x.length < 10 || y.length < 10 ? 7 : 10;
  return x.substring(x.length - n) == y.substring(y.length - n);
}

final _webUrl = RegExp(r'^https?://', caseSensitive: false);
final _bareUrl = RegExp(r'^[\w-]+(\.[\w-]+)+(/\S*)?$');
final _handle = RegExp(r'^[\w.\-]{1,100}$');

bool _numberLike(String v) =>
    RegExp(r'^\+?[\d\s\-()]{6,}$').hasMatch(bnToEn(v));

/// A typed handle without the leading `@` and the site's own address:
/// `https://facebook.com/rahim.uddin` → `rahim.uddin`.
String _user(String v, List<String> hosts) {
  var u = v.trim();
  for (final h in hosts) {
    final m = RegExp(
      '^(https?://)?(www\\.|m\\.)?${RegExp.escape(h)}/+',
      caseSensitive: false,
    ).firstMatch(u);
    if (m != null) {
      u = u.substring(m.end);
      break;
    }
  }
  u = u.replaceAll(RegExp(r'^@+'), '');
  u = u.split(RegExp(r'[?#]')).first;
  return u.replaceAll(RegExp(r'/+$'), '');
}

/// Where tapping [value] for [key] should go, or null when there is no
/// link for it (imo has no public web link) or the value is not usable.
///
/// Only `https:`, `viber:` and `mailto:` links are ever made, so a typed
/// value can never turn into a `javascript:` link.
Uri? socialUri(String key, String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  Uri? web(String url) {
    final u = Uri.tryParse(url);
    return u != null && (u.scheme == 'https' || u.scheme == 'http') ? u : null;
  }

  Uri? site(String base, List<String> hosts, {String prefix = ''}) {
    if (_webUrl.hasMatch(v)) return web(v);
    final u = _user(v, hosts);
    if (u.isEmpty) return null;
    if (u.contains('/')) {
      // A path on the site: linkedin.com/company/x, youtube.com/c/x.
      return web('https://${hosts.first}/$u');
    }
    if (!_handle.hasMatch(u)) return null;
    return web('$base$prefix$u');
  }

  switch (key) {
    case 'facebook':
      return site('https://facebook.com/', ['facebook.com', 'fb.com']);
    case 'messenger':
      return site('https://m.me/', ['m.me', 'messenger.com/t']);
    case 'instagram':
      return site('https://instagram.com/', ['instagram.com']);
    case 'linkedin':
      return site('https://linkedin.com/in/', [
        'linkedin.com',
        'linkedin.com/in',
      ]);
    case 'x':
      return site('https://x.com/', ['x.com', 'twitter.com']);
    case 'youtube':
      return site('https://youtube.com/', ['youtube.com'], prefix: '@');
    case 'tiktok':
      return site('https://tiktok.com/', ['tiktok.com'], prefix: '@');
    case 'website':
      if (_webUrl.hasMatch(v)) return web(v);
      return _bareUrl.hasMatch(v) ? web('https://$v') : null;
    case 'whatsapp':
      if (_webUrl.hasMatch(v)) return web(v);
      if (!_numberLike(v)) return null;
      return Uri.https('wa.me', '/${intlDigits(v)}');
    case 'telegram':
      if (_webUrl.hasMatch(v)) return web(v);
      if (_numberLike(v)) return Uri.parse('https://t.me/+${intlDigits(v)}');
      return site('https://t.me/', ['t.me', 'telegram.me']);
    case 'viber':
      if (!_numberLike(v)) return null;
      return Uri.parse('viber://chat?number=%2B${intlDigits(v)}');
    default:
      return null;
  }
}

/// The handle as shown on a person's page: a username without the site's
/// address, a number as typed.
String socialShown(String key, String value) {
  final v = value.trim();
  if (key == 'website') {
    return v.replaceFirst(_webUrl, '').replaceAll(RegExp(r'/+$'), '');
  }
  if (_numberLike(v)) return v;
  final u = _user(v, const [
    'facebook.com',
    'fb.com',
    'm.me',
    'messenger.com/t',
    'instagram.com',
    'linkedin.com/in',
    'linkedin.com',
    'x.com',
    'twitter.com',
    'youtube.com',
    'tiktok.com',
    't.me',
    'telegram.me',
  ]);
  return u.isEmpty ? v : (u.contains('/') ? u : '@$u');
}

/// A rough email check — enough to catch typos, not to validate.
bool looksLikeEmail(String v) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(v.trim());

/// Which platform a link found somewhere (a phone contact's website list)
/// belongs to, or null when it is just a website.
String? socialKeyOfUrl(String url) {
  final u = url.toLowerCase();
  const hosts = {
    'facebook.com': 'facebook',
    'fb.com': 'facebook',
    'm.me': 'messenger',
    'messenger.com': 'messenger',
    'instagram.com': 'instagram',
    'linkedin.com': 'linkedin',
    'twitter.com': 'x',
    'x.com': 'x',
    'youtube.com': 'youtube',
    'youtu.be': 'youtube',
    'tiktok.com': 'tiktok',
    't.me': 'telegram',
    'wa.me': 'whatsapp',
  };
  for (final e in hosts.entries) {
    if (RegExp('(^|[/.])${RegExp.escape(e.key)}(/|\$)')
        .hasMatch(u.replaceFirst(_webUrl, ''))) {
      return e.value;
    }
  }
  return null;
}

/// Which platform a phone contact's social label or custom label names
/// ("WhatsApp", "facebook", "Twitter"), or null.
String? socialKeyOfLabel(String label) {
  final l = label.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (l.isEmpty) return null;
  if (l.contains('whatsapp')) return 'whatsapp';
  if (l.contains('messenger')) return 'messenger';
  if (l.contains('facebook') || l == 'fb') return 'facebook';
  if (l.contains('telegram')) return 'telegram';
  if (l.contains('viber')) return 'viber';
  if (l == 'imo') return 'imo';
  if (l.contains('instagram')) return 'instagram';
  if (l.contains('linkedin')) return 'linkedin';
  if (l.contains('twitter') || l == 'x') return 'x';
  if (l.contains('youtube')) return 'youtube';
  if (l.contains('tiktok')) return 'tiktok';
  return null;
}
