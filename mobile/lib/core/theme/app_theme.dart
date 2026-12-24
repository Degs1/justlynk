import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../config/server_config.dart';
import 'app_tokens.dart';

/// Theme extension carrying exact JustLynk dark & light tokens from Stitch.
@immutable
class JustLynkColors extends ThemeExtension<JustLynkColors> {
  const JustLynkColors({
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.onSurface,
    required this.surface2,
    required this.surface3,
    required this.onSurfaceVariant,
    required this.border,
    required this.outline,
    required this.textMuted,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.glassSurface,
    required this.glassBorder,
    required this.isDark,
    this.liquidGlassEnabled = true,
  });

  final Color background;
  final Color onBackground;
  final Color surface;
  final Color onSurface;
  final Color surface2;
  final Color surface3;
  final Color onSurfaceVariant;
  final Color border;
  final Color outline;
  final Color textMuted;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color glassSurface;
  final Color glassBorder;
  final bool isDark;
  final bool liquidGlassEnabled;

  static Color _contrastOn(Color color) {
    return ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF090909);
  }

  factory JustLynkColors.dark({
    Color? customAccent,
    bool liquidGlassEnabled = true,
  }) {
    final accent = customAccent ?? const Color(0xFFFFFFFF);
    return JustLynkColors(
      background: const Color(0xFF090909),
      onBackground: const Color(0xFFF5F5F5),
      surface: const Color(0xFF111111),
      onSurface: const Color(0xFFF5F5F5),
      surface2: const Color(0xFF191919),
      surface3: const Color(0xFF222222),
      onSurfaceVariant: const Color(0xFFA1A1AA),
      border: const Color(0xFF2B2B2B),
      outline: const Color(0xFF2B2B2B),
      textMuted: const Color(0xFF71717A),
      primary: accent,
      onPrimary: _contrastOn(accent),
      secondary: const Color(0xFF222222),
      onSecondary: const Color(0xFFF5F5F5),
      glassSurface: const Color(0xFF191919),
      glassBorder: const Color(0xFF3F3F46),
      isDark: true,
      liquidGlassEnabled: liquidGlassEnabled,
    );
  }

  factory JustLynkColors.light({
    Color? customAccent,
    bool liquidGlassEnabled = true,
  }) {
    final isWhiteDefault =
        customAccent == null || customAccent.toARGB32() == 0xFFFFFFFF;
    final accent = isWhiteDefault ? const Color(0xFF18181B) : customAccent;
    return JustLynkColors(
      background: const Color(0xFFF8F9FA),
      onBackground: const Color(0xFF09090B),
      surface: const Color(0xFFFFFFFF),
      onSurface: const Color(0xFF09090B),
      surface2: const Color(0xFFF1F3F5),
      surface3: const Color(0xFFE9ECEF),
      onSurfaceVariant: const Color(0xFF3F3F46),
      border: const Color(0xFFE4E4E7),
      outline: const Color(0xFFD4D4D8),
      textMuted: const Color(0xFF52525B),
      primary: accent,
      onPrimary: _contrastOn(accent),
      secondary: const Color(0xFFE4E4E7),
      onSecondary: const Color(0xFF18181B),
      glassSurface: const Color(0xFFFFFFFF),
      glassBorder: const Color(0xFFD4D4D8),
      isDark: false,
      liquidGlassEnabled: liquidGlassEnabled,
    );
  }

  @override
  JustLynkColors copyWith({
    Color? background,
    Color? onBackground,
    Color? surface,
    Color? onSurface,
    Color? surface2,
    Color? surface3,
    Color? onSurfaceVariant,
    Color? border,
    Color? outline,
    Color? textMuted,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? onSecondary,
    Color? glassSurface,
    Color? glassBorder,
    bool? isDark,
    bool? liquidGlassEnabled,
  }) {
    return JustLynkColors(
      background: background ?? this.background,
      onBackground: onBackground ?? this.onBackground,
      surface: surface ?? this.surface,
      onSurface: onSurface ?? this.onSurface,
      surface2: surface2 ?? this.surface2,
      surface3: surface3 ?? this.surface3,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      border: border ?? this.border,
      outline: outline ?? this.outline,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      glassSurface: glassSurface ?? this.glassSurface,
      glassBorder: glassBorder ?? this.glassBorder,
      isDark: isDark ?? this.isDark,
      liquidGlassEnabled: liquidGlassEnabled ?? this.liquidGlassEnabled,
    );
  }

  @override
  JustLynkColors lerp(ThemeExtension<JustLynkColors>? other, double t) {
    if (other is! JustLynkColors) return this;
    return JustLynkColors(
      background: Color.lerp(background, other.background, t)!,
      onBackground: Color.lerp(onBackground, other.onBackground, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      surface3: Color.lerp(surface3, other.surface3, t)!,
      onSurfaceVariant:
          Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
      border: Color.lerp(border, other.border, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      glassSurface: Color.lerp(glassSurface, other.glassSurface, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
      liquidGlassEnabled:
          t < 0.5 ? liquidGlassEnabled : other.liquidGlassEnabled,
    );
  }
}

/// Convenient BuildContext accessor for JustLynk design tokens.
extension JustLynkThemeContext on BuildContext {
  JustLynkColors get jl =>
      Theme.of(this).extension<JustLynkColors>() ?? JustLynkColors.dark();
}

/// Canonical JustLynk typography scale (`Inter` + `Spline Sans Mono`).
///
/// Base font styles are cached once to avoid re-invoking `GoogleFonts` lookups
/// on every build frame and tab transition.
abstract final class JustLynkTypography {
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static final TextStyle _headlineLgBase = GoogleFonts.inter(
    fontSize: 28,
    height: 34 / 28,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w600,
  );

  static final TextStyle _headlineMdBase = GoogleFonts.inter(
    fontSize: 20,
    height: 26 / 20,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w600,
  );

  static final TextStyle _titleMdBase = GoogleFonts.inter(
    fontSize: 16,
    height: 22 / 16,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w500,
  );

  static final TextStyle _bodyMdBase = GoogleFonts.inter(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
  );

  static final TextStyle _bodySmBase = GoogleFonts.inter(
    fontSize: 12,
    height: 18 / 12,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
  );

  static final TextStyle _labelMdBase = GoogleFonts.inter(
    fontSize: 13,
    height: 18 / 13,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w500,
  );

  static final TextStyle _labelSmBase = GoogleFonts.inter(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w500,
  );

  static final TextStyle _monoLgBase = GoogleFonts.splineSansMono(
    fontSize: 24,
    height: 30 / 24,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w600,
    fontFeatures: _tabular,
  );

  static final TextStyle _monoSmBase = GoogleFonts.splineSansMono(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    fontFeatures: _tabular,
  );

  /// Preloads all font weights during splash so tab switches never hitch.
  static Future<void> preloadFonts() async {
    try {
      await GoogleFonts.pendingFonts([
        _bodyMdBase,
        _labelMdBase,
        _headlineLgBase,
        _monoSmBase,
        _monoLgBase,
      ]);
    } catch (_) {
      // Ignore offline/test font fetch failures cleanly.
    }
  }

  static TextStyle headlineLg(Color color) =>
      _headlineLgBase.copyWith(color: color);

  static TextStyle headlineMd(Color color) =>
      _headlineMdBase.copyWith(color: color);

  static TextStyle titleMd(Color color) => _titleMdBase.copyWith(color: color);

  static TextStyle bodyMd(Color color) => _bodyMdBase.copyWith(color: color);

  static TextStyle bodySm(Color color) => _bodySmBase.copyWith(color: color);

  static TextStyle labelMd(Color color) => _labelMdBase.copyWith(color: color);

  static TextStyle labelSm(Color color) => _labelSmBase.copyWith(color: color);

  static TextStyle monoLg(Color color) => _monoLgBase.copyWith(color: color);

  static TextStyle monoSm(Color color) => _monoSmBase.copyWith(color: color);

  static TextTheme buildTextTheme(JustLynkColors c) => TextTheme(
        headlineLarge: headlineLg(c.onBackground),
        headlineMedium: headlineMd(c.onBackground),
        titleMedium: titleMd(c.onSurface),
        bodyMedium: bodyMd(c.onSurface),
        bodySmall: bodySm(c.onSurfaceVariant),
        labelLarge: labelMd(c.onSurface),
        labelMedium: labelMd(c.onSurface),
        labelSmall: labelSm(c.onSurfaceVariant),
      );
}

/// Builds complete Material 3 ThemeData without default purple tint.
abstract final class AppTheme {
  static ThemeData dark({
    Color? customAccent,
    bool liquidGlassEnabled = true,
  }) {
    final c = JustLynkColors.dark(
      customAccent: customAccent,
      liquidGlassEnabled: liquidGlassEnabled,
    );
    return _buildTheme(c, Brightness.dark);
  }

  static ThemeData light({
    Color? customAccent,
    bool liquidGlassEnabled = true,
  }) {
    final c = JustLynkColors.light(
      customAccent: customAccent,
      liquidGlassEnabled: liquidGlassEnabled,
    );
    return _buildTheme(c, Brightness.light);
  }

  static ThemeData _buildTheme(JustLynkColors c, Brightness brightness) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      error: AppSemanticColors.errorTint,
      onError: AppSemanticColors.onError,
      surface: c.surface,
      onSurface: c.onSurface,
      surfaceContainerHighest: c.surface3,
      surfaceContainerHigh: c.surface2,
      surfaceContainer: c.surface,
      outline: c.border,
      outlineVariant: c.outline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      colorScheme: colorScheme,
      textTheme: JustLynkTypography.buildTextTheme(c),
      dividerColor: c.border,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.onBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mdAll,
          side: BorderSide(color: c.border),
        ),
      ),
      extensions: [c],
    );
  }
}

