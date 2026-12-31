import 'package:flutter/material.dart';

import 'platform.dart';

/// Warm paper and ink. Colour is kept for two jobs: [green] says what to press
/// next, and [pos] and [red] say how money stands. Everything else is gray.
abstract final class AppColors {
  static const page = Color(0xFFFDFCFA);

  /// The soft fill of fields, chips and quiet buttons.
  static const soft = Color(0xFFF5F2EE);
  static const track = Color(0xFFE6E1DB);
  static const line = Color(0xFFEBE7E2);

  /// White, for what floats: the tab bar, a picked segment, a receipt.
  static const raised = Colors.white;

  static const ink = Color(0xFF2E2926);
  static const ink2 = Color(0xFF6A625D);

  /// The lightest tone text may use: 4.5:1 on every surface here.
  static const ink3 = Color(0xFF716A65);

  static const green = Color(0xFF1F5C3F);
  static const greenSoft = Color(0x1A1F5C3F);

  static const pos = Color(0xFF2F7355);
  static const posSoft = Color(0xFFE9F1EC);
  static const red = Color(0xFFA84A48);
  static const redSoft = Color(0xFFF7ECEA);
  static const amberInk = Color(0xFF855210);
  static const amberSoft = Color(0xFFF8F0E2);
  static const info = Color(0xFF3F62A8);
  static const infoSoft = Color(0xFFEAEFF8);

  /// A hero that is not about money owed or paid.
  static const even = Color(0xFFF4F0EC);

  /// The one shadow, only under what floats.
  static const shadow = [
    BoxShadow(color: Color(0x0A2E2926), spreadRadius: 1),
    BoxShadow(
      color: Color(0x2E2E2926),
      offset: Offset(0, 8),
      blurRadius: 28,
      spreadRadius: -14,
    ),
  ];
}

/// Nothing under 12. From [display] up, type is light: size is enough.
abstract final class AppText {
  static const meta = 12.0;
  static const label = 13.0;
  static const body = 15.0;
  static const bodyLg = 16.0;
  static const section = 18.0;
  static const display = 24.0;
  static const pageTitle = 30.0;
  static const hero = 48.0;
}

/// Named by what they round.
abstract final class AppRadius {
  static const inner = 12.0;
  static const tile = 16.0;
  static const card = 28.0;
  static const pill = 999.0;
}

/// Space, not lines, keeps things apart.
abstract final class Gap {
  static double get page => isDesktop ? 28 : 20;
}

abstract final class AppIcon {
  static const s12 = 12.0;
  static const s14 = 14.0;
  static const s16 = 16.0;
  static const s18 = 18.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
}

const appFont = 'Li Ador Noirrit';
const tapDuration = Duration(milliseconds: 150);

/// No animation when the device asks for reduced motion.
Duration motion(BuildContext context, Duration d) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    surface: AppColors.page,
    error: AppColors.red,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: appFont,
    scaffoldBackgroundColor: AppColors.page,
    dividerColor: AppColors.line,
    dividerTheme: const DividerThemeData(color: AppColors.line),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.green
            : AppColors.track,
      ),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 500),
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.green,
    ),
  );
}
