import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

bool get isWindows =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// The layout for a mouse and a keyboard: a sidebar and dialogs. The Windows
/// app has it always, a browser when its window is wide enough. Everywhere
/// else it is the phone layout.
bool get isDesktop => kIsWeb ? webLayout.wide : isWindows;

/// What to call the thing the app runs on.
String get deviceName => kIsWeb
    ? 'ব্রাউজার'
    : isWindows
    ? 'কম্পিউটার'
    : 'ফোন';

final webLayout = WebLayout();

/// Follows the size of the browser window. Changing the layout rebuilds the
/// app, so it waits until no page or form is open.
class WebLayout extends ChangeNotifier with WidgetsBindingObserver {
  bool wide = false;
  int _open = 0;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    wide = _fits;
  }

  bool get _fits {
    if (defaultTargetPlatform
        case TargetPlatform.android || TargetPlatform.iOS) {
      return false;
    }
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize.width / view.devicePixelRatio >= 1000;
  }

  @override
  void didChangeMetrics() => _look();

  void _look() {
    if (_open > 0 || wide == _fits) return;
    wide = !wide;
    notifyListeners();
  }

  Future<T> during<T>(Future<T> page) async {
    _open++;
    try {
      return await page;
    } finally {
      _open--;
      if (kIsWeb) _look();
    }
  }
}
