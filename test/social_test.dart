import 'dart:convert';

import 'package:paribarik_brikkho/models.dart';
import 'package:paribarik_brikkho/util/social_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('bdMobile / bdOperator', () {
    test('reads every common way of writing a number', () {
      for (final n in [
        '01711-234567',
        '+880 1711 234567',
        '8801711234567',
        '1711234567',
      ]) {
        expect(bdMobile(n), '01711234567', reason: n);
      }
      expect(bdMobile('0171123'), isNull);
      expect(bdMobile('01211234567'), isNull);
      expect(bdMobile('+44 7700 900123'), isNull);
    });

    test('names the operator from the prefix', () {
      expect(bdOperator('01711234567'), 'গ্রামীণফোন');
      expect(bdOperator('01311234567'), 'গ্রামীণফোন');
      expect(bdOperator('01911234567'), 'বাংলালিংক');
      expect(bdOperator('01411234567'), 'বাংলালিংক');
      expect(bdOperator('01811234567'), 'রবি');
      expect(bdOperator('01611234567'), 'এয়ারটেল');
      expect(bdOperator('01511234567'), 'টেলিটক');
      expect(bdOperator('12345'), isNull);
    });

    test('samePhone matches the same line written differently', () {
      expect(samePhone('01711-234567', '+8801711234567'), isTrue);
      expect(samePhone('01711234567', '01811234567'), isFalse);
      expect(samePhone('', '01711234567'), isFalse);
    });
  });

  group('socialUri', () {
    String? u(String k, String v) => socialUri(k, v)?.toString();

    test('usernames and links become the site link', () {
      expect(u('facebook', 'rahim.uddin'), 'https://facebook.com/rahim.uddin');
      expect(u('facebook', '@rahim'), 'https://facebook.com/rahim');
      expect(u('facebook', 'facebook.com/rahim'), 'https://facebook.com/rahim');
      expect(
        u('facebook', 'https://www.facebook.com/rahim?ref=x'),
        'https://www.facebook.com/rahim?ref=x',
      );
      expect(u('instagram', '@rahim_bd'), 'https://instagram.com/rahim_bd');
      expect(u('linkedin', 'rahim'), 'https://linkedin.com/in/rahim');
      expect(
        u('linkedin', 'linkedin.com/company/acme'),
        'https://linkedin.com/company/acme',
      );
      expect(u('x', '@jack'), 'https://x.com/jack');
      expect(u('youtube', '@chan'), 'https://youtube.com/@chan');
      expect(u('tiktok', 'rahim'), 'https://tiktok.com/@rahim');
      expect(u('messenger', 'rahim'), 'https://m.me/rahim');
      expect(u('website', 'example.com'), 'https://example.com');
    });

    test('numbers open the messaging apps', () {
      expect(u('whatsapp', '01711-234567'), 'https://wa.me/8801711234567');
      expect(u('telegram', '01711234567'), 'https://t.me/+8801711234567');
      expect(u('telegram', '@rahim'), 'https://t.me/rahim');
      expect(u('viber', '01711234567'), 'viber://chat?number=%2B8801711234567');
      expect(u('imo', '01711234567'), isNull);
    });

    test('never makes a script link', () {
      expect(u('facebook', 'javascript:alert(1)'), isNull);
      expect(u('website', 'javascript:alert(1)'), isNull);
      expect(u('whatsapp', 'javascript:alert(1)'), isNull);
      expect(u('website', ''), isNull);
    });
  });

  test('socialShown trims the site address', () {
    expect(socialShown('facebook', 'https://facebook.com/rahim'), '@rahim');
    expect(socialShown('whatsapp', '01711-234567'), '01711-234567');
    expect(socialShown('website', 'https://example.com/'), 'example.com');
  });

  test('labels and links found on a phone contact map to platforms', () {
    expect(socialKeyOfUrl('https://www.facebook.com/rahim'), 'facebook');
    expect(socialKeyOfUrl('instagram.com/rahim'), 'instagram');
    expect(socialKeyOfUrl('https://example.com'), isNull);
    expect(socialKeyOfUrl('https://notfacebook.com/x'), isNull);
    expect(socialKeyOfLabel('WhatsApp'), 'whatsapp');
    expect(socialKeyOfLabel('Twitter'), 'x');
    expect(socialKeyOfLabel('Work'), isNull);
  });

  test('looksLikeEmail', () {
    expect(looksLikeEmail('a@b.com'), isTrue);
    expect(looksLikeEmail('a@b'), isFalse);
    expect(looksLikeEmail('a b@c.com'), isFalse);
  });

  test('a day-only birthday: kept, read as MM-dd, no age', () {
    final p = Relative(id: 'd', name: 'ইতি', birthDay: '01-12').copy();
    expect(p.birthMd, '01-12');
    expect(p.turnsIn(2027), isNull);
    final full = Relative(id: 'f', birth: '2001-09-21');
    expect(full.birthMd, '09-21');
    expect(full.turnsIn(2027), 26);
  });

  test('a person comes back the same from what the server keeps', () {
    final p = Relative(
      id: 'r1',
      name: 'রহিম',
      nick: 'রনি',
      fatherId: 'f',
      spouses: [const RelativeSpouse('w', 2010)],
      bonds: ['b'],
      birthYear: 1950,
      approx: true,
      phones: ['01711234567'],
      emails: ['a@b.com'],
      social: {'facebook': 'rahim', 'whatsapp': '01711234567'},
      note: 'নোট',
    );
    final sent = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    expect(Relative.fromJson('r1', sent).toJson(), p.toJson());
    // PHP sends an empty map as a list.
    expect(Relative.fromJson('r1', {...sent, 'social': []}).social, isEmpty);
  });
}
