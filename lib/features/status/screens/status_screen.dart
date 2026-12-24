import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../status/providers/channels_provider.dart';
import '../models/status_update.dart';
import '../providers/status_provider.dart';
import '../widgets/create_status_sheet.dart';

/// Status / Updates tab matching WhatsApp 24-hour stories.
class StatusScreen extends ConsumerWidget {
  const StatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final user = ref.watch(currentUserProvider);
    final groups = ref.watch(statusProvider);
    final channels = ref.watch(channelsProvider);
    final myGroups = groups.where((g) => g.isMine);
    final myGroup = myGroups.isEmpty ? null : myGroups.first;
    final recent = groups.where((g) => !g.isMine && g.hasUnviewed).toList();
    final viewed = groups.where((g) => !g.isMine && !g.hasUnviewed).toList();
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: palette.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () => showCreateStatusSheet(context, ref),
        tooltip: 'Post status update',
        child: const Icon(Icons.edit_rounded, size: 22),
      ),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + AppDimensions.topBarHeight + 14,
              16,
              116,
            ),
            children: [
              // My Status card
              Material(
                color: palette.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(24),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: myGroup != null
                      ? () => context.push('/status/${myGroup.contactId}')
                      : () => showCreateStatusSheet(context, ref),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: palette.primaryFixed,
                        width: 1.6,
                      ),
                    ),
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AppAvatar(
                              assetPath: user.avatarPath,
                              size: 56,
                              borderColor: myGroup != null
                                  ? palette.primary
                                  : palette.outlineVariant,
                              borderWidth: myGroup != null ? 2.5 : 1,
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: GestureDetector(
                                onTap: () =>
                                    showCreateStatusSheet(context, ref),
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: palette.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: palette.surfaceContainerLowest,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 14,
                                    color: palette.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'My Status',
                                style: context.textTheme.labelMedium?.copyWith(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                myGroup != null
                                    ? '${myGroup.items.length} update(s) · ${myGroup.latestTime}'
                                    : 'Tap to add status update (24h)',
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: palette.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.camera_alt_outlined,
                            color: palette.primary,
                          ),
                          onPressed: () => showCreateStatusSheet(context, ref),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'RECENT UPDATES',
                    style: context.textTheme.labelSmall?.copyWith(
                      color: palette.primary,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                ...recent.map((g) => _StatusRow(group: g, unviewed: true)),
              ],
              if (viewed.isNotEmpty) ...[
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'VIEWED UPDATES',
                    style: context.textTheme.labelSmall?.copyWith(
                      color: palette.onSurfaceVariant,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                ...viewed.map((g) => _StatusRow(group: g, unviewed: false)),
              ],
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  'CHANNELS',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: palette.primary,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              ...channels.map(
                (channel) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: palette.primaryFixed.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: palette.accentBlendGradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.campaign_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      channel.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.textTheme.labelMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: palette.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (channel.isVerified) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.verified_rounded,
                                      size: 15,
                                      color: palette.tertiary,
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                channel.latestPost,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: palette.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                channel.followersLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: palette.onSurfaceVariant
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () => ref
                              .read(channelsProvider.notifier)
                              .toggleFollow(channel.id),
                          style: FilledButton.styleFrom(
                            backgroundColor: channel.isFollowing
                                ? palette.surfaceContainerHigh
                                : palette.primaryFixed,
                            foregroundColor: channel.isFollowing
                                ? palette.onSurfaceVariant
                                : palette.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(
                            channel.isFollowing ? 'Following' : 'Follow',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          'Status',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Add status',
                          icon: Icon(
                            Icons.add_circle_outline_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () => showCreateStatusSheet(context, ref),
                        ),
                      ],
                    ),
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

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.group, required this.unviewed});

  final ContactStatusGroup group;
  final bool unviewed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => context.push('/status/${group.contactId}'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: palette.primaryFixed.withValues(alpha: 0.8),
              ),
            ),
            child: Row(
              children: [
                AppAvatar(
                  assetPath: group.avatarPath,
                  initials: group.name[0],
                  size: 52,
                  borderColor: unviewed
                      ? palette.primary
                      : palette.outlineVariant,
                  borderWidth: 2.8,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: context.textTheme.labelMedium?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${group.items.length} update(s) · ${group.latestTime}',
                        style: context.textTheme.labelSmall?.copyWith(
                          color: palette.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
