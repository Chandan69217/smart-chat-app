import 'package:flutter/material.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';

/// Slide 3 — "Privacy & Security" ("Secure & Private").
class PrivacySlide extends StatelessWidget {
  const PrivacySlide({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(flex: 2),
          SizedBox(
            width: 268,
            height: 268,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(36),
              child: Image.asset(
                AppAssets.privacyHero,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  decoration: BoxDecoration(
                    color: palette.secondaryContainer,
                    borderRadius: BorderRadius.circular(36),
                  ),
                  child: Icon(
                    Icons.lock_rounded,
                    size: 96,
                    color: palette.secondary,
                  ),
                ),
              ),
            ),
          ),
          const Spacer(flex: 2),
          Text(
            'Secure & Private',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 34,
                ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Your conversations stay protected in transit over HTTPS/TLS. End-to-end encryption is planned for a future update.',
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
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => showAppSnackBar(
              context,
              'Messages and media are encrypted in transit over HTTPS/TLS.',
            ),
            child: Text(
              'Learn More',
              style: TextStyle(
                color: palette.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
