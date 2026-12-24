/// Spacing, sizing, and border radius tokens for the Candy design system
/// extracted from the Google Stitch Modern Mobile Messenger specs.
abstract final class AppDimensions {
  // Base spacing unit (4px grid)
  static const double unit = 4;
  static const double xs = 4;
  static const double sm = 8;
  static const double stackSm = 12;
  static const double marginMain = 20;
  static const double stackMd = 24;
  static const double lg = 32;
  static const double xl = 40;

  // Chat layout
  static const double gutterBubbleSameSender = 6;
  static const double gutterBubbleNewSender = 12;
  static const double bubbleMaxWidthFactor = 0.76;
  static const double chatRowHeight = 76;

  // App bars & navigation
  static const double topBarHeight = 64;
  static const double bottomNavHeight = 76;

  // Avatar sizes
  static const double avatarSm = 40;
  static const double avatarMd = 48;
  static const double avatarLg = 56;
  static const double avatarXl = 96;
  static const double avatarSetup = 140;

  // Status indicators
  static const double statusDotSm = 10;
  static const double statusDotMd = 12;
  static const double statusDotLg = 18;

  // Border radii
  static const double radiusXs = 4;
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 18;
  static const double radiusXl = 24;
  static const double radius2xl = 32;
  static const double radiusHero = 42;
  static const double radiusFull = 9999;

  // Blur sigma for glassmorphism
  static const double glassBlur = 20;
}
