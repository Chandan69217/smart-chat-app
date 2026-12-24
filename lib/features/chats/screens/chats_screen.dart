import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';
import '../widgets/chat_list_tile.dart';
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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showArchived = false;
  bool _lockedUnlocked = false;

  void _promptUnlockLockedChats() {
    final pinCtrl = TextEditingController();
    final expectedPin = ref.read(appSettingsProvider).chatLockPin;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Locked Chats'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter your 4-digit PIN (default: 1234) to unlock.'),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(hintText: '••••'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (pinCtrl.text.trim() == expectedPin) {
                setState(() => _lockedUnlocked = true);
                Navigator.pop(ctx);
              } else {
                showAppSnackBar(context, 'Incorrect PIN', isError: true);
              }
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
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
              leading: Icon(
                Icons.push_pin_outlined,
                color: palette.primary,
              ),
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
              onTap: () {
                ref.read(chatsProvider.notifier).toggleLock(thread.id);
                Navigator.pop(ctx);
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
              title: Text(thread.isArchived ? 'Unarchive chat' : 'Archive chat'),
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
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      backgroundColor: palette.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () => showNewChatSheet(context, ref),
        tooltip: 'New chat or group',
        child: const Icon(Icons.chat_rounded, size: 24),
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
                                  : palette.outlineVariant
                                      .withValues(alpha: 0.4),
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
                          color: palette.onSurfaceVariant.withValues(alpha: 0.4),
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
                        IconButton(
                          icon: Icon(
                            Icons.menu_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Candy Chats',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Consumer(
                          builder: (context, ref, _) {
                            final unread = ref.watch(
                              unreadNotificationsCountProvider,
                            );
                            return IconButton(
                              tooltip: 'Notifications',
                              onPressed: () => context.push('/notifications'),
                              icon: Badge(
                                isLabelVisible: unread > 0,
                                label: Text(unread > 99 ? '99+' : '$unread'),
                                child: Icon(
                                  Icons.notifications_outlined,
                                  color: palette.primary,
                                ),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Broadcast',
                          icon: Icon(
                            Icons.campaign_outlined,
                            color: palette.primary,
                          ),
                          onPressed: () => context.push('/broadcast'),
                        ),
                        IconButton(
                          tooltip: 'New Group',
                          icon: Icon(
                            Icons.group_add_outlined,
                            color: palette.primary,
                          ),
                          onPressed: () => showNewChatSheet(context, ref),
                        ),
                        IconButton(
                          tooltip: 'Starred Messages',
                          icon: Icon(
                            Icons.star_outline_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () => context.push('/starred'),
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
