import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/candy_accent.dart';
import '../../../app/theme/theme_provider.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../widgets/settings_tile.dart';

/// Clean, categorized Candy Settings hub with actual section titles:
/// Account card · Appearance · Account & Privacy · Chats & Alerts · Help & Legal.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.system => 'System default',
        ThemeMode.light => 'Light theme',
        ThemeMode.dark => 'Dark theme',
      };

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You can sign back in anytime using your phone number.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Sign out',
              style: TextStyle(
                color: palette.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ref.read(authApiProvider).signOut();
      context.go('/login');
    }
  }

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
          ListView(
            padding: EdgeInsets.fromLTRB(
              AppDimensions.marginMain,
              topInset + AppDimensions.topBarHeight + 14,
              AppDimensions.marginMain,
              36 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              // Compact account card -> opens Edit Profile
              _SettingsCard(
                children: [
                  InkWell(
                    onTap: () => context.push('/settings/profile'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          AppAvatar(
                            assetPath: profile.avatarPath,
                            initials: profile.name.isNotEmpty
                                ? profile.name[0].toUpperCase()
                                : '?',
                            size: 56,
                            status: profile.status,
                            borderColor: palette.primary.withValues(alpha: 0.4),
                            borderWidth: 2,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.name.isNotEmpty
                                      ? profile.name
                                      : 'Candy User',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      context.textTheme.titleMedium?.copyWith(
                                    color: palette.onSurface,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  profile.bio.isNotEmpty
                                      ? profile.bio
                                      : profile.phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: palette.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'My QR Code',
                            icon: Icon(
                              Icons.qr_code_rounded,
                              color: palette.primary,
                            ),
                            onPressed: () => context.push('/settings/qr'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Appearance section
              const _SectionHeader(title: 'APPEARANCE'),
              _SettingsCard(
                children: [
                  Padding(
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
                                    right: mode.$1 == ThemeMode.dark ? 0 : 6,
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
                        const SizedBox(height: 16),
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
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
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
                                duration: const Duration(milliseconds: 180),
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
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.wallpaper_rounded,
                    iconBackground: palette.secondaryFixed,
                    iconColor: palette.secondary,
                    title: 'Chat Wallpaper',
                    subtitle: 'Customize chat background gradients',
                    onTap: () => context.push('/settings/wallpaper'),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Account & Privacy section
              const _SectionHeader(title: 'ACCOUNT & PRIVACY'),
              _SettingsCard(
                children: [
                  SettingsTile(
                    icon: Icons.lock_outline_rounded,
                    iconBackground: palette.secondaryFixed,
                    iconColor: palette.secondary,
                    title: 'Privacy',
                    subtitle: blockedCount > 0
                        ? 'Last seen, receipts · $blockedCount blocked'
                        : 'Last seen, read receipts & blocked contacts',
                    onTap: () => context.push('/settings/privacy'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.verified_user_outlined,
                    iconBackground: palette.primaryFixed,
                    iconColor: palette.primary,
                    title: 'Security',
                    subtitle: 'Two-step verification & app lock',
                    onTap: () => context.push('/settings/security'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.devices_rounded,
                    iconBackground: palette.tertiaryFixed,
                    iconColor: palette.tertiary,
                    title: 'Linked Devices',
                    subtitle: 'Manage active web & desktop sessions',
                    onTap: () => context.push('/settings/linked-devices'),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Chats & Alerts section
              const _SectionHeader(title: 'CHATS & NOTIFICATIONS'),
              _SettingsCard(
                children: [
                  SettingsTile(
                    icon: Icons.notifications_outlined,
                    iconBackground: palette.primaryFixed,
                    iconColor: palette.primary,
                    title: 'Notifications',
                    subtitle: 'Message tones, vibration & previews',
                    onTap: () => context.push('/settings/notifications'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.storage_rounded,
                    iconBackground: palette.tertiaryFixed,
                    iconColor: palette.tertiary,
                    title: 'Storage & Data',
                    subtitle: 'Cache usage & auto-download rules',
                    onTap: () => context.push('/settings/storage'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.star_outline_rounded,
                    iconBackground: palette.primaryFixed,
                    iconColor: palette.away,
                    title: 'Starred Messages',
                    subtitle: 'Saved messages across all chats',
                    onTap: () => context.push('/starred'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.campaign_outlined,
                    iconBackground: palette.secondaryFixed,
                    iconColor: palette.secondary,
                    title: 'Broadcast Lists',
                    subtitle: 'Message multiple contacts at once',
                    onTap: () => context.push('/broadcast'),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Help & Legal section
              const _SectionHeader(title: 'HELP & LEGAL'),
              _SettingsCard(
                children: [
                  SettingsTile(
                    icon: Icons.description_outlined,
                    iconBackground: palette.secondaryFixed,
                    iconColor: palette.secondary,
                    title: 'Terms & Privacy Policy',
                    subtitle: 'Terms of service, permissions & data use',
                    onTap: () => context.push('/terms'),
                  ),
                  const _TileDivider(),
                  SettingsTile(
                    icon: Icons.slideshow_rounded,
                    iconBackground: palette.primaryFixed,
                    iconColor: palette.primary,
                    title: 'App Tour',
                    subtitle: 'Replay Candy welcome slides',
                    onTap: () => context.go('/onboarding'),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Sign Out
              Material(
                color: palette.errorContainer.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  onTap: () => _confirmSignOut(context, ref),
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
          // Frosted Glass TopAppBar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.88,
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
                      IconButton(
                        tooltip: 'Back',
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: palette.primary,
                        ),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/chats');
                          }
                        },
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Settings',
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: palette.primary,
                          fontWeight: FontWeight.w800,
                        ),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 8),
      child: Text(
        title,
        style: context.textTheme.labelSmall?.copyWith(
          color: palette.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: palette.primaryFixed,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.primaryShadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(children: children),
      ),
    );
  }
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 70,
      color: context.palette.outlineVariant.withValues(alpha: 0.35),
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
