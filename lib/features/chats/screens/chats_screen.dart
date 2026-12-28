import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';
import '../widgets/chat_list_tile.dart';
import '../widgets/chat_lock_dialogs.dart';
import '../widgets/new_chat_sheet.dart';

/// Complete WhatsApp-style Chats inbox with filters, archived chats,
/// pinned/muted indicators, long-press actions, and New Chat/Group sheet.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchived = false;
  bool _lockedUnlocked = false;

  Future<void> _promptUnlockLockedChats() async {
    final ok = await promptUnlockLockedChats(context, ref);
    if (ok && mounted) setState(() => _lockedUnlocked = true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showThreadActions(ChatThread thread) {
    final palette = context.palette;
    final blockedIds = ref.read(blockedContactsProvider);
    final isBlocked = blockedIds.contains(thread.id);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(
              thread.name,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                color: palette.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.push_pin_outlined, color: palette.primary),
              title: Text(thread.isPinned ? 'Unpin chat' : 'Pin chat'),
              onTap: () {
                ref.read(chatsProvider.notifier).togglePin(thread.id);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(
                thread.isMuted
                    ? Icons.volume_up_outlined
                    : Icons.volume_off_outlined,
                color: palette.primary,
              ),
              title: Text(
                thread.isMuted ? 'Unmute notifications' : 'Mute notifications',
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).toggleMute(thread.id);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(
                thread.isLocked
                    ? Icons.lock_open_rounded
                    : Icons.lock_outline_rounded,
                color: palette.secondary,
              ),
              title: Text(thread.isLocked ? 'Unlock chat' : 'Lock chat'),
              onTap: () async {
                Navigator.pop(ctx);
                if (!thread.isLocked &&
                    !ref.read(appSettingsProvider).hasChatLockPin) {
                  final ok = await promptSetChatLockPin(context, ref);
                  if (!ok || !mounted) return;
                }
                ref.read(chatsProvider.notifier).toggleLock(thread.id);
                if (!mounted) return;
                showAppSnackBar(
                  context,
                  thread.isLocked ? 'Chat unlocked' : 'Moved to Locked Chats',
                );
              },
            ),
            ListTile(
              leading: Icon(
                thread.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
                color: palette.secondary,
              ),
              title: Text(
                thread.isArchived ? 'Unarchive chat' : 'Archive chat',
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).toggleArchive(thread.id);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(
                thread.unreadCount > 0
                    ? Icons.mark_chat_read_outlined
                    : Icons.mark_chat_unread_outlined,
                color: palette.tertiary,
              ),
              title: Text(
                thread.unreadCount > 0 ? 'Mark as read' : 'Mark as unread',
              ),
              onTap: () {
                if (thread.unreadCount > 0) {
                  ref.read(chatsProvider.notifier).markAsRead(thread.id);
                } else {
                  ref.read(chatsProvider.notifier).markAsUnread(thread.id);
                }
                Navigator.pop(ctx);
              },
            ),
            if (!thread.isGroup)
              ListTile(
                leading: Icon(Icons.block_rounded, color: palette.error),
                title: Text(
                  isBlocked ? 'Unblock contact' : 'Block contact',
                  style: TextStyle(color: palette.error),
                ),
                onTap: () {
                  ref
                      .read(blockedContactsProvider.notifier)
                      .toggleBlock(thread.id);
                  Navigator.pop(ctx);
                  showAppSnackBar(
                    context,
                    isBlocked
                        ? '${thread.name} unblocked'
                        : '${thread.name} blocked',
                    isError: !isBlocked,
                  );
                },
              ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: palette.error),
              title: Text(
                'Delete chat',
                style: TextStyle(color: palette.error),
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).deleteThread(thread.id);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final threads = ref.watch(filteredChatsProvider);
    final archived = ref.watch(archivedChatsProvider);
    final locked = ref.watch(lockedChatsProvider);
    final filter = ref.watch(chatFilterProvider);
    final blockedIds = ref.watch(blockedContactsProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: palette.background,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: FloatingActionButton(
          onPressed: () => context.push('/contacts'),
          tooltip: 'New chat from contacts',
          child: const Icon(Icons.chat_rounded, size: 24),
        ),
      ),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: topInset + AppDimensions.topBarHeight + 8,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: AppSearchBar(
                    controller: _searchController,
                    hintText: 'Search chats & messages...',
                    onChanged: (value) =>
                        ref.read(chatSearchProvider.notifier).update(value),
                  ),
                ),
              ),
              // Filter chips row
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final item in const [
                        (ChatFilter.all, 'All'),
                        (ChatFilter.unread, 'Unread'),
                        (ChatFilter.groups, 'Groups'),
                        (ChatFilter.starred, 'Starred'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(item.$2),
                            selected: filter == item.$1,
                            selectedColor: palette.primaryFixed,
                            backgroundColor: palette.surfaceContainerLowest,
                            labelStyle: TextStyle(
                              color: filter == item.$1
                                  ? palette.primary
                                  : palette.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            side: BorderSide(
                              color: filter == item.$1
                                  ? palette.primary
                                  : palette.outlineVariant.withValues(
                                      alpha: 0.4,
                                    ),
                            ),
                            shape: const StadiumBorder(),
                            onSelected: (_) => ref
                                .read(chatFilterProvider.notifier)
                                .setFilter(item.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Locked Chats row
              if (locked.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        if (_lockedUnlocked) {
                          setState(() => _lockedUnlocked = false);
                        } else {
                          _promptUnlockLockedChats();
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _lockedUnlocked
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_rounded,
                              color: palette.secondary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Locked Chats',
                              style: context.textTheme.labelMedium?.copyWith(
                                color: palette.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${locked.length}',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: palette.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_lockedUnlocked && locked.isNotEmpty)
                SliverList.builder(
                  itemCount: locked.length,
                  itemBuilder: (context, index) {
                    final thread = locked[index];
                    return ChatListTile(
                      thread: thread,
                      isBlocked: blockedIds.contains(thread.id),
                      onTap: () {
                        ref.read(chatsProvider.notifier).markAsRead(thread.id);
                        context.push('/chats/${thread.id}');
                      },
                      onLongPress: () => _showThreadActions(thread),
                    );
                  },
                ),
              // Archived section
              if (archived.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () =>
                          setState(() => _showArchived = !_showArchived),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.archive_outlined,
                              color: palette.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Archived',
                              style: context.textTheme.labelMedium?.copyWith(
                                color: palette.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${archived.length}',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: palette.primary,
                              ),
                            ),
                            Icon(
                              _showArchived
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: palette.onSurfaceVariant,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_showArchived && archived.isNotEmpty)
                SliverList.builder(
                  itemCount: archived.length,
                  itemBuilder: (context, index) {
                    final thread = archived[index];
                    return ChatListTile(
                      thread: thread,
                      isBlocked: blockedIds.contains(thread.id),
                      onTap: () {
                        ref.read(chatsProvider.notifier).markAsRead(thread.id);
                        context.push('/chats/${thread.id}');
                      },
                      onLongPress: () => _showThreadActions(thread),
                    );
                  },
                ),
              if (threads.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 48,
                          color: palette.onSurfaceVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No chats match this filter',
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(top: 6, bottom: 116),
                  sliver: SliverList.builder(
                    itemCount: threads.length,
                    itemBuilder: (context, index) {
                      final thread = threads[index];
                      return ChatListTile(
                        thread: thread,
                        isBlocked: blockedIds.contains(thread.id),
                        onTap: () {
                          ref
                              .read(chatsProvider.notifier)
                              .markAsRead(thread.id);
                          context.push('/chats/${thread.id}');
                        },
                        onLongPress: () => _showThreadActions(thread),
                      );
                    },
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
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Text(
                          'Candy Chats',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        PopupMenuButton<String>(
                          tooltip: 'Menu',
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: palette.primary,
                          ),
                          onSelected: (value) {
                            switch (value) {
                              case 'new_group':
                                showNewChatSheet(context, ref);
                              case 'broadcast':
                                context.push('/broadcast');
                              case 'starred':
                                context.push('/starred');
                              case 'read_all':
                                final count = ref
                                    .read(chatsProvider.notifier)
                                    .markAllAsRead();
                                showAppSnackBar(
                                  context,
                                  count == 0
                                      ? 'All chats are already read'
                                      : 'Marked $count chat${count == 1 ? '' : 's'} as read',
                                );
                              case 'settings':
                                context.push('/settings');
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'new_group',
                              child: Row(
                                children: [
                                  Icon(Icons.group_add_outlined, size: 20),
                                  SizedBox(width: 12),
                                  Text('New group'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'broadcast',
                              child: Row(
                                children: [
                                  Icon(Icons.campaign_outlined, size: 20),
                                  SizedBox(width: 12),
                                  Text('Broadcast'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'starred',
                              child: Row(
                                children: [
                                  Icon(Icons.star_outline_rounded, size: 20),
                                  SizedBox(width: 12),
                                  Text('Starred'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'read_all',
                              child: Row(
                                children: [
                                  Icon(Icons.done_all_rounded, size: 20),
                                  SizedBox(width: 12),
                                  Text('Read all'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'settings',
                              child: Row(
                                children: [
                                  Icon(Icons.settings_outlined, size: 20),
                                  SizedBox(width: 12),
                                  Text('Settings'),
                                ],
                              ),
                            ),
                          ],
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
