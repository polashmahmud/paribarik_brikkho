import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../util/fmt.dart';
import '../util/social_links.dart';
import '../widgets/parts.dart';

Future<void> call(BuildContext context, String phone) => _open(
  context,
  Uri(scheme: 'tel', path: bnToEn(phone).replaceAll(RegExp(r'[^0-9+]'), '')),
  phone,
);

/// Opens a chat, with [text] typed in it but not sent.
Future<void> openWhatsApp(BuildContext context, String phone, {String? text}) =>
    _open(
      context,
      Uri.parse(
        'https://wa.me/${intlDigits(phone)}'
        '${text == null ? '' : '?text=${Uri.encodeComponent(text)}'}',
      ),
      phone,
    );

Future<void> openEmail(BuildContext context, String email) =>
    _open(context, Uri(scheme: 'mailto', path: email.trim()), email);

/// imo has no link to open, so its number is copied.
Future<void> openSocial(BuildContext context, String key, String value) =>
    _open(context, socialUri(key, value), value);

/// Copies what it was about when nothing on the device can open it.
Future<void> _open(BuildContext context, Uri? uri, String what) async {
  var ok = false;
  if (uri != null) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('launch: $e');
    }
  }
  if (!ok && context.mounted) {
    await copyText(context, what, 'কপি হয়েছে: ${bn(what)}');
  }
}
