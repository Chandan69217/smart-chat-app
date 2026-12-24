import 'package:flutter/material.dart';

/// Selectable Candy accent themes chosen during onboarding or in Settings.
enum CandyAccent {
  neonPink(
    label: 'Neon Pink',
    primaryLight: Color(0xFFE040A0),
    primaryGradientTopLight: Color(0xFFF06CB5),
    primaryContainerLight: Color(0xFFF080C0),
    primaryFixedLight: Color(0xFFFFD6EE),
    primaryFixedDimLight: Color(0xFFF0A0CC),
    onPrimaryFixedLight: Color(0xFF3D0028),
    secondaryLight: Color(0xFF7C52AA),
    secondaryContainerLight: Color(0xFFEEDCFF),
    tertiaryLight: Color(0xFF0096CC),
    tertiaryContainerLight: Color(0xFF40C0EE),
    tertiaryFixedLight: Color(0xFFC8EAFF),
    primaryDark: Color(0xFFFF6EC4),
    primaryGradientTopDark: Color(0xFFFF8ED2),
    primaryContainerDark: Color(0xFF7E1D58),
    primaryFixedDark: Color(0xFF56183D),
    secondaryDark: Color(0xFFB794F4),
    secondaryContainerDark: Color(0xFF3A2557),
    tertiaryDark: Color(0xFF4FD1FF),
    tertiaryContainerDark: Color(0xFF0E4A66),
    tertiaryFixedDark: Color(0xFF143C52),
  ),
  skyBreeze(
    label: 'Sky Breeze',
    primaryLight: Color(0xFF0096CC),
    primaryGradientTopLight: Color(0xFF3EC4F0),
    primaryContainerLight: Color(0xFF40C0EE),
    primaryFixedLight: Color(0xFFC8EAFF),
    primaryFixedDimLight: Color(0xFF80D0F0),
    onPrimaryFixedLight: Color(0xFF002438),
    secondaryLight: Color(0xFF5B63D3),
    secondaryContainerLight: Color(0xFFE2E6FF),
    tertiaryLight: Color(0xFFE040A0),
    tertiaryContainerLight: Color(0xFFF080C0),
    tertiaryFixedLight: Color(0xFFFFD6EE),
    primaryDark: Color(0xFF4FD1FF),
    primaryGradientTopDark: Color(0xFF7CE0FF),
    primaryContainerDark: Color(0xFF00557A),
    primaryFixedDark: Color(0xFF0C3A52),
    secondaryDark: Color(0xFF9EA6FF),
    secondaryContainerDark: Color(0xFF282E63),
    tertiaryDark: Color(0xFFFF72C6),
    tertiaryContainerDark: Color(0xFF6B1E4B),
    tertiaryFixedDark: Color(0xFF491734),
  ),
  magicViolet(
    label: 'Magic Violet',
    primaryLight: Color(0xFF7C52AA),
    primaryGradientTopLight: Color(0xFFA574DB),
    primaryContainerLight: Color(0xFFC8A8E8),
    primaryFixedLight: Color(0xFFEEDCFF),
    primaryFixedDimLight: Color(0xFFC8A8E8),
    onPrimaryFixedLight: Color(0xFF250B47),
    secondaryLight: Color(0xFFE040A0),
    secondaryContainerLight: Color(0xFFFFD6EE),
    tertiaryLight: Color(0xFF0096CC),
    tertiaryContainerLight: Color(0xFF40C0EE),
    tertiaryFixedLight: Color(0xFFC8EAFF),
    primaryDark: Color(0xFFC39CFF),
    primaryGradientTopDark: Color(0xFFD5B8FF),
    primaryContainerDark: Color(0xFF4E2D7A),
    primaryFixedDark: Color(0xFF39205B),
    secondaryDark: Color(0xFFFF72C6),
    secondaryContainerDark: Color(0xFF5D1D44),
    tertiaryDark: Color(0xFF4FD1FF),
    tertiaryContainerDark: Color(0xFF0E4A66),
    tertiaryFixedDark: Color(0xFF143C52),
  );

  const CandyAccent({
    required this.label,
    required this.primaryLight,
    required this.primaryGradientTopLight,
    required this.primaryContainerLight,
    required this.primaryFixedLight,
    required this.primaryFixedDimLight,
    required this.onPrimaryFixedLight,
    required this.secondaryLight,
    required this.secondaryContainerLight,
    required this.tertiaryLight,
    required this.tertiaryContainerLight,
    required this.tertiaryFixedLight,
    required this.primaryDark,
    required this.primaryGradientTopDark,
    required this.primaryContainerDark,
    required this.primaryFixedDark,
    required this.secondaryDark,
    required this.secondaryContainerDark,
    required this.tertiaryDark,
    required this.tertiaryContainerDark,
    required this.tertiaryFixedDark,
  });

  final String label;
  final Color primaryLight;
  final Color primaryGradientTopLight;
  final Color primaryContainerLight;
  final Color primaryFixedLight;
  final Color primaryFixedDimLight;
  final Color onPrimaryFixedLight;
  final Color secondaryLight;
  final Color secondaryContainerLight;
  final Color tertiaryLight;
  final Color tertiaryContainerLight;
  final Color tertiaryFixedLight;

  final Color primaryDark;
  final Color primaryGradientTopDark;
  final Color primaryContainerDark;
  final Color primaryFixedDark;
  final Color secondaryDark;
  final Color secondaryContainerDark;
  final Color tertiaryDark;
  final Color tertiaryContainerDark;
  final Color tertiaryFixedDark;
}
