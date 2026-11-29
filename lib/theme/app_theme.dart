import 'dart:ui' show FontFeature, lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Liquid-glass palette: a vivid aurora behind translucent, rim-lit surfaces.
@immutable
class GlassPalette extends ThemeExtension<GlassPalette> {
  const GlassPalette({
    required this.brightness,
    required this.base,
    required this.aurora,
    required this.auroraStrength,
    required this.glass,
    required this.glassStrong,
    required this.rimLight,
    required this.rimShade,
    required this.label,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.separator,
    required this.accent,
    required this.success,
    required this.warning,
    required this.danger,
    required this.shadow,
    required this.barTint,
    required this.brand,
  });

  final Brightness brightness;
  final Color base;
  final List<Color> aurora;
  final double auroraStrength;
  final Color glass;
  final Color glassStrong;
  final Color rimLight;
  final Color rimShade;
  final Color label;
  final Color secondaryLabel;
  final Color tertiaryLabel;
  final Color separator;
  final Color accent;
  final Color success;
  final Color warning;
  final Color danger;
  final Color shadow;
  final Color barTint;
  final List<Color> brand;

  bool get isDark => brightness == Brightness.dark;

  LinearGradient get brandGradient => LinearGradient(
    colors: brand,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const dark = GlassPalette(
    brightness: Brightness.dark,
    base: Color(0xFF04050B),
    aurora: [
      Color(0xFF6A4BFF),
      Color(0xFF1B74FF),
      Color(0xFF16C79A),
      Color(0xFFD9418F),
    ],
    auroraStrength: 0.62,
    glass: Color(0x17FFFFFF),
    glassStrong: Color(0x2BFFFFFF),
    rimLight: Color(0x66FFFFFF),
    rimShade: Color(0x0DFFFFFF),
    label: Color(0xFFF5F5F7),
    secondaryLabel: Color(0xA6EBEBF5),
    tertiaryLabel: Color(0x5CEBEBF5),
    separator: Color(0x24FFFFFF),
    accent: Color(0xFF3D9BFF),
    success: Color(0xFF32D74B),
    warning: Color(0xFFFFD60A),
    danger: Color(0xFFFF453A),
    shadow: Color(0x8C000000),
    barTint: Color(0x9904050B),
    brand: [Color(0xFF7B5CFF), Color(0xFF2F7BFF), Color(0xFF12C2A8)],
  );

  static const light = GlassPalette(
    brightness: Brightness.light,
    base: Color(0xFFEEF0F7),
    aurora: [
      Color(0xFFA996FF),
      Color(0xFF8DBBFF),
      Color(0xFF8FE6CF),
      Color(0xFFFFA9D0),
    ],
    auroraStrength: 0.75,
    glass: Color(0x8CFFFFFF),
    glassStrong: Color(0xCCFFFFFF),
    rimLight: Color(0xF2FFFFFF),
    rimShade: Color(0x40FFFFFF),
    label: Color(0xFF0B0B12),
    secondaryLabel: Color(0xA63C3C43),
    tertiaryLabel: Color(0x663C3C43),
    separator: Color(0x1F3C3C43),
    accent: Color(0xFF007AFF),
    success: Color(0xFF248A3D),
    warning: Color(0xFFC93400),
    danger: Color(0xFFD70015),
    shadow: Color(0x2E1A2050),
    barTint: Color(0xA6EEF0F7),
    brand: [Color(0xFF6A4DFF), Color(0xFF2F7BFF), Color(0xFF0FAE98)],
  );

  @override
  GlassPalette copyWith({Color? accent}) => GlassPalette(
    brightness: brightness,
    base: base,
    aurora: aurora,
    auroraStrength: auroraStrength,
    glass: glass,
    glassStrong: glassStrong,
    rimLight: rimLight,
    rimShade: rimShade,
    label: label,
    secondaryLabel: secondaryLabel,
    tertiaryLabel: tertiaryLabel,
    separator: separator,
    accent: accent ?? this.accent,
    success: success,
    warning: warning,
    danger: danger,
    shadow: shadow,
    barTint: barTint,
    brand: brand,
  );

  @override
  GlassPalette lerp(GlassPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> l(List<Color> a, List<Color> b) => [
      for (var i = 0; i < a.length; i++) c(a[i], b[i]),
    ];
    return GlassPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      base: c(base, other.base),
      aurora: l(aurora, other.aurora),
      auroraStrength: lerpDouble(auroraStrength, other.auroraStrength, t)!,
      glass: c(glass, other.glass),
      glassStrong: c(glassStrong, other.glassStrong),
      rimLight: c(rimLight, other.rimLight),
      rimShade: c(rimShade, other.rimShade),
      label: c(label, other.label),
      secondaryLabel: c(secondaryLabel, other.secondaryLabel),
      tertiaryLabel: c(tertiaryLabel, other.tertiaryLabel),
      separator: c(separator, other.separator),
      accent: c(accent, other.accent),
      success: c(success, other.success),
      warning: c(warning, other.warning),
      danger: c(danger, other.danger),
      shadow: c(shadow, other.shadow),
      barTint: c(barTint, other.barTint),
      brand: l(brand, other.brand),
    );
  }
}

