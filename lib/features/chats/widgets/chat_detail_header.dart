import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/constants/disappearing_timers.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';
import '../providers/typing_provider.dart';
import '../widgets/chat_lock_dialogs.dart';
import '../../settings/providers/settings_provider.dart';

/// Top header bar + optional pinned message banner for [ChatDetailScreen].
class ChatDetailHeader extends ConsumerWidget {
  const ChatDetailHeader({
    super.key,
    required this.thread,
    required this.isBlocked,
    required this.searching,
    required this.searchController,
    required this.onStartSearch,
    required this.onStopSearch,
    required this.onSearchChanged,
    this.pinnedMsg,
  });

  final ChatThread thread;
  final bool isBlocked;
  final bool searching;
  final TextEditingController searchController;
  final VoidCallback onStartSearch;
  final VoidCallback onStopSearch;
  final ValueChanged<String> onSearchChanged;
  final ChatMessage? pinnedMsg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;
    final isTyping = ref.watch(isThreadTypingProvider(thread.id));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassSurface(
          opacity: 0.88,
          color: palette.surfaceContainerLowest,
          border: Border(
            bottom: BorderSide(
              color: palette.primary.withValues(alpha: 0.12),
              width: 0.8,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: SizedBox(
              height: AppDimensions.topBarHeight,
              child: searching
                  ? Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: palette.primary,
                          ),
                          onPressed: onStopSearch,
                        ),
                        Expanded(
                          child: TextField(
                            controller: searchController,
                            autofocus: true,
                            onChanged: onSearchChanged,
                            decoration: const InputDecoration(
                              filled: false,
                              hintText: 'Search in conversation...',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () => context.pop(),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              if (!thread.isGroup) {
                                context.push('/contacts/${thread.id}');
                              }
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Row(
                              children: [
                                AppAvatar(
                                  assetPath: thread.avatarPath,
                                  initials: thread.initials,
                                  size: AppDimensions.avatarSm,
                                  status: isBlocked ? null : thread.status,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        thread.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.textTheme.titleMedium
                                            ?.copyWith(
                                          fontSize: 16,
                                          color: palette.primary,
                                          fontWeight: FontWeight.w800,
                                          height: 1.15,
                                        ),
                                      ),
                                      Text(
                                        isBlocked
                                            ? 'Blocked'
                                            : isTyping || thread.isTyping
                                                ? 'typing...'
                                                : thread.lastSeenLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.textTheme.labelSmall
                                            ?.copyWith(
                                          color: isBlocked
                                              ? palette.error
                                              : (isTyping || thread.isTyping)
                                                  ? palette.primary
                                                  : palette.onSurfaceVariant,
                                          fontWeight:
                                              (isTyping || thread.isTyping)
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Video call',
                          icon: Icon(
                            Icons.videocam_outlined,
                            color: palette.primary,
                          ),
                          onPressed: isBlocked
                              ? () => showAppSnackBar(
                                    context,
                                    'Unblock to place a video call',
                                    isError: true,
                                  )
                              : () => context
                                  .push('/call/${thread.id}?video=true'),
                        ),
                        IconButton(
                          tooltip: 'Audio call',
                          icon: Icon(
                            Icons.call_outlined,
                            color: palette.primary,
                          ),
                          onPressed: isBlocked
                              ? () => showAppSnackBar(
                                    context,
                                    'Unblock to place a call',
                                    isError: true,
                                  )
                              : () => context
                                  .push('/call/${thread.id}?video=false'),
                        ),
                        PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: palette.primary,
                          ),
                          onSelected: (value) async {
                            switch (value) {
                              case 'search':
                                onStartSearch();
                              case 'shared':
                                context.push('/shared-content/${thread.id}');
                              case 'mute':
                                ref
                                    .read(chatsProvider.notifier)
                                    .toggleMute(thread.id);
                              case 'lock':
                                if (!thread.isLocked &&
                                    !ref
                                        .read(appSettingsProvider)
                                        .hasChatLockPin) {
                                  final ok =
                                      await promptSetChatLockPin(context, ref);
                                  if (!ok || !context.mounted) return;
                                }
                                ref
                                    .read(chatsProvider.notifier)
                                    .toggleLock(thread.id);
                                if (!context.mounted) return;
                                showAppSnackBar(
                                  context,
                                  thread.isLocked
                                      ? 'Chat unlocked'
                                      : 'Chat locked with PIN',
                                );
                              case 'disappearing':
                                final idx = kDisappearingTimerValues
                                    .indexOf(thread.disappearingTimer);
                                final next = kDisappearingTimerValues[
                                    (idx + 1) %
                                        kDisappearingTimerValues.length];
                                ref
                                    .read(chatsProvider.notifier)
                                    .setDisappearingTimer(thread.id, next);
                                showAppSnackBar(
                                  context,
                                  'Disappearing messages: ${disappearingTimerLabel(next)}',
                                );
                              case 'wallpaper':
                                context.push('/settings/wallpaper');
                              case 'block':
                                ref
                                    .read(blockedContactsProvider.notifier)
                                    .toggleBlock(thread.id);
                              case 'clear':
                                ref
                                    .read(chatsProvider.notifier)
                                    .clearMessages(thread.id);
                              case 'profile':
                                context.push('/contacts/${thread.id}');
                            }
                          },
                          itemBuilder: (_) => [
                            if (!thread.isGroup)
                              const PopupMenuItem(
                                value: 'profile',
                                child: Text('View contact'),
                              ),
                            const PopupMenuItem(
                              value: 'search',
                              child: Text('Search'),
                            ),
                            const PopupMenuItem(
                              value: 'shared',
                              child: Text('Media, links & docs'),
                            ),
                            PopupMenuItem(
                              value: 'mute',
                              child: Text(
                                thread.isMuted
                                    ? 'Unmute notifications'
                                    : 'Mute notifications',
                              ),
                            ),
                            PopupMenuItem(
                              value: 'lock',
                              child: Text(
                                thread.isLocked ? 'Unlock chat' : 'Lock chat',
                              ),
                            ),
                            PopupMenuItem(
                              value: 'disappearing',
                              child: Text(
                                'Disappearing (${disappearingTimerLabel(thread.disappearingTimer)})',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'wallpaper',
                              child: Text('Wallpaper'),
                            ),
                            if (!thread.isGroup)
                              PopupMenuItem(
                                value: 'block',
                                child: Text(
                                  isBlocked ? 'Unblock' : 'Block contact',
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'clear',
                              child: Text('Clear chat'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
        if (pinnedMsg != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest.withValues(alpha: 0.94),
              border: Border(
                bottom: BorderSide(
                  color: palette.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.push_pin_rounded, size: 16, color: palette.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pinnedMsg!.previewSnippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelMedium?.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: palette.onSurfaceVariant,
                  ),
                  onPressed: () => ref
                      .read(chatsProvider.notifier)
                      .pinMessage(thread.id, null),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
