import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';

/// Soft pastel / velvet dark mesh background adapting dynamically to
/// the active theme brightness and selected CandyAccent.
class CandyAmbientBackground extends StatelessWidget {
  const CandyAmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final blobAlpha = palette.isDark ? 0.22 : 0.65;

    return DecoratedBox(
      decoration: BoxDecoration(color: palette.background),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            left: -80,
            child: _GlowBlob(
              color: palette.primaryFixed.withValues(alpha: blobAlpha),
              size: 280,
            ),
          ),
          Positioned(
            top: -40,
            right: -60,
            child: _GlowBlob(
              color: palette.tertiaryFixed.withValues(alpha: blobAlpha),
              size: 240,
            ),
          ),
          Positioned(
            bottom: -70,
            right: -60,
            child: _GlowBlob(
              color: palette.secondaryContainer.withValues(alpha: blobAlpha),
              size: 260,
            ),
          ),
          Positioned(
            bottom: 120,
            left: -70,
            child: _GlowBlob(
              color: palette.tertiaryFixed.withValues(alpha: blobAlpha * 0.6),
              size: 180,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