extension PaletteContext on BuildContext {
  GlassPalette get palette =>
      Theme.of(this).extension<GlassPalette>() ?? GlassPalette.dark;
}

/// iOS-style type ramp (SF metrics approximated on the platform font).
class AppText {
  AppText._();

  static const String family = 'Roboto';
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const largeTitle = TextStyle(
    fontFamily: family,
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.12,
  );
  static const title1 = TextStyle(
    fontFamily: family,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.15,
  );
  static const title2 = TextStyle(
    fontFamily: family,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.2,
  );
  static const title3 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.2,
  );
  static const headline = TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.25,
  );
  static const body = TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.3,
    height: 1.3,
  );
  static const callout = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.2,
    height: 1.3,
  );
  static const subhead = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.15,
    height: 1.35,
  );
  static const footnote = TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.05,
    height: 1.35,
  );
  static const caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.3,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => _build(GlassPalette.dark);
  static ThemeData get lightTheme => _build(GlassPalette.light);

  static ThemeData _build(GlassPalette c) {
    final scheme = ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: c.brightness,
    ).copyWith(
      primary: c.accent,
      onPrimary: Colors.white,
      secondary: c.brand.last,
      surface: c.base,
      onSurface: c.label,
      error: c.danger,
    );
    const transitions = PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
      },
    );
    return ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      fontFamily: AppText.family,
      scaffoldBackgroundColor: c.base,
      canvasColor: c.base,
      extensions: [c],
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      pageTransitionsTheme: transitions,
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: c.brightness,
        primaryColor: c.accent,
      ),
      textTheme: TextTheme(
        displayLarge: AppText.largeTitle.copyWith(color: c.label),
        headlineMedium: AppText.title1.copyWith(color: c.label),
        titleLarge: AppText.title2.copyWith(color: c.label),
        titleMedium: AppText.headline.copyWith(color: c.label),
        bodyLarge: AppText.body.copyWith(color: c.label),
        bodyMedium: AppText.subhead.copyWith(color: c.label),
        bodySmall: AppText.footnote.copyWith(color: c.secondaryLabel),
        labelLarge: AppText.headline.copyWith(color: c.label),
      ),
      iconTheme: IconThemeData(color: c.label, size: 22),
      dividerTheme: DividerThemeData(color: c.separator, thickness: 0.5, space: 0.5),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.3),
        selectionHandleColor: c.accent,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: ShapeDecoration(
          color: c.isDark ? const Color(0xF0303036) : const Color(0xF0FFFFFF),
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(10)),
        ),
        textStyle: AppText.footnote.copyWith(color: c.label),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.glass,
        hintStyle: AppText.body.copyWith(color: c.tertiaryLabel),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
      ),
    );
  }
}