/// Riverpod-managed theme & customizable accent state.
@immutable
class ThemeState {
  const ThemeState({
    this.mode = ThemeMode.dark,
    this.customAccent,
    this.liquidGlassEnabled = true,
  });

  final ThemeMode mode;

  /// Null means default monochrome (white on dark, zinc-900 on light).
  final Color? customAccent;

  /// When true, floating bars/sheets/overlays render frosted `BackdropFilter`.
  /// When false, they fall back to lightweight translucent surfaces.
  final bool liquidGlassEnabled;

  ThemeState copyWith({
    ThemeMode? mode,
    Color? customAccent,
    bool clearAccent = false,
    bool? liquidGlassEnabled,
  }) {
    return ThemeState(
      mode: mode ?? this.mode,
      customAccent: clearAccent ? null : (customAccent ?? this.customAccent),
      liquidGlassEnabled: liquidGlassEnabled ?? this.liquidGlassEnabled,
    );
  }
}

class ThemeController extends Notifier<ThemeState> {
  static const String _modeKey = 'justlynk.theme.mode';
  static const String _accentKey = 'justlynk.theme.accent';
  static const String _liquidGlassKey = 'justlynk.theme.liquid_glass';

  bool _userMutated = false;
  bool _disposed = false;

  @override
  ThemeState build() {
    _userMutated = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(hydrate);
    return const ThemeState();
  }

