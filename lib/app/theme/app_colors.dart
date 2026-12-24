import 'package:flutter/material.dart';

import 'candy_accent.dart';

/// Semantic color tokens for the Candy design system, supporting both
/// light and dark themes parameterized by [CandyAccent].
@immutable
class AppColorPalette extends ThemeExtension<AppColorPalette> {
  const AppColorPalette({
    required this.isDark,
    required this.primary,
    required this.primaryGradientTop,
    required this.primaryContainer,
    required this.primaryFixed,
    required this.primaryFixedDim,
    required this.onPrimary,
    required this.onPrimaryFixed,
    required this.secondary,
    required this.secondaryContainer,
    required this.secondaryFixed,
    required this.onSecondary,
    required this.onSecondaryFixed,
    required this.tertiary,
    required this.tertiaryContainer,
    required this.tertiaryFixed,
    required this.onTertiary,
    required this.onTertiaryFixed,
    required this.background,
    required this.chatCanvas,
    required this.surface,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.error,
    required this.errorContainer,
    required this.onError,
    required this.online,
    required this.away,
    required this.busy,
    required this.offline,
    required this.outgoingBubble,
    required this.onOutgoingBubble,
    required this.incomingBubble,
    required this.onIncomingBubble,
    required this.incomingBubbleBorder,
    required this.primaryShadow,
    required this.secondaryShadow,
  });

  final bool isDark;
  final Color primary;
  final Color primaryGradientTop;
  final Color primaryContainer;
  final Color primaryFixed;
  final Color primaryFixedDim;
  final Color onPrimary;
  final Color onPrimaryFixed;
  final Color secondary;
  final Color secondaryContainer;
  final Color secondaryFixed;
  final Color onSecondary;
  final Color onSecondaryFixed;
  final Color tertiary;
  final Color tertiaryContainer;
  final Color tertiaryFixed;
  final Color onTertiary;
  final Color onTertiaryFixed;
  final Color background;
  final Color chatCanvas;
  final Color surface;
  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color error;
  final Color errorContainer;
  final Color onError;
  final Color online;
  final Color away;
  final Color busy;
  final Color offline;
  final Color outgoingBubble;
  final Color onOutgoingBubble;
  final Color incomingBubble;
  final Color onIncomingBubble;
  final Color incomingBubbleBorder;
  final Color primaryShadow;
  final Color secondaryShadow;

