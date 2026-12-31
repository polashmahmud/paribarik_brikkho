import 'package:flutter/foundation.dart';

/// Where core-api runs. A release build must be given one:
/// `flutter build apk --dart-define=API_URL=https://api.example.com`,
/// and the same for `flutter build windows` and `flutter build web`.
const _apiUrl = String.fromEnvironment('API_URL');

String get apiUrl {
  if (_apiUrl.isNotEmpty) return _apiUrl;
  if (kReleaseMode) return '';
  // The Android emulator reaches the computer it runs on at 10.0.2.2.
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8000'
      : 'http://127.0.0.1:8000';
}

/// This app's name in core-api's config/apps.php.
const appSlug = 'tree';
