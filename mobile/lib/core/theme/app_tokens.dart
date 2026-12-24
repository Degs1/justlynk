import 'package:material_ui/material_ui.dart';

/// Spacing scale following the 4px system from DESIGN.md & Stitch tokens.
abstract final class AppSpacing {
  static const double micro = 4;
  static const double compact = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double section = 32;
}

/// Corner radius tokens from Stitch design system.
abstract final class AppRadii {
  static const double sm = 8;
  static const double base = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double full = 9999;

  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius baseAll = BorderRadius.circular(base);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius xlAll = BorderRadius.circular(xl);
  static final BorderRadius fullAll = BorderRadius.circular(full);
}

/// Motion durations and curves from Stitch design system.
abstract final class AppMotion {
  static const Duration press = Duration(milliseconds: 100);
  static const Duration stateChange = Duration(milliseconds: 150);
  static const Duration sheetEnter = Duration(milliseconds: 250);
  static const Duration sheetExit = Duration(milliseconds: 180);

  static const Curve pressCurve = Curves.easeOut;
  static const Curve stateChangeCurve = Cubic(0.2, 0, 0, 1);
  static const Curve sheetEnterCurve = Cubic(0.2, 0, 0, 1);
  static const Curve sheetExitCurve = Cubic(0.3, 0, 1, 1);
}

/// Semantic colors — strictly independent of the customizable accent color.
abstract final class AppSemanticColors {
  static const Color success = Color(0xFF15803D);
  static const Color successTint = Color(0xFF22C55E);
  static const Color onSuccess = Color(0xFFFFFFFF);

  static const Color warning = Color(0xFFB45309);
  static const Color warningTint = Color(0xFFF59E0B);
  static const Color onWarning = Color(0xFFFFFFFF);

  static const Color error = Color(0xFFDC2626);
  static const Color errorTint = Color(0xFFEF4444);
  static const Color onError = Color(0xFFFFFFFF);

  static const Color info = Color(0xFF2563EB);
  static const Color infoTint = Color(0xFF3B82F6);
  static const Color onInfo = Color(0xFFFFFFFF);

  static const Color neutral = Color(0xFF52525B);
  static const Color onNeutral = Color(0xFFFFFFFF);
}

/// Preset accent color option matching Stitch `accent_color` screen.
class AccentPreset {
  const AccentPreset({
    required this.name,
    required this.hex,
    required this.color,
    this.isDefault = false,
  });

  final String name;
  final String hex;
  final Color color;
  final bool isDefault;
}

abstract final class AppAccentPresets {
  static const List<AccentPreset> all = [
    AccentPreset(
      name: 'Monochrome',
      hex: '#FFFFFF',
      color: Color(0xFFFFFFFF),
      isDefault: true,
    ),
    AccentPreset(
      name: 'Electric Lime',
      hex: '#A3E635',
      color: Color(0xFFA3E635),
    ),
    AccentPreset(
      name: 'Cyan',
      hex: '#22D3EE',
      color: Color(0xFF22D3EE),
    ),
    AccentPreset(
      name: 'Amber',
      hex: '#F59E0B',
      color: Color(0xFFF59E0B),
    ),
    AccentPreset(
      name: 'Blue',
      hex: '#3B82F6',
      color: Color(0xFF3B82F6),
    ),
    AccentPreset(
      name: 'Coral Pink',
      hex: '#FB7185',
      color: Color(0xFFFB7185),
    ),
  ];
}