  factory AppColorPalette.light(CandyAccent accent) {
    return AppColorPalette(
      isDark: false,
      primary: accent.primaryLight,
      primaryGradientTop: accent.primaryGradientTopLight,
      primaryContainer: accent.primaryContainerLight,
      primaryFixed: accent.primaryFixedLight,
      primaryFixedDim: accent.primaryFixedDimLight,
      onPrimary: const Color(0xFFFFFFFF),
      onPrimaryFixed: accent.onPrimaryFixedLight,
      secondary: accent.secondaryLight,
      secondaryContainer: accent.secondaryContainerLight,
      secondaryFixed: accent.secondaryContainerLight,
      onSecondary: const Color(0xFFFFFFFF),
      onSecondaryFixed: const Color(0xFF1A1030),
      tertiary: accent.tertiaryLight,
      tertiaryContainer: accent.tertiaryContainerLight,
      tertiaryFixed: accent.tertiaryFixedLight,
      onTertiary: const Color(0xFFFFFFFF),
      onTertiaryFixed: const Color(0xFF001A33),
      background: const Color(0xFFFEF7FF),
      chatCanvas: const Color(0xFFFFF9FC),
      surface: const Color(0xFFFEF7FF),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFFBF2FB),
      surfaceContainer: const Color(0xFFF8EEF8),
      surfaceContainerHigh: const Color(0xFFF2E8F2),
      surfaceContainerHighest: const Color(0xFFECE2EC),
      onSurface: const Color(0xFF2E1A28),
      onSurfaceVariant: const Color(0xFF604868),
      outline: const Color(0xFF907898),
      outlineVariant: const Color(0xFFDCC8E0),
      error: const Color(0xFFE53E3E),
      errorContainer: const Color(0xFFFFE8E8),
      onError: const Color(0xFFFFFFFF),
      online: const Color(0xFF22C55E),
      away: const Color(0xFFF59E0B),
      busy: const Color(0xFFE53E3E),
      offline: const Color(0xFFA89EB0),
      outgoingBubble: accent.primaryLight,
      onOutgoingBubble: const Color(0xFFFFFFFF),
      incomingBubble: const Color(0xFFFFFFFF),
      onIncomingBubble: const Color(0xFF2E1A28),
      incomingBubbleBorder: accent.primaryFixedLight,
      primaryShadow: accent.primaryLight.withValues(alpha: 0.25),
      secondaryShadow: accent.secondaryLight.withValues(alpha: 0.16),
    );
  }

  factory AppColorPalette.dark(CandyAccent accent) {
    return AppColorPalette(
      isDark: true,
      primary: accent.primaryDark,
      primaryGradientTop: accent.primaryGradientTopDark,
      primaryContainer: accent.primaryContainerDark,
      primaryFixed: accent.primaryFixedDark,
      primaryFixedDim: accent.primaryDark.withValues(alpha: 0.55),
      onPrimary: const Color(0xFF1A0D1C),
      onPrimaryFixed: const Color(0xFFFFEFF9),
      secondary: accent.secondaryDark,
      secondaryContainer: accent.secondaryContainerDark,
      secondaryFixed: accent.secondaryContainerDark,
      onSecondary: const Color(0xFF160E24),
      onSecondaryFixed: const Color(0xFFEDE2FF),
      tertiary: accent.tertiaryDark,
      tertiaryContainer: accent.tertiaryContainerDark,
      tertiaryFixed: accent.tertiaryFixedDark,
      onTertiary: const Color(0xFF061E2B),
      onTertiaryFixed: const Color(0xFFCDEEFF),
      background: const Color(0xFF130D16),
      chatCanvas: const Color(0xFF100B13),
      surface: const Color(0xFF17101B),
      surfaceContainerLowest: const Color(0xFF1F1624),
      surfaceContainerLow: const Color(0xFF241A2A),
      surfaceContainer: const Color(0xFF2A1F31),
      surfaceContainerHigh: const Color(0xFF33263B),
      surfaceContainerHighest: const Color(0xFF3E2F47),
      onSurface: const Color(0xFFF6ECF8),
      onSurfaceVariant: const Color(0xFFC3B0CB),
      outline: const Color(0xFF8B7794),
      outlineVariant: const Color(0xFF473752),
      error: const Color(0xFFFF6B6B),
      errorContainer: const Color(0xFF4D1C22),
      onError: const Color(0xFF2B080A),
      online: const Color(0xFF4ADE80),
      away: const Color(0xFFFBBF24),
      busy: const Color(0xFFFF6B6B),
      offline: const Color(0xFF7D7085),
      outgoingBubble: accent.primaryDark,
      onOutgoingBubble: const Color(0xFF1A0D1C),
      incomingBubble: const Color(0xFF231929),
      onIncomingBubble: const Color(0xFFF6ECF8),
      incomingBubbleBorder: accent.primaryFixedDark,
      primaryShadow: accent.primaryDark.withValues(alpha: 0.28),
      secondaryShadow: Colors.black.withValues(alpha: 0.42),
    );
  }

  static final AppColorPalette defaultLight =
      AppColorPalette.light(CandyAccent.neonPink);

  LinearGradient get primaryGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [primaryGradientTop, primary],
      );

  LinearGradient get accentBlendGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary, secondary],
      );

  @override
  AppColorPalette copyWith({
    bool? isDark,
    Color? primary,
    Color? primaryGradientTop,
    Color? primaryContainer,
    Color? primaryFixed,
    Color? primaryFixedDim,
    Color? onPrimary,
    Color? onPrimaryFixed,
    Color? secondary,
    Color? secondaryContainer,
    Color? secondaryFixed,
    Color? onSecondary,
    Color? onSecondaryFixed,
    Color? tertiary,
    Color? tertiaryContainer,
    Color? tertiaryFixed,
    Color? onTertiary,
    Color? onTertiaryFixed,
    Color? background,
    Color? chatCanvas,
    Color? surface,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? outline,
    Color? outlineVariant,
    Color? error,
    Color? errorContainer,
    Color? onError,
    Color? online,
    Color? away,
    Color? busy,
    Color? offline,
    Color? outgoingBubble,
    Color? onOutgoingBubble,
    Color? incomingBubble,
    Color? onIncomingBubble,
    Color? incomingBubbleBorder,
    Color? primaryShadow,
    Color? secondaryShadow,
  }) {
    return AppColorPalette(
      isDark: isDark ?? this.isDark,
      primary: primary ?? this.primary,
      primaryGradientTop: primaryGradientTop ?? this.primaryGradientTop,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      primaryFixed: primaryFixed ?? this.primaryFixed,
      primaryFixedDim: primaryFixedDim ?? this.primaryFixedDim,
      onPrimary: onPrimary ?? this.onPrimary,
      onPrimaryFixed: onPrimaryFixed ?? this.onPrimaryFixed,
      secondary: secondary ?? this.secondary,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      secondaryFixed: secondaryFixed ?? this.secondaryFixed,
      onSecondary: onSecondary ?? this.onSecondary,
      onSecondaryFixed: onSecondaryFixed ?? this.onSecondaryFixed,
      tertiary: tertiary ?? this.tertiary,
      tertiaryContainer: tertiaryContainer ?? this.tertiaryContainer,
      tertiaryFixed: tertiaryFixed ?? this.tertiaryFixed,
      onTertiary: onTertiary ?? this.onTertiary,
      onTertiaryFixed: onTertiaryFixed ?? this.onTertiaryFixed,
      background: background ?? this.background,
      chatCanvas: chatCanvas ?? this.chatCanvas,
      surface: surface ?? this.surface,
      surfaceContainerLowest:
          surfaceContainerLowest ?? this.surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      surfaceContainerHighest:
          surfaceContainerHighest ?? this.surfaceContainerHighest,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      outline: outline ?? this.outline,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      onError: onError ?? this.onError,
      online: online ?? this.online,
      away: away ?? this.away,
      busy: busy ?? this.busy,
      offline: offline ?? this.offline,
      outgoingBubble: outgoingBubble ?? this.outgoingBubble,
      onOutgoingBubble: onOutgoingBubble ?? this.onOutgoingBubble,
      incomingBubble: incomingBubble ?? this.incomingBubble,
      onIncomingBubble: onIncomingBubble ?? this.onIncomingBubble,
      incomingBubbleBorder: incomingBubbleBorder ?? this.incomingBubbleBorder,
      primaryShadow: primaryShadow ?? this.primaryShadow,
      secondaryShadow: secondaryShadow ?? this.secondaryShadow,
    );
  }

  @override
  AppColorPalette lerp(ThemeExtension<AppColorPalette>? other, double t) {
    if (other is! AppColorPalette) return this;
    return AppColorPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryGradientTop:
          Color.lerp(primaryGradientTop, other.primaryGradientTop, t)!,
      primaryContainer:
          Color.lerp(primaryContainer, other.primaryContainer, t)!,
      primaryFixed: Color.lerp(primaryFixed, other.primaryFixed, t)!,
      primaryFixedDim: Color.lerp(primaryFixedDim, other.primaryFixedDim, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      onPrimaryFixed: Color.lerp(onPrimaryFixed, other.onPrimaryFixed, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryContainer:
          Color.lerp(secondaryContainer, other.secondaryContainer, t)!,
      secondaryFixed: Color.lerp(secondaryFixed, other.secondaryFixed, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      onSecondaryFixed:
          Color.lerp(onSecondaryFixed, other.onSecondaryFixed, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      tertiaryContainer:
          Color.lerp(tertiaryContainer, other.tertiaryContainer, t)!,
      tertiaryFixed: Color.lerp(tertiaryFixed, other.tertiaryFixed, t)!,
      onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
      onTertiaryFixed: Color.lerp(onTertiaryFixed, other.onTertiaryFixed, t)!,
      background: Color.lerp(background, other.background, t)!,
      chatCanvas: Color.lerp(chatCanvas, other.chatCanvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceContainerLowest:
          Color.lerp(surfaceContainerLowest, other.surfaceContainerLowest, t)!,
      surfaceContainerLow:
          Color.lerp(surfaceContainerLow, other.surfaceContainerLow, t)!,
      surfaceContainer:
          Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh:
          Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      surfaceContainerHighest: Color.lerp(
          surfaceContainerHighest, other.surfaceContainerHighest, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceVariant:
          Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      online: Color.lerp(online, other.online, t)!,
      away: Color.lerp(away, other.away, t)!,
      busy: Color.lerp(busy, other.busy, t)!,
      offline: Color.lerp(offline, other.offline, t)!,
      outgoingBubble: Color.lerp(outgoingBubble, other.outgoingBubble, t)!,
      onOutgoingBubble:
          Color.lerp(onOutgoingBubble, other.onOutgoingBubble, t)!,
      incomingBubble: Color.lerp(incomingBubble, other.incomingBubble, t)!,
      onIncomingBubble:
          Color.lerp(onIncomingBubble, other.onIncomingBubble, t)!,
      incomingBubbleBorder:
          Color.lerp(incomingBubbleBorder, other.incomingBubbleBorder, t)!,
      primaryShadow: Color.lerp(primaryShadow, other.primaryShadow, t)!,
      secondaryShadow: Color.lerp(secondaryShadow, other.secondaryShadow, t)!,
    );
  }
}
