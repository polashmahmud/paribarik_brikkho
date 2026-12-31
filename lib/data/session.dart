import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config.dart';
import 'api.dart';

class Account {
  final int id;
  final String phone;
  final String name;

  const Account({required this.id, required this.phone, this.name = ''});

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    id: j['id'] as int,
    phone: j['phone'] as String,
    name: j['name'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {'id': id, 'phone': phone, 'name': name};
}

/// Where the token is kept; replaced by a map in tests.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class DeviceSecretStore implements SecretStore {
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) =>
      _storage.write(key: key, value: value);
}

/// Who is signed in. The phone number and PIN are never stored, only the
/// token the server gave for them.
class Session extends ChangeNotifier {
  final Api api;
  final SecretStore _secrets;

  Account? account;

  /// The server ended this sign-in (PIN changed elsewhere, or reset). The
  /// data here stays until the same person signs in again.
  bool expired = false;

  Session(this.api, this._secrets);

  bool get signedIn => account != null && api.token != null;

  Future<void> load() async {
    try {
      api.token = await _secrets.read('token');
      final saved = await _secrets.read('account');
      if (saved != null) {
        account = Account.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      }
    } catch (e) {
      // The key that locks the token was lost: signing in again is the way out.
      debugPrint('session: $e');
      api.token = null;
    }
    expired = account != null && api.token == null;
  }

  Future<void> register(String phone, String pin) =>
      _signIn('auth/register', phone, pin);

  Future<void> login(String phone, String pin) =>
      _signIn('auth/login', phone, pin);

  Future<void> _signIn(String path, String phone, String pin) async {
    final res = await api.post(path, {
      'phone': phone,
      'pin': pin,
      'app': appSlug,
      'device': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
    });
    api.token = res['token'] as String;
    account = Account.fromJson(res['user'] as Map<String, dynamic>);
    expired = false;
    await _secrets.write('token', api.token);
    await _saveAccount();
    notifyListeners();
  }

  Future<void> changePin(String current, String next) =>
      api.put('account/pin', {'current_pin': current, 'pin': next});

  Future<void> deleteAccount(String pin) async {
    await api.delete('account', {'current_pin': pin});
    await _forget();
  }

  Future<void> logout() async {
    try {
      await api.post('auth/logout');
    } on ApiException {
      // Offline, or already ended: leaving this device is what matters.
    }
    await _forget();
  }

  /// Called when any request comes back 401.
  Future<void> expire() async {
    if (expired || account == null) return;
    expired = true;
    api.token = null;
    await _secrets.write('token', null);
    notifyListeners();
  }

  Future<void> _saveAccount() =>
      _secrets.write('account', jsonEncode(account!.toJson()));

  Future<void> _forget() async {
    api.token = null;
    account = null;
    expired = false;
    await _secrets.write('token', null);
    await _secrets.write('account', null);
    notifyListeners();
  }
}
