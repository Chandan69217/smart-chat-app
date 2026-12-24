import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../providers/settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CandyWallpaperPreset {
  const CandyWallpaperPreset(this.name, this.lightColors, this.darkColors);
  final String name;
  final List<Color> lightColors;
  final List<Color> darkColors;
}

const kCandyWallpapers = [
  CandyWallpaperPreset(
    'Candy Default',
    [Color(0xFFFFF9FC), Color(0xFFFEF0F8)],
    [Color(0xFF100B13), Color(0xFF1B1222)],
  ),
  CandyWallpaperPreset(
    'Pastel Sunset',
    [Color(0xFFFFF1EB), Color(0xFFFEE2F2)],
    [Color(0xFF211119), Color(0xFF1B1325)],
  ),
  CandyWallpaperPreset(
    'Mint Breeze',
    [Color(0xFFECFEFF), Color(0xFFECFDF5)],
    [Color(0xFF0B1C1E), Color(0xFF0E1B16)],
  ),
  CandyWallpaperPreset(
    'Lavender Mist',
    [Color(0xFFF3E8FF), Color(0xFFE0E7FF)],
    [Color(0xFF171127), Color(0xFF111528)],
  ),
];

class WallpaperSettingsScreen extends ConsumerWidget {
  const WallpaperSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final currentIndex = ref.watch(appSettingsProvider).wallpaperIndex;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Chat Wallpaper')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: kCandyWallpapers.length,
        itemBuilder: (context, index) {
          final preset = kCandyWallpapers[index];
          final colors =
              palette.isDark ? preset.darkColors : preset.lightColors;
          final selected = index == currentIndex;

          return GestureDetector(
            onTap: () => ref
                .read(appSettingsProvider.notifier)
                .update((s) => s.copyWith(wallpaperIndex: index)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
                border: Border.all(
                  color: selected
                      ? palette.primary
                      : palette.outlineVariant.withValues(alpha: 0.4),
                  width: selected ? 3 : 1,
                ),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 84,
                      height: 22,
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      width: 96,
                      height: 22,
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          preset.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          color: palette.primary,
                          size: 20,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
