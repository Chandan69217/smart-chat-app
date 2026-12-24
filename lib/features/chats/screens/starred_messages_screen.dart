import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../providers/chats_provider.dart';

/// Unified hub displaying all starred messages across every chat thread.
class StarredMessagesScreen extends ConsumerWidget {
  const StarredMessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final starred = ref.watch(allStarredMessagesProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Starred Messages')),
      body: starred.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.star_outline_rounded,
                    size: 56,
                    color: palette.onSurfaceVariant.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No starred messages yet',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Long-press any message in a chat to star it.',
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: starred.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final entry = starred[index];
                return Material(
                  color: palette.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => context.push('/chats/${entry.thread.id}'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: palette.primaryFixed),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppAvatar(
                                assetPath: entry.thread.avatarPath,
                                initials: entry.thread.initials,
                                size: 32,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.thread.name,
                                  style: context.textTheme.labelMedium?.copyWith(
                                    color: palette.primary,
                                  ),
                                ),
                              ),
                              Text(
                                entry.message.timeLabel,
                                style: context.textTheme.labelSmall,
                              ),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.only(left: 8),
                                icon: Icon(
                                  Icons.star_rounded,
                                  color: palette.away,
                                  size: 20,
                                ),
                                onPressed: () => ref
                                    .read(chatsProvider.notifier)
                                    .toggleStar(
                                      entry.thread.id,
                                      entry.message.id,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            entry.message.previewSnippet,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: palette.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
