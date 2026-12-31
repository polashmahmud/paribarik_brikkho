import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:timezone/timezone.dart' as tz;

import '../data/store.dart';
import '../platform.dart';
import '../util/family_days.dart';

/// Keeps this device's birthday and remembrance notifications in step with
/// the tree. A closed web page cannot show one, so a browser has none.
class Reminder {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// What was lined up last, so that nothing is redone for no change.
  static String? _planned;
  static Timer? _soon;

  /// Plans now and after every change. Called at every start, so they never
  /// run out while the app is in use.
  static void follow(Store store) {
    if (kIsWeb) return;
    void later() {
      _soon?.cancel();
      _soon = Timer(const Duration(seconds: 2), () => _plan(store));
    }

    store.addListener(later);
    later();
  }

  static Future<void> _plan(Store s) async {
    // Nothing is known about the tree yet; what was planned before stands.
    if (s.session.signedIn && s.stage == Stage.loading) return;
    final list = familyReminders(
      graph: s.graph,
      kin: s.kin,
      on: {
        for (final r in Remind.values)
          if (s.reminds(r)) r,
      },
      now: clock.now(),
    );
    final plan = '$list';
    if (plan == _planned) return;
    try {
      await _init();
      await _plugin.cancelAll();
      for (final (i, r) in list.indexed) {
        await _plugin.zonedSchedule(
          id: i,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'family_days',
              'জন্মদিন ও স্মরণ',
            ),
            iOS: DarwinNotificationDetails(),
            windows: WindowsNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      _planned = plan;
    } catch (e) {
      debugPrint('reminder: $e');
    }
  }

  static Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('ic_notification'),
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        windows: isWindows ? _windows() : null,
      ),
    );
    _ready = true;
  }

  static WindowsInitializationSettings _windows() =>
      WindowsInitializationSettings(
        appName: 'পারিবারিক বৃক্ষ',
        appUserModelId: 'PolashMahmud.ParibarikBrikkho.Desktop',
        guid: '7024bd2e-9c23-4d54-a07f-9c528cc47fe9',
        iconPath: p.join(
          p.dirname(Platform.resolvedExecutable),
          'data',
          'flutter_assets',
          'assets',
          'icon',
          'icon.png',
        ),
      );

  /// False when the person said no.
  static Future<bool> askPermission() async {
    // Windows does not ask.
    if (kIsWeb || isWindows) return true;
    try {
      await _init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('reminder: $e');
      return false;
    }
  }
}