  Future<void> hydrate() async {
    try {
      final storage = ref.read(secureStorageProvider);
      final rawMode = await storage.read(key: _modeKey);
      final rawAccent = await storage.read(key: _accentKey);
      final rawGlass = await storage.read(key: _liquidGlassKey);
      if (_disposed || _userMutated) return;

      final mode = _parseThemeMode(rawMode) ?? state.mode;
      final parsedAccent = _parseHexColor(rawAccent);
      final hasAccent = rawAccent != null && rawAccent.isNotEmpty;
      final glass = rawGlass == null ? state.liquidGlassEnabled : rawGlass != 'false';

      state = ThemeState(
        mode: mode,
        customAccent: hasAccent ? parsedAccent : state.customAccent,
        liquidGlassEnabled: glass,
      );
    } catch (_) {
      // Keep default theme if secure storage is unavailable in tests.
    }
  }

  void _persistWrite(String key, String value) {
    try {
      unawaited(
        ref
            .read(secureStorageProvider)
            .write(key: key, value: value)
            .then<void>((_) {}, onError: (_) {}),
      );
    } catch (_) {}
  }

  void _persistDelete(String key) {
    try {
      unawaited(
        ref
            .read(secureStorageProvider)
            .delete(key: key)
            .then<void>((_) {}, onError: (_) {}),
      );
    } catch (_) {}
  }

