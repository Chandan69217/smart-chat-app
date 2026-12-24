import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../calls/utils/call_log_codec.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../../settings/screens/wallpaper_settings_screen.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';
import '../services/live_location_service.dart';
import '../widgets/attachment_sheet.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/media_album_bubble.dart';
import '../widgets/message_bubble.dart';

/// Full WhatsApp-style conversation screen with:
/// Audio/Video call triggers, in-chat search, Reply, Emoji reactions,
/// Edit, Star, Forward, Delete, Attachments, Voice notes, and Block/Unblock banner.
class ChatDetailScreen extends ConsumerStatefulWidget {
  const ChatDetailScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;
  bool _showScrollToBottom = false;
  int _lastMessageCount = 0;
  String _searchQuery = '';
  ReplyPreview? _replyTo;
  ChatMessage? _editingMessage;
  ActiveChatThreadNotifier? _activeThreadNotifier;

  @override
  void initState() {
    super.initState();
    _activeThreadNotifier = ref.read(activeChatThreadProvider.notifier);
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _activeThreadNotifier?.setActive(widget.chatId);
      ref.read(chatsProvider.notifier).markAsRead(widget.chatId);
      _jumpToBottom();
      await ref.read(chatsProvider.notifier).loadMessages(widget.chatId);
      if (!mounted) return;
      _jumpToBottom();
    });
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    // With reverse: true, offset 0.0 is ALWAYS the exact bottom (latest message).
    final shouldShow = _scrollController.offset > 160;
    if (shouldShow != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
      if (_showScrollToBottom && mounted) {
        setState(() => _showScrollToBottom = false);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _activeThreadNotifier?.setActive(null);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showMessageActions(ChatThread thread, ChatMessage message) {
    final palette = context.palette;
    const quickReactions = ['❤️', '😂', '😮', '😢', '🙏', '👍'];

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
            const SizedBox(height: 14),
            if (!message.isDeleted)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: quickReactions.map((emoji) {
                    return InkWell(
                      onTap: () {
                        ref
                            .read(chatsProvider.notifier)
                            .toggleReaction(thread.id, message.id, emoji);
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(emoji, style: const TextStyle(fontSize: 28)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            const Divider(height: 16),
            if (!message.isDeleted)
              ListTile(
                leading: Icon(Icons.reply_rounded, color: palette.primary),
                title: const Text('Reply'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingMessage = null;
                    _replyTo = ReplyPreview(
                      messageId: message.id,
                      senderName: message.isOutgoing ? 'You' : thread.name,
                      snippet: message.previewSnippet,
                    );
                  });
                },
              ),
            if (message.type == MessageType.text && !message.isDeleted)
              ListTile(
                leading: Icon(Icons.copy_rounded, color: palette.onSurface),
                title: const Text('Copy'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: message.text));
                  Navigator.pop(ctx);
                  showAppSnackBar(context, 'Message copied');
                },
              ),
            if (!message.isDeleted)
              ListTile(
                leading: Icon(
                  message.isStarred
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: palette.away,
                ),
                title: Text(message.isStarred ? 'Unstar' : 'Star message'),
                onTap: () {
                  ref
                      .read(chatsProvider.notifier)
                      .toggleStar(thread.id, message.id);
                  Navigator.pop(ctx);
                },
              ),
            if (message.isOutgoing &&
                message.type == MessageType.text &&
                !CallLogCodec.isCallLog(message.text) &&
                !message.isDeleted)
              ListTile(
                leading: Icon(Icons.edit_outlined, color: palette.secondary),
                title: const Text('Edit'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _replyTo = null;
                    _editingMessage = message;
                  });
                },
              ),
            if (!message.isDeleted)
              ListTile(
                leading: Icon(
                  thread.pinnedMessageId == message.id
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  color: palette.secondary,
                ),
                title: Text(
                  thread.pinnedMessageId == message.id
                      ? 'Unpin message'
                      : 'Pin in chat',
                ),
                onTap: () {
                  ref.read(chatsProvider.notifier).pinMessage(
                        thread.id,
                        thread.pinnedMessageId == message.id
                            ? null
                            : message.id,
                      );
                  Navigator.pop(ctx);
                },
              ),
            if (!message.isDeleted)
              ListTile(
                leading: Icon(Icons.forward_rounded, color: palette.tertiary),
                title: const Text('Forward'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showForwardSheet(message);
                },
              ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: palette.error),
              title: Text(
                'Delete message',
                style: TextStyle(color: palette.error),
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).deleteMessage(
                      thread.id,
                      message.id,
                      forEveryone: message.isOutgoing && !message.isDeleted,
                    );
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showForwardSheet(ChatMessage original) {
    final palette = context.palette;
    final allThreads = ref.read(chatsProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Forward to...',
                style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.onSurface,
                    ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: allThreads.length,
                  itemBuilder: (context, index) {
                    final target = allThreads[index];
                    return ListTile(
                      leading: AppAvatar(
                        assetPath: target.avatarPath,
                        initials: target.initials,
                        size: 40,
                      ),
                      title: Text(target.name),
                      onTap: () {
                        ref
                            .read(chatsProvider.notifier)
                            .forwardMessage(target.id, original);
                        Navigator.pop(ctx);
                        showAppSnackBar(
                          context,
                          'Forwarded to ${target.name}',
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Groups consecutive same-sender, same-minute **photos/videos** OR
  /// consecutive **documents** into a single WhatsApp-style bubble box.
  List<List<ChatMessage>> _groupMessages(List<ChatMessage> messages) {
    final groups = <List<ChatMessage>>[];
    for (final msg in messages) {
      final isMedia = !msg.isDeleted &&
          (msg.type == MessageType.image || msg.type == MessageType.video);
      final isDoc = !msg.isDeleted && msg.type == MessageType.document;

      if (groups.isNotEmpty && (isMedia || isDoc)) {
        final prevGroup = groups.last;
        final prev = prevGroup.first;
        final prevIsMedia = !prev.isDeleted &&
            (prev.type == MessageType.image || prev.type == MessageType.video);
        final prevIsDoc = !prev.isDeleted && prev.type == MessageType.document;

        final sameBucket =
            (isMedia && prevIsMedia) || (isDoc && prevIsDoc);
        if (sameBucket &&
            prev.isOutgoing == msg.isOutgoing &&
            prev.timeLabel == msg.timeLabel) {
          prevGroup.add(msg);
          continue;
        }
      }
      groups.add([msg]);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final threads = ref.watch(chatsProvider);
    if (threads.isEmpty) {
      return Scaffold(
        backgroundColor: palette.chatCanvas,
        appBar: AppBar(title: const Text('Chat')),
        body: const Center(child: Text('No messages yet')),
      );
    }
    final thread = threads.firstWhere(
      (t) => t.id == widget.chatId,
      orElse: () => threads.first,
    );
    final isBlocked = ref.watch(blockedContactsProvider).contains(thread.id);
    final wallpaperIdx = ref.watch(appSettingsProvider).wallpaperIndex;
    final wallpaper =
        kCandyWallpapers[wallpaperIdx.clamp(0, kCandyWallpapers.length - 1)];
    final wallpaperColors =
        palette.isDark ? wallpaper.darkColors : wallpaper.lightColors;
    final pinnedMatches = thread.pinnedMessageId == null
        ? const <ChatMessage>[]
        : thread.messages.where((m) => m.id == thread.pinnedMessageId).toList();
    final pinnedMsg = pinnedMatches.isEmpty ? null : pinnedMatches.first;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: palette.chatCanvas,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: wallpaperColors,
          ),
        ),
        child: Column(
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
                child: _searching
                    ? Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              color: palette.primary,
                            ),
                            onPressed: () => setState(() {
                              _searching = false;
                              _searchQuery = '';
                              _searchController.clear();
                            }),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              onChanged: (v) => setState(
                                () => _searchQuery = v.trim().toLowerCase(),
                              ),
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                                              : thread.isTyping
                                                  ? 'typing...'
                                                  : thread.lastSeenLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.textTheme.labelSmall
                                              ?.copyWith(
                                            color: isBlocked
                                                ? palette.error
                                                : palette.onSurfaceVariant,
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
                            onSelected: (value) {
                              switch (value) {
                                case 'search':
                                  setState(() => _searching = true);
                                case 'shared':
                                  context.push('/shared-content/${thread.id}');
                                case 'mute':
                                  ref
                                      .read(chatsProvider.notifier)
                                      .toggleMute(thread.id);
                                case 'lock':
                                  ref
                                      .read(chatsProvider.notifier)
                                      .toggleLock(thread.id);
                                  showAppSnackBar(
                                    context,
                                    thread.isLocked
                                        ? 'Chat unlocked'
                                        : 'Chat locked with PIN',
                                  );
                                case 'disappearing':
                                  const timers = ['Off', '24h', '7d', '90d'];
                                  final idx = timers
                                      .indexOf(thread.disappearingTimer);
                                  final next =
                                      timers[(idx + 1) % timers.length];
                                  ref
                                      .read(chatsProvider.notifier)
                                      .setDisappearingTimer(thread.id, next);
                                  showAppSnackBar(
                                    context,
                                    'Disappearing messages: $next',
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
                                  'Disappearing (${thread.disappearingTimer})',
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
          // Pinned message banner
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
                  Icon(
                    Icons.push_pin_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pinnedMsg.previewSnippet,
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
          // End-to-end encryption notice & grouped message thread
          Expanded(
            child: Builder(
              builder: (context) {
                final groups = _groupMessages(thread.messages);
                if (thread.messages.length != _lastMessageCount) {
                  final grew = thread.messages.length > _lastMessageCount;
                  final wasFirstLoad = _lastMessageCount == 0;
                  _lastMessageCount = thread.messages.length;
                  if (wasFirstLoad) {
                    _jumpToBottom();
                  } else if (grew && !_showScrollToBottom) {
                    _scrollToBottom();
                  }
                }
                return Stack(
                  children: [
                    ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                      itemCount: groups.length + 1,
                      itemBuilder: (context, index) {
                    if (index == groups.length) {
                      return Column(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: palette.secondaryContainer
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_rounded,
                                  size: 13,
                                  color: palette.secondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    thread.disappearingTimer == 'Off'
                                        ? 'Messages are end-to-end encrypted.'
                                        : 'Encrypted · Disappearing (${thread.disappearingTimer})',
                                    style:
                                        context.textTheme.labelSmall?.copyWith(
                                      color: palette.onSecondaryFixed,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'TODAY',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: palette.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    final gIndex = groups.length - 1 - index;
                    final group = groups[gIndex];
                    final prevGroup = gIndex > 0 ? groups[gIndex - 1] : null;
                    final nextGroup =
                        gIndex < groups.length - 1 ? groups[gIndex + 1] : null;

                    final isSameSenderAsPrev = prevGroup != null &&
                        prevGroup.first.isOutgoing == group.first.isOutgoing;
                    final isSameTimeAsPrev = prevGroup != null &&
                        prevGroup.last.timeLabel == group.first.timeLabel;
                    final showTimestamp = nextGroup == null ||
                        nextGroup.first.isOutgoing != group.first.isOutgoing ||
                        nextGroup.first.timeLabel != group.last.timeLabel;
                    final topSpacing = gIndex == 0
                        ? 0.0
                        : (isSameSenderAsPrev && isSameTimeAsPrev)
                            ? AppDimensions.gutterBubbleSameSender
                            : AppDimensions.gutterBubbleNewSender;

                    if (group.length > 1) {
                      return MediaAlbumBubble(
                        messages: group,
                        topSpacing: topSpacing,
                        onLongPressMessage: (m) =>
                            _showMessageActions(thread, m),
                      );
                    }

                    final message = group.first;
                    final highlighted = _searchQuery.isNotEmpty &&
                        message.text.toLowerCase().contains(_searchQuery);

                    return MessageBubble(
                      message: message,
                      showTimestamp: showTimestamp,
                      isHighlighted: highlighted,
                      topSpacing: topSpacing,
                      onLongPress: () => _showMessageActions(thread, message),
                      onReactionTap: (emoji) => ref
                          .read(chatsProvider.notifier)
                          .toggleReaction(thread.id, message.id, emoji),
                      onVotePoll: (optionId) => ref
                          .read(chatsProvider.notifier)
                          .votePoll(thread.id, message.id, optionId),
                      onEventRsvp: (rsvp) => ref
                          .read(chatsProvider.notifier)
                          .rsvpEvent(thread.id, message.id, rsvp),
                      onStopLiveLocation: () =>
                          ref.read(liveLocationServiceProvider).stop(
                                message.id,
                                threadId: thread.id,
                                placeName: message.locationInfo?.placeName,
                              ),
                      onCallBack: (isVideo) =>
                          context.push('/call/${thread.id}?video=$isVideo'),
                    );
                  },
                ),
                    // WhatsApp-style floating scroll-to-bottom button
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: IgnorePointer(
                        ignoring: !_showScrollToBottom,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: _showScrollToBottom ? 1 : 0,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 180),
                            scale: _showScrollToBottom ? 1 : 0.75,
                            child: Material(
                              color: palette.surfaceContainerLowest,
                              elevation: 4,
                              shadowColor:
                                  palette.primaryShadow.withValues(alpha: 0.35),
                              shape: CircleBorder(
                                side: BorderSide(
                                  color: palette.outlineVariant
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              child: InkWell(
                                onTap: _scrollToBottom,
                                customBorder: const CircleBorder(),
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: palette.primary,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // Blocked banner OR interactive composer
          if (isBlocked)
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                14 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: palette.errorContainer,
                border: Border(
                  top: BorderSide(
                    color: palette.error.withValues(alpha: 0.25),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.block_rounded, color: palette.error, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You blocked ${thread.name}. Unblock to message.',
                      style: TextStyle(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref
                        .read(blockedContactsProvider.notifier)
                        .unblock(thread.id),
                    child: Text(
                      'UNBLOCK',
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ChatInputBar(
              replyTo: _replyTo,
              onCancelReply: () => setState(() => _replyTo = null),
              editingMessage: _editingMessage,
              onCancelEdit: () => setState(() => _editingMessage = null),
              onSendText: (text) {
                if (_editingMessage != null) {
                  ref.read(chatsProvider.notifier).editMessage(
                        thread.id,
                        _editingMessage!.id,
                        text,
                      );
                  setState(() => _editingMessage = null);
                } else {
                  ref.read(chatsProvider.notifier).sendMessage(
                        thread.id,
                        text,
                        replyTo: _replyTo,
                      );
                  setState(() => _replyTo = null);
                  _scrollToBottom();
                }
              },
              onSendVoiceNote: (seconds, filePath) {
                ref.read(chatsProvider.notifier).sendRichMessage(
                      thread.id,
                      ChatMessage(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        text: '',
                        timeLabel: formatTimeOfDay(DateTime.now()),
                        isOutgoing: true,
                        type: MessageType.audio,
                        imageAsset: filePath,
                        audioDurationSeconds: seconds,
                        deliveryStatus: MessageDeliveryStatus.sent,
                      ),
                    );
                _scrollToBottom();
              },
              onSendSticker: (emoji, label) {
                ref.read(chatsProvider.notifier).sendRichMessage(
                      thread.id,
                      ChatMessage(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        text: '',
                        timeLabel: formatTimeOfDay(DateTime.now()),
                        isOutgoing: true,
                        type: MessageType.sticker,
                        stickerEmoji: emoji,
                        stickerLabel: label,
                        deliveryStatus: MessageDeliveryStatus.read,
                      ),
                    );
                _scrollToBottom();
              },
              onSendGif: (emoji, label) {
                ref.read(chatsProvider.notifier).sendRichMessage(
                      thread.id,
                      ChatMessage(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        text: '',
                        timeLabel: formatTimeOfDay(DateTime.now()),
                        isOutgoing: true,
                        type: MessageType.gif,
                        stickerEmoji: emoji,
                        stickerLabel: label,
                        deliveryStatus: MessageDeliveryStatus.read,
                      ),
                    );
                _scrollToBottom();
              },
              onAttachTap: () {
                showAttachmentSheet(
                  context,
                  ref,
                  threadId: thread.id,
                  onRichMessage: (msg) {
                    if (!mounted) return;
                    ref
                        .read(chatsProvider.notifier)
                        .sendRichMessage(thread.id, msg);
                    _scrollToBottom();
                  },
                  onRichMessages: (msgs) {
                    if (!mounted) return;
                    ref
                        .read(chatsProvider.notifier)
                        .sendRichMessages(thread.id, msgs);
                    _scrollToBottom();
                  },
                );
              },
            ),
        ],
      ),
      ),
    );
  }
}
