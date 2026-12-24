import 'package:flutter/material.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_button.dart';

/// Slide 1 — "Welcome to Candy" ("Connect with Joy").
class WelcomeSlide extends StatelessWidget {
  const WelcomeSlide({
    super.key,
    required this.onGetStarted,
    required this.onSignIn,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: palette.primaryGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: palette.primary.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.bubble_chart_rounded,
                  color: palette.onPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Candy',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
              ),
            ],
          ),
          const Spacer(flex: 2),
          Stack(
            clipBehavior: Clip.none,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(42),
                      border: Border.all(
                        color: palette.surfaceContainerLowest
                            .withValues(alpha: 0.9),
                        width: 6,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette.primary.withValues(alpha: 0.25),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: Image.asset(
                        AppAssets.welcomeHero,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: palette.primaryFixed,
                          child: Icon(
                            Icons.chat_bubble_rounded,
                            size: 96,
                            color: palette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -10,
                bottom: -14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: palette.secondaryShadow,
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: palette.secondary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: palette.onSecondary,
                          size: 14,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'New Connection!',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: palette.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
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
                const TextSpan(text: 'Connect with '),
                TextSpan(
                  text: 'Joy',
                  style: TextStyle(
                    color: palette.primary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Experience a brighter way to stay in touch. Express yourself with playful themes, interactive reactions, and vibrant communities.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.onSurfaceVariant,
                    height: 1.5,
                  ),
            ),
          ),
          const SizedBox(height: 28),
          AppButton(
            label: 'Get Started',
            trailingIcon: Icons.arrow_forward_rounded,
            onPressed: onGetStarted,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Already have an account? ',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.onSurfaceVariant,
                    ),
              ),
              GestureDetector(
                onTap: onSignIn,
                child: Text(
                  'Sign In',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