  static ThemeMode? _parseThemeMode(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => null,
    };
  }

  static String _modeToStorage(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
  }

  static Color? _parseHexColor(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim().replaceFirst('#', '').toUpperCase();
    if (cleaned.length != 6) return null;
    if (cleaned == 'FFFFFF' || cleaned == '18181B') return null;
    final rgb = int.tryParse(cleaned, radix: 16);
    if (rgb == null) return null;
    return Color(0xFF000000 | rgb);
  }

  static String _colorToHex(Color color) {
    final rgb = (color.toARGB32() & 0x00FFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    return '#$rgb';
  }

  void setThemeMode(ThemeMode mode) {
    _userMutated = true;
    state = state.copyWith(mode: mode);
    _persistWrite(_modeKey, _modeToStorage(mode));
  }

  void setAccentColor(Color? color) {
    _userMutated = true;
    if (color == null ||
        color.toARGB32() == 0xFFFFFFFF ||
        color.toARGB32() == 0xFF18181B) {
      state = state.copyWith(clearAccent: true);
      _persistDelete(_accentKey);
      return;
    }
    state = state.copyWith(customAccent: color);
    _persistWrite(_accentKey, _colorToHex(color));
  }

  void setLiquidGlass(bool enabled) {
    _userMutated = true;
    state = state.copyWith(liquidGlassEnabled: enabled);
    _persistWrite(_liquidGlassKey, enabled ? 'true' : 'false');
  }

  void toggleLiquidGlass() {
    setLiquidGlass(!state.liquidGlassEnabled);
  }

  /// Applies server-side preferences from `GET /me` and persists them locally.
  void applyServerPreferences({String? theme, String? accentHex}) {
    var changed = false;
    var nextMode = state.mode;
    Color? nextAccent = state.customAccent;
    var clearAccent = false;

    final parsedMode = _parseThemeMode(theme);
    if (parsedMode != null) {
      nextMode = parsedMode;
      _persistWrite(_modeKey, _modeToStorage(parsedMode));
      changed = true;
    }

    if (accentHex != null && accentHex.trim().isNotEmpty) {
      final parsedAccent = _parseHexColor(accentHex);
      if (parsedAccent == null) {
        final normalized = accentHex.trim().replaceFirst('#', '').toUpperCase();
        if (normalized == 'FFFFFF' || normalized == '18181B') {
          clearAccent = true;
          nextAccent = null;
          _persistDelete(_accentKey);
          changed = true;
        }
      } else {
        nextAccent = parsedAccent;
        _persistWrite(_accentKey, _colorToHex(parsedAccent));
        changed = true;
      }
    }

    if (changed) {
      _userMutated = true;
      state = state.copyWith(
        mode: nextMode,
        customAccent: nextAccent,
        clearAccent: clearAccent,
      );
    }
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeState>(ThemeController.new);
