import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_button.dart';

/// Slide 5 — "Enable Notifications" ("Stay in the Loop").
class NotificationsSlide extends StatelessWidget {
  const NotificationsSlide({
    super.key,
    required this.onAllow,
    required this.onMaybeLater,
    this.isRequesting = false,
  });

  final VoidCallback onAllow;
  final VoidCallback onMaybeLater;
  final bool isRequesting;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(
              color: palette.outlineVariant.withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: palette.primary.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 170,
                height: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.primaryFixed.withValues(alpha: 0.45),
                      ),
                    ),
                    Container(
                      width: 126,
                      height: 126,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.tertiaryFixed.withValues(alpha: 0.55),
                      ),
                    ),
                    Transform.rotate(
                      angle: 0.18,
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: palette.accentBlendGradient,
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withValues(alpha: 0.32),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.notifications_rounded,
                          color: palette.onPrimary,
                          size: 54,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: palette.tertiary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: palette.tertiary.withValues(alpha: 0.35),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.chat_rounded,
                          color: palette.onTertiary,
                          size: 20,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 18,
                      left: 10,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: palette.primaryContainer,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withValues(alpha: 0.28),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: palette.onPrimaryFixed,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Stay in the Loop',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                'Never miss a beat! Enable notifications to see new messages and updates from your friends instantly.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.onSurfaceVariant,
                      height: 1.48,
                    ),
              ),
              const SizedBox(height: 26),
              AppButton(
                label: 'Allow Notifications',
                isLoading: isRequesting,
                onPressed: isRequesting ? null : onAllow,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onMaybeLater,
                child: Text(
                  'Maybe Later',
                  style: TextStyle(
                    color: palette.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 15,
                      color: palette.tertiary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'You can change this in settings anytime.',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: palette.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
