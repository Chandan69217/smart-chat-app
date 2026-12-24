import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography hierarchy for the Candy design system (DM Sans)
/// tuned for both light and dark modes.
abstract final class AppTypography {
  static TextTheme buildTextTheme(AppColorPalette palette) {
    final seed = palette.isDark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;
    final base = GoogleFonts.dmSansTextTheme(seed);

    final headlineLg = TextStyle(
      fontFamily: base.headlineLarge?.fontFamily,
      fontSize: 30,
      fontWeight: FontWeight.w800,
      height: 1.2,
      letterSpacing: -0.6,
      color: palette.onSurface,
    );

    final headlineMd = TextStyle(
      fontFamily: base.headlineMedium?.fontFamily,
      fontSize: 22,
      fontWeight: FontWeight.w800,
      height: 28 / 22,
      letterSpacing: -0.22,
      color: palette.onSurface,
    );

    final bodyLg = TextStyle(
      fontFamily: base.bodyLarge?.fontFamily,
      fontSize: 17,
      fontWeight: FontWeight.w500,
      height: 24 / 17,
      letterSpacing: -0.17,
      color: palette.onSurface,
    );

    final bodyMd = TextStyle(
      fontFamily: base.bodyMedium?.fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 22 / 16,
      letterSpacing: 0,
      color: palette.onSurface,
    );

    final labelMd = TextStyle(
      fontFamily: base.labelMedium?.fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 20 / 14,
      letterSpacing: 0.1,
      color: palette.onSurface,
    );

    final labelSm = TextStyle(
      fontFamily: base.labelSmall?.fontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      height: 16 / 11,
      letterSpacing: 0.5,
      color: palette.onSurfaceVariant,
    );

    return base.copyWith(
      displaySmall: headlineLg.copyWith(
        fontSize: 36,
        height: 1.12,
        letterSpacing: -0.8,
      ),
      headlineLarge: headlineLg,
      headlineMedium: headlineMd,
      titleLarge: headlineMd,
      titleMedium: bodyLg.copyWith(fontWeight: FontWeight.w700),
      titleSmall: labelMd,
      bodyLarge: bodyLg,
      bodyMedium: bodyMd,
      bodySmall: labelMd.copyWith(
        color: palette.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      labelLarge: labelMd,
      labelMedium: labelMd,
      labelSmall: labelSm,
    );
  }
}
