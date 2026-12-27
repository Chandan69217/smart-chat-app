import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/constants/disappearing_timers.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../../settings/screens/wallpaper_settings_screen.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';
import '../services/live_location_service.dart';
import '../widgets/attachment_sheet.dart';
import '../widgets/chat_detail_header.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_message_actions_sheet.dart';
import '../widgets/media_album_bubble.dart';
import '../widgets/message_bubble.dart';

/// Full WhatsApp-style conversation screen with live Socket.IO sync,
/// typing indicators, authenticated voice-note upload, and album grouping.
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
  SocketService? _socketService;

  @override
  void initState() {
    super.initState();
    _activeThreadNotifier = ref.read(activeChatThreadProvider.notifier);
    _socketService = ref.read(socketServiceProvider);
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _activeThreadNotifier?.setActive(widget.chatId);
      _socketService?.joinThread(widget.chatId);
      ref.read(chatsProvider.notifier).markAsRead(widget.chatId);
      _jumpToBottom();
      await ref.read(chatsProvider.notifier).loadMessages(widget.chatId);
      if (!mounted) return;
      _jumpToBottom();
    });
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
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

  @override
  void dispose() {
    _socketService?.stopTyping(widget.chatId);
    _socketService?.leaveThread(widget.chatId);
    _scrollController.removeListener(_handleScroll);
    _activeThreadNotifier?.setActive(null);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _sendVoiceNote(
    String threadId,
    int seconds,
    String? filePath,
  ) async {
    if (filePath == null || filePath.isEmpty) {
      showAppSnackBar(
        context,
        'Voice recording file could not be found.',
        isError: true,
      );
      return;
    }

    String mediaUrl = filePath;
    if (ref.read(authTokenProvider) != null) {
      try {
        showAppSnackBar(context, 'Uploading voice note...');
        final uploaded = await ref.read(uploadServiceProvider).uploadFile(
              filePath: filePath,
              purpose: UploadPurpose.voice,
            );
        mediaUrl = uploaded.url;
      } on ApiException catch (e) {
        if (mounted) showAppSnackBar(context, e.message, isError: true);
        return;
      } catch (_) {
        if (mounted) {
          showAppSnackBar(
            context,
            'Could not upload voice note. Please retry.',
            isError: true,
          );
        }
        return;
      }
    }

    if (!mounted) return;
    ref.read(chatsProvider.notifier).sendRichMessage(
          threadId,
          ChatMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            text: '',
            timeLabel: formatTimeOfDay(DateTime.now()),
            isOutgoing: true,
            type: MessageType.audio,
            imageAsset: mediaUrl,
            audioDurationSeconds: seconds,
            deliveryStatus: MessageDeliveryStatus.sending,
          ),
        );
    _scrollToBottom();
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

        final sameBucket = (isMedia && prevIsMedia) || (isDoc && prevIsDoc);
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

  void _openMessageActions(ChatThread thread, ChatMessage message) {
    showChatMessageActionsSheet(
      context: context,
      ref: ref,
      thread: thread,
      message: message,
      onReply: (preview) => setState(() {
        _editingMessage = null;
        _replyTo = preview;
      }),
      onEdit: (msg) => setState(() {
        _replyTo = null;
        _editingMessage = msg;
      }),
    );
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
            ChatDetailHeader(
              thread: thread,
              isBlocked: isBlocked,
              searching: _searching,
              searchController: _searchController,
              pinnedMsg: pinnedMsg,
              onStartSearch: () => setState(() => _searching = true),
              onStopSearch: () => setState(() {
                _searching = false;
                _searchQuery = '';
                _searchController.clear();
              }),
              onSearchChanged: (v) =>
                  setState(() => _searchQuery = v.trim().toLowerCase()),
            ),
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
                            return _EncryptionNotice(
                              disappearingTimer: thread.disappearingTimer,
                            );
                          }

                          final gIndex = groups.length - 1 - index;
                          final group = groups[gIndex];
                          final prevGroup =
                              gIndex > 0 ? groups[gIndex - 1] : null;
                          final nextGroup = gIndex < groups.length - 1
                              ? groups[gIndex + 1]
                              : null;

                          final isSameSenderAsPrev = prevGroup != null &&
                              prevGroup.first.isOutgoing ==
                                  group.first.isOutgoing;
                          final isSameTimeAsPrev = prevGroup != null &&
                              prevGroup.last.timeLabel == group.first.timeLabel;
                          final showTimestamp = nextGroup == null ||
                              nextGroup.first.isOutgoing !=
                                  group.first.isOutgoing ||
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
                                  _openMessageActions(thread, m),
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
                            onLongPress: () =>
                                _openMessageActions(thread, message),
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
                                      placeName:
                                          message.locationInfo?.placeName,
                                    ),
                            onCallBack: (isVideo) => context
                                .push('/call/${thread.id}?video=$isVideo'),
                          );
                        },
                      ),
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
                                shadowColor: palette.primaryShadow
                                    .withValues(alpha: 0.35),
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
            if (isBlocked)
              _BlockedBanner(
                name: thread.name,
                onUnblock: () => ref
                    .read(blockedContactsProvider.notifier)
                    .unblock(thread.id),
              )
            else
              ChatInputBar(
                replyTo: _replyTo,
                onCancelReply: () => setState(() => _replyTo = null),
                editingMessage: _editingMessage,
                onCancelEdit: () => setState(() => _editingMessage = null),
                onTypingChanged: (isTyping) {
                  if (isTyping) {
                    _socketService?.startTyping(thread.id);
                  } else {
                    _socketService?.stopTyping(thread.id);
                  }
                },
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
                onSendVoiceNote: (seconds, filePath) =>
                    _sendVoiceNote(thread.id, seconds, filePath),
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
                          deliveryStatus: MessageDeliveryStatus.sending,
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
                          deliveryStatus: MessageDeliveryStatus.sending,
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

class _EncryptionNotice extends StatelessWidget {
  const _EncryptionNotice({required this.disappearingTimer});

  final String disappearingTimer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: palette.secondaryContainer.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_rounded, size: 13, color: palette.secondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  disappearingTimer == 'Off'
                      ? 'Messages are encrypted in transit (HTTPS/TLS).'
                      : 'Encrypted in transit · Disappearing (${disappearingTimerLabel(disappearingTimer)})',
                  style: context.textTheme.labelSmall?.copyWith(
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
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
}

class _BlockedBanner extends StatelessWidget {
  const _BlockedBanner({required this.name, required this.onUnblock});

  final String name;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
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
          top: BorderSide(color: palette.error.withValues(alpha: 0.25)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.block_rounded, color: palette.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You blocked $name. Unblock to message.',
              style: TextStyle(
                color: palette.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            onPressed: onUnblock,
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
    );
  }
}
