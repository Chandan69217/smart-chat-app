import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_dimensions.dart';
import '../extensions/context_extensions.dart';

/// Frosted glassmorphism container matching Stitch's top app bars,
/// bottom navigation bars, and chat input bars.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.blurSigma = AppDimensions.glassBlur,
    this.opacity = 0.82,
    this.border,
    this.borderRadius,
    this.color,
    this.padding,
  });

  final Widget child;
  final double blurSigma;
  final double opacity;
  final BoxBorder? border;
  final BorderRadius? borderRadius;
  final Color? color;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tint = (color ?? palette.surface).withValues(alpha: opacity);

    final content = ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint,
            border: border,
            borderRadius: borderRadius,
          ),
          child: child,
        ),
      ),
    );

    return content;
  }
}
