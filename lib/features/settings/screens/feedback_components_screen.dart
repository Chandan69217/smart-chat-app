import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../onboarding/widgets/candy_ambient_background.dart';

/// Showcases the Candy Feedback UI components with dynamic light/dark
/// and accent color support.
class FeedbackComponentsScreen extends StatelessWidget {
  const FeedbackComponentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: palette.primary,
                      ),
                      onPressed: () => context.pop(),
                    ),
                    Text(
                      'Feedback UI (Candy)',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    const _SectionLabel('BANNERS & ALERTS'),
                    _FeedbackCard(
                      icon: Icons.check_circle_rounded,
                      color: palette.online,
                      bgColor: palette.online.withValues(alpha: 0.16),
                      title: 'Message Sent!',
                      body: 'Your reaction was delivered with a pop.',
                    ),
                    const SizedBox(height: 12),
                    _FeedbackCard(
                      icon: Icons.auto_awesome_rounded,
                      color: palette.tertiary,
                      bgColor: palette.tertiaryFixed,
                      title: 'New Reactions Available',
                      body:
                          'Express yourself with playful Candy stickers and pops.',
                    ),
                    const SizedBox(height: 12),
                    _FeedbackCard(
                      icon: Icons.warning_amber_rounded,
                      color: palette.away,
                      bgColor: palette.away.withValues(alpha: 0.16),
                      title: 'Connection Slow',
                      body: 'Messages will sync automatically when online.',
                    ),
                    const SizedBox(height: 12),
                    _FeedbackCard(
                      icon: Icons.error_outline_rounded,
                      color: palette.error,
                      bgColor: palette.errorContainer,
                      title: 'Upload Failed',
                      body:
                          'Image exceeds 25 MB. Tap to retry with compression.',
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel('BADGES & CHIPS'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _PillBadge('Online', palette.online),
                        _PillBadge('New ✨', palette.primary),
                        _PillBadge('Encrypted', palette.secondary),
                        _PillBadge('Beta', palette.tertiary),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const _SectionLabel('INTERACTIVE TOASTS'),
                    AppButton(
                      label: 'Show Success Toast',
                      onPressed: () =>
                          showAppSnackBar(context, 'Saved successfully! ✨'),
                    ),
                    const SizedBox(height: 12),
                    AppButton(
                      label: 'Show Error Toast',
                      foregroundColor: palette.onError,
                      gradient: LinearGradient(
                        colors: [
                          palette.error,
                          palette.error.withValues(alpha: 0.8),
                        ],
                      ),
                      onPressed: () => showAppSnackBar(
                        context,
                        'Could not send message. Please retry.',
                        isError: true,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 4),
      child: Text(
        text,
        style: TextStyle(
          color: palette.secondary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final Color bgColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: palette.isDark ? 0.16 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    color: palette.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
