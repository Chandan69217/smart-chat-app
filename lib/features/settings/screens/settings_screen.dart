import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/candy_accent.dart';
import '../../../app/theme/theme_provider.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/settings_tile.dart';
import '../widgets/shared_media_grid.dart';

/// Complete Settings & Profile hub linking every real sub-screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.system => 'System default',
        ThemeMode.light => 'Light theme',
        ThemeMode.dark => 'Dark theme',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final profile = ref.watch(currentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final accent = ref.watch(candyAccentProvider);
    final blockedCount = ref.watch(blockedContactsProvider).length;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.only(
              top: topInset + AppDimensions.topBarHeight,
              bottom: 116,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfileHeader(
                  profile: profile,
                  onMessage: () => context.push('/settings/profile'),
                  onCall: () => showAppSnackBar(
                    context,
                    'Phone: ${profile.phone}',
                  ),
                  onVideo: () => context.push('/settings/profile'),
                ),
                const SizedBox(height: 16),
                SharedMediaGrid(
                  onViewAll: () => context.push('/shared-content'),
                ),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.marginMain,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appearance',
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: palette.primaryFixed,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  palette.primaryShadow.withValues(alpha: 0.08),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.brightness_6_rounded,
                                    color: palette.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Theme Mode',
                                    style: context.textTheme.bodyMedium?.copyWith(
                                      color: palette.onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    _themeModeLabel(themeMode),
                                    style: context.textTheme.labelSmall?.copyWith(
                                      color: palette.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  for (final mode in const [
                                    (ThemeMode.system, 'System'),
                                    (ThemeMode.light, 'Light'),
                                    (ThemeMode.dark, 'Dark'),
                                  ])
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: mode.$1 == ThemeMode.dark
                                              ? 0
                                              : 6,
                                        ),
                                        child: _SegmentedOption(
                                          label: mode.$2,
                                          selected: themeMode == mode.$1,
                                          onTap: () => ref
                                              .read(themeModeProvider.notifier)
                                              .setMode(mode.$1),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Icon(
                                    Icons.palette_outlined,
                                    color: palette.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Accent Color',
                                    style: context.textTheme.bodyMedium?.copyWith(
                                      color: palette.onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    accent.label,
                                    style: context.textTheme.labelSmall?.copyWith(
                                      color: palette.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: CandyAccent.values.map((option) {
                                  final selected = option == accent;
                                  final swatch = palette.isDark
                                      ? option.primaryDark
                                      : option.primaryLight;
                                  return GestureDetector(
                                    onTap: () => ref
                                        .read(candyAccentProvider.notifier)
                                        .setAccent(option),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? swatch.withValues(alpha: 0.16)
                                            : palette.surfaceContainer,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: selected
                                              ? swatch
                                              : palette.outlineVariant
                                                  .withValues(alpha: 0.5),
                                          width: selected ? 2 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 11,
                                            height: 11,
                                            decoration: BoxDecoration(
                                              color: swatch,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 7),
                                          Text(
                                            option.label,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: palette.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Account Settings',
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: palette.primaryFixed,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  palette.primaryShadow.withValues(alpha: 0.08),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Column(
                            children: [
                              SettingsTile(
                                icon: Icons.person_outline_rounded,
                                iconBackground: palette.primaryFixed,
                                iconColor: palette.primary,
                                title: 'Edit Profile',
                                subtitle: 'Display name, about & phone',
                                onTap: () => context.push('/settings/profile'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.lock_outline_rounded,
                                iconBackground: palette.secondaryFixed,
                                iconColor: palette.secondary,
                                title: 'Privacy',
                                subtitle: blockedCount > 0
                                    ? 'Last seen, receipts · $blockedCount blocked'
                                    : 'Last seen, read receipts, blocked',
                                onTap: () => context.push('/settings/privacy'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.notifications_outlined,
                                iconBackground: palette.primaryFixed,
                                iconColor: palette.primary,
                                title: 'Notifications',
                                subtitle: 'Sound, vibration & previews',
                                onTap: () =>
                                    context.push('/settings/notifications'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.storage_rounded,
                                iconBackground: palette.tertiaryFixed,
                                iconColor: palette.tertiary,
                                title: 'Storage & Data',
                                subtitle: 'Cache usage & auto-download',
                                onTap: () => context.push('/settings/storage'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.verified_user_outlined,
                                iconBackground: palette.secondaryFixed,
                                iconColor: palette.secondary,
                                title: 'Security',
                                subtitle: 'Two-step verification, app lock',
                                onTap: () => context.push('/settings/security'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.devices_rounded,
                                iconBackground: palette.tertiaryFixed,
                                iconColor: palette.tertiary,
                                title: 'Linked Devices',
                                subtitle: 'Web, desktop & tablet sessions',
                                onTap: () =>
                                    context.push('/settings/linked-devices'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.qr_code_rounded,
                                iconBackground: palette.primaryFixed,
                                iconColor: palette.primary,
                                title: 'My QR Code',
                                subtitle: 'Share your Candy profile link',
                                onTap: () => context.push('/settings/qr'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.wallpaper_rounded,
                                iconBackground: palette.secondaryFixed,
                                iconColor: palette.secondary,
                                title: 'Chat Wallpaper',
                                subtitle: 'Customize thread gradients',
                                onTap: () =>
                                    context.push('/settings/wallpaper'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.star_outline_rounded,
                                iconBackground: palette.primaryFixed,
                                iconColor: palette.away,
                                title: 'Starred Messages',
                                subtitle: 'Saved messages across all chats',
                                onTap: () => context.push('/starred'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.campaign_outlined,
                                iconBackground: palette.tertiaryFixed,
                                iconColor: palette.tertiary,
                                title: 'Broadcast Lists',
                                subtitle: 'Send announcements to many contacts',
                                onTap: () => context.push('/broadcast'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.auto_awesome_outlined,
                                iconBackground: palette.primaryFixed
                                    .withValues(alpha: 0.75),
                                iconColor: palette.primary,
                                title: 'Feedback Components',
                                subtitle: 'Toasts, banners & badges',
                                onTap: () => context.push('/feedback'),
                              ),
                              Divider(
                                indent: 70,
                                color: palette.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                              SettingsTile(
                                icon: Icons.description_outlined,
                                iconBackground: palette.secondaryFixed,
                                iconColor: palette.secondary,
                                title: 'Terms & Privacy Policy',
                                subtitle: 'Legal terms, permissions & data',
                                onTap: () => context.push('/terms'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Material(
                        color: palette.errorContainer.withValues(alpha: 0.7),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusFull),
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusFull),
                          onTap: () {
                            ref.read(authApiProvider).signOut();
                            context.go('/login');
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.logout_rounded,
                                  color: palette.error,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Sign Out',
                                  style: context.textTheme.labelLarge?.copyWith(
                                    color: palette.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.85,
              color: palette.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(
                  color: palette.primary.withValues(alpha: 0.12),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: topInset),
                child: SizedBox(
                  height: AppDimensions.topBarHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Text(
                        'Settings',
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: palette.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'My QR Code',
                        icon: Icon(
                          Icons.qr_code_rounded,
                          color: palette.primary,
                        ),
                        onPressed: () => context.push('/settings/qr'),
                      ),
                      IconButton(
                        tooltip: 'Replay onboarding',
                        icon: Icon(
                          Icons.slideshow_rounded,
                          color: palette.primary,
                        ),
                        onPressed: () => context.go('/onboarding'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedOption extends StatelessWidget {
  const _SegmentedOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.primary : palette.surfaceContainer,
      borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? palette.onPrimary : palette.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
