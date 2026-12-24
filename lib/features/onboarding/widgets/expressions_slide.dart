import 'package:flutter/material.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_button.dart';

/// Slide 2 — "Instant Expressions".
class ExpressionsSlide extends StatelessWidget {
  const ExpressionsSlide({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(flex: 2),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 268,
                height: 268,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primary.withValues(alpha: 0.25),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(36),
                  child: Image.asset(
                    AppAssets.expressionsHero,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: palette.primaryFixed,
                      child: Icon(
                        Icons.sentiment_very_satisfied_rounded,
                        size: 96,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -12,
                right: -12,
                child: Transform.rotate(
                  angle: 0.18,
                  child: _FloatingPill(
                    color: palette.secondary,
                    fgColor: palette.onSecondary,
                    icon: Icons.favorite_rounded,
                    label: 'Love!',
                  ),
                ),
              ),
              Positioned(
                bottom: -14,
                left: -8,
                child: Transform.rotate(
                  angle: -0.1,
                  child: _FloatingPill(
                    color: palette.tertiary,
                    fgColor: palette.onTertiary,
                    icon: Icons.mood_rounded,
                    label: 'Sweet!',
                  ),
                ),
              ),
            ],
          ),
          const Spacer(flex: 2),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 34,
                  ),
              children: [
                const TextSpan(text: 'Instant '),
                TextSpan(
                  text: 'Expressions',
                  style: TextStyle(color: palette.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'React in a heartbeat! Swipe up on any message to reveal a world of playful stickers and vibrant reactions that bring your chats to life.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.onSurfaceVariant,
                    height: 1.5,
                  ),
            ),
          ),
          const SizedBox(height: 28),
          AppButton(
            label: 'Continue',
            trailingIcon: Icons.arrow_forward_rounded,
            onPressed: onNext,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({
    required this.color,
    required this.fgColor,
    required this.icon,
    required this.label,
  });

  final Color color;
  final Color fgColor;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fgColor, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
