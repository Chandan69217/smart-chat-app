import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/widgets/app_avatar.dart';
import '../../features/authentication/providers/auth_provider.dart';

/// Slide-out drawer opened from the TopAppBar menu button on Chats & Contacts.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final profile = ref.watch(currentUserProvider);

    return Drawer(
      backgroundColor: palette.surface,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppDimensions.marginMain),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                border: Border(
                  bottom: BorderSide(
                    color: palette.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppAvatar(
                    assetPath: profile.avatarPath,
                    size: 64,
                    status: profile.status,
                    borderColor: palette.surfaceContainerLowest,
                    borderWidth: 3,
                    showGlow: true,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    profile.name,
                    style: context.textTheme.headlineMedium?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    profile.phone,
                    style: context.textTheme.labelMedium?.copyWith(
                      color: palette.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _DrawerItem(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Chats',
              onTap: () {
                Navigator.pop(context);
                context.go('/chats');
              },
            ),
            _DrawerItem(
              icon: Icons.donut_large_outlined,
              label: 'Status',
              onTap: () {
                Navigator.pop(context);
                context.go('/status');
              },
            ),
            _DrawerItem(
              icon: Icons.call_outlined,
              label: 'Calls',
              onTap: () {
                Navigator.pop(context);
                context.go('/calls');
              },
            ),
            _DrawerItem(
              icon: Icons.group_outlined,
              label: 'Contacts',
              onTap: () {
                Navigator.pop(context);
                context.go('/contacts');
              },
            ),
            _DrawerItem(
              icon: Icons.settings_outlined,
              label: 'Profile & Settings',
              onTap: () {
                Navigator.pop(context);
                context.go('/settings');
              },
            ),
            _DrawerItem(
              icon: Icons.auto_awesome_outlined,
              label: 'Feedback UI',
              onTap: () {
                Navigator.pop(context);
                context.push('/feedback');
              },
            ),
            _DrawerItem(
              icon: Icons.slideshow_rounded,
              label: 'Replay Onboarding',
              onTap: () {
                Navigator.pop(context);
                context.go('/onboarding');
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
                tileColor: palette.errorContainer.withValues(alpha: 0.65),
                leading: Icon(Icons.logout_rounded, color: palette.error),
                title: Text(
                  'Sign Out',
                  style: context.textTheme.labelMedium?.copyWith(
                    color: palette.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  ref.read(authApiProvider).signOut();
                  context.go('/login');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListTile(
      leading: Icon(icon, color: palette.onSurfaceVariant),
      title: Text(
        label,
        style: context.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: palette.onSurface,
        ),
      ),
      onTap: onTap,
    );
  }
}
