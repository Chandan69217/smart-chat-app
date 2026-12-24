import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/candy_accent.dart';
import '../../../app/theme/theme_provider.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_button.dart';

/// Slide 4 — "Personalize Your Space" ("Make it Yours").
/// Selecting a color chip immediately applies that Candy accent theme
/// across the entire application.
class PersonalizeSlide extends ConsumerWidget {
  const PersonalizeSlide({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final selectedAccent = ref.watch(candyAccentProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.04,
                child: Container(
                  width: 215,
                  height: 295,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(36),
                    border: Border.all(
                      color: palette.outlineVariant.withValues(alpha: 0.45),
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: 0.22),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      AppAssets.personalizeHero,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: palette.tertiaryFixed,
                        child: Icon(
                          Icons.palette_rounded,
                          size: 80,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 18,
                right: -20,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.secondaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: palette.secondary.withValues(alpha: 0.22),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Icon(Icons.palette_rounded, color: palette.secondary),
                ),
              ),
              Positioned(
                bottom: 24,
                left: -20,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.tertiaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: palette.tertiary.withValues(alpha: 0.22),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.image_rounded,
                    color: palette.onTertiaryFixed,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 34,
                  ),
              children: [
                const TextSpan(text: 'Make it '),
                TextSpan(
                  text: 'Yours',
                  style: TextStyle(
                    color: palette.primary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Pick your favorite color below — it instantly themes the entire Candy app in both light and dark modes.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.onSurfaceVariant,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: CandyAccent.values.map((accent) {
              final swatch = palette.isDark
                  ? accent.primaryDark
                  : accent.primaryLight;
              final chipBg = palette.isDark
                  ? accent.primaryFixedDark
                  : accent.primaryFixedLight;
              final selected = selectedAccent == accent;

              return _AccentChip(
                label: accent.label,
                dotColor: swatch,
                bgColor: chipBg,
                selected: selected,
                onTap: () =>
                    ref.read(candyAccentProvider.notifier).setAccent(accent),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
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

class _AccentChip extends StatelessWidget {
  const _AccentChip({
    required this.label,
    required this.dotColor,
    required this.bgColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final Color bgColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? dotColor : dotColor.withValues(alpha: 0.25),
            width: selected ? 2.2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: dotColor.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: palette.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Icon(Icons.check_circle_rounded, size: 16, color: dotColor),
            ],
          ],
        ),
      ),
    );
  }
}
