import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../repositories/chat_repository.dart';
import 'chats_socket_handlers.dart';
export 'chats_filters_provider.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.read(apiClientProvider)),
);

/// Live chats notifier backed by `/api/chats/**` (zero static seed data).
class ChatsNotifier extends Notifier<List<ChatThread>> {
  @override
  List<ChatThread> build() => const [];

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  void clearLocal() => state = const [];

  /// Hydrates threads and any previously cached messages from disk immediately
  /// so the app opens populated even with zero internet connectivity.
  Future<void> loadFromCache() async {
    final cache = ref.read(offlineCacheProvider);
    final rawThreads = await cache.readList('chats_threads');
    if (rawThreads == null || rawThreads.isEmpty) return;

    final parsedThreads = _repo.parseThreads(rawThreads);
    final hydrated = <ChatThread>[];
    for (final thread in parsedThreads) {
      final rawMsgs = await cache.readList('chat_messages_${thread.id}');
      if (rawMsgs != null && rawMsgs.isNotEmpty) {
        final msgs = _repo.parseMessages(rawMsgs);
        hydrated.add(thread.copyWith(messages: msgs));
      } else {
        hydrated.add(thread);
      }
    }
    if (state.isEmpty) {
      state = hydrated;
    }
  }

  /// Refreshes the thread list from `/api/chats` WITHOUT wiping out already
  /// loaded messages in open threads (prevents previous messages disappearing
  /// when Socket.IO emits `message:new` / `presence:update`).
  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final rawFetched = await _repo.fetchThreadsRaw();
    ref.read(offlineCacheProvider).writeJson('chats_threads', rawFetched);
    final fetched = _repo.parseThreads(rawFetched);
    final existingById = {for (final t in state) t.id: t};

    state = fetched.map((incoming) {
      final existing = existingById[incoming.id];
      if (existing == null || existing.messages.isEmpty) {
        return incoming;
      }
      // Keep the full locally loaded message history, merging any brand-new
      // lastMessage returned by the server if it isn't already present.
      final merged = List<ChatMessage>.from(existing.messages);
      for (final msg in incoming.messages) {
        final alreadyPresent = merged.any(
          (m) =>
              m.id == msg.id ||
              (m.isOutgoing == msg.isOutgoing &&
                  m.type == msg.type &&
                  m.text == msg.text &&
                  m.timeLabel == msg.timeLabel &&
                  m.imageAsset == msg.imageAsset &&
                  m.documentInfo?.fileName == msg.documentInfo?.fileName),
        );
        if (!alreadyPresent) {
          merged.add(msg);
        }
      }
      return incoming.copyWith(messages: merged);
    }).toList();
  }

  Future<void> loadMessages(String threadId) async {
    final cache = ref.read(offlineCacheProvider);
    // Show cached messages immediately before hitting the network.
    final cachedRaw = await cache.readList('chat_messages_$threadId');
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      final cachedMsgs = _repo.parseMessages(cachedRaw);
      state = [
        for (final t in state)
          if (t.id == threadId && t.messages.length <= cachedMsgs.length)
            t.copyWith(messages: cachedMsgs)
          else
            t,
      ];
    }

    if (ref.read(authTokenProvider) == null) return;
    try {
      final raw = await _repo.fetchMessagesRaw(threadId);
      cache.writeJson('chat_messages_$threadId', raw);
      final messages = _repo.parseMessages(raw);
      state = [
        for (final t in state)
          if (t.id == threadId) t.copyWith(messages: messages) else t,
      ];
    } catch (_) {
      // Offline: keep cached messages visible.
    }
  }

  /// Applies a live `message:new` Socket.IO event without refetching the whole list.
  void handleSocketMessageNew(Map<String, dynamic> payload) {
    final threadId = payload['threadId'] as String?;
    if (threadId == null || threadId.isEmpty) return;
    if (!state.any((t) => t.id == threadId)) {
      refresh().catchError((_) {});
      return;
    }
    final message = _repo.parseMessage(payload);
    state = applyIncomingMessageEvent(
      state,
      threadId: threadId,
      message: message,
    );
  }

  /// Applies a live `message:updated` Socket.IO event (edit, poll vote, RSVP).
  void handleSocketMessageUpdated(Map<String, dynamic> payload) {
    final threadId = payload['threadId'] as String?;
    if (threadId == null || threadId.isEmpty) return;
    final message = _repo.parseMessage(payload);
    state = applyMessageUpdatedEvent(
      state,
      threadId: threadId,
      message: message,
    );
  }

  /// Applies a live `message:deleted` Socket.IO event (delete for everyone).
  void handleSocketMessageDeleted(Map<String, dynamic> payload) {
    final threadId = payload['threadId'] as String?;
    final messageId = payload['id'] as String?;
    if (threadId == null || messageId == null) return;
    state = applyMessageDeletedEvent(
      state,
      threadId: threadId,
      messageId: messageId,
    );
  }

  /// Applies a live `presence:update` Socket.IO event immediately without
  /// waiting for a full thread list refetch.
  void handlePresenceUpdate(Map<String, dynamic> payload) {
    final userId = payload['id'] as String?;
    if (userId == null || userId.isEmpty) return;

    final rawStatus = payload['status'] as String?;
    final status = switch (rawStatus) {
      'ONLINE' => PresenceStatus.online,
      'AWAY' => PresenceStatus.away,
      'BUSY' => PresenceStatus.busy,
      _ => PresenceStatus.offline,
    };
    final hidden = payload['presenceHidden'] as bool? ?? false;
    final lastSeenRaw = payload['lastSeenAt'] as String?;
    final lastSeenAt =
        lastSeenRaw != null ? DateTime.tryParse(lastSeenRaw)?.toLocal() : null;
    final label = formatLastSeen(status, lastSeenAt, presenceHidden: hidden);

    state = [
      for (final thread in state)
        if (!thread.isGroup && thread.peerUserId == userId)
          thread.copyWith(
            status: status,
            lastSeenAt: lastSeenAt ?? thread.lastSeenAt,
            presenceHidden: hidden,
            lastSeenLabel: label,
          )
        else
          thread,
    ];
  }

  /// Applies a live `message:reactions` Socket.IO event.
  void handleSocketMessageReactions(Map<String, dynamic> payload) {
    final threadId = payload['threadId'] as String?;
    final messageId = payload['messageId'] as String?;
    final raw = payload['reactions'];
    if (threadId == null || messageId == null || raw is! Map) return;
    final reactions = <String, int>{};
    raw.forEach((k, v) {
      if (v is num && v.toInt() > 0) {
        reactions[k.toString()] = v.toInt();
      }
    });
    state = applyMessageReactionsEvent(
      state,
      threadId: threadId,
      messageId: messageId,
      reactions: reactions,
    );
  }

  void markAsRead(String threadId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId) thread.copyWith(unreadCount: 0) else thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.markRead(threadId).catchError((_) {});
    }
  }

  /// Marks every chat thread with unread messages as read.
  int markAllAsRead() {
    final unreadIds = [
      for (final t in state)
        if (t.unreadCount > 0) t.id,
    ];
    if (unreadIds.isEmpty) return 0;
    state = [
      for (final thread in state)
        thread.unreadCount > 0 ? thread.copyWith(unreadCount: 0) : thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      for (final id in unreadIds) {
        _repo.markRead(id).catchError((_) {});
      }
    }
    return unreadIds.length;
  }

  void markAsUnread(String threadId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId) thread.copyWith(unreadCount: 1) else thread,
    ];
  }

  void togglePin(String threadId) {
    final current = state.where((t) => t.id == threadId);
    final next = current.isEmpty ? true : !current.first.isPinned;
    state = [
      for (final thread in state)
        if (thread.id == threadId) thread.copyWith(isPinned: next) else thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.updateFlags(threadId, {'isPinned': next}).catchError((_) {});
    }
  }

  void toggleMute(String threadId) {
    final current = state.where((t) => t.id == threadId);
    final next = current.isEmpty ? true : !current.first.isMuted;
    state = [
      for (final thread in state)
        if (thread.id == threadId) thread.copyWith(isMuted: next) else thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.updateFlags(threadId, {'isMuted': next}).catchError((_) {});
    }
  }

  void toggleArchive(String threadId) {
    final current = state.where((t) => t.id == threadId);
    final next = current.isEmpty ? true : !current.first.isArchived;
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(isArchived: next)
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.updateFlags(threadId, {'isArchived': next}).catchError((_) {});
    }
  }

  void toggleLock(String threadId) {
    final current = state.where((t) => t.id == threadId);
    final next = current.isEmpty ? true : !current.first.isLocked;
    state = [
      for (final thread in state)
        if (thread.id == threadId) thread.copyWith(isLocked: next) else thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.updateFlags(threadId, {'isLocked': next}).catchError((_) {});
    }
  }

  void pinMessage(String threadId, String? messageId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          messageId == null
              ? thread.copyWith(clearPinnedMessage: true)
              : thread.copyWith(pinnedMessageId: messageId)
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo
          .updateFlags(threadId, {'pinnedMessageId': messageId})
          .catchError((_) {});
    }
  }

  void setDisappearingTimer(String threadId, String timer) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(disappearingTimer: timer)
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo
          .updateFlags(threadId, {'disappearingTimer': timer})
          .catchError((_) {});
    }
  }

  void deleteThread(String threadId) {
    state = state.where((t) => t.id != threadId).toList();
    if (ref.read(authTokenProvider) != null) {
      _repo.deleteThread(threadId).catchError((_) {});
    }
  }

  void clearMessages(String threadId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: const [],
            lastMessage: 'Messages cleared',
            unreadCount: 0,
            clearPinnedMessage: true,
          )
        else
          thread,
    ];
  }

  void sendRichMessages(String threadId, List<ChatMessage> messages) {
    if (messages.isEmpty) return;
    final last = messages.last;
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            lastMessage: last.previewSnippet,
            timeLabel: last.timeLabel,
            unreadCount: 0,
            messages: [...thread.messages, ...messages],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      // Send sequentially so order is preserved in MySQL & Socket.IO.
      Future(() async {
        for (final message in messages) {
          try {
            final saved = await _repo.sendMessage(threadId, message);
            state = [
              for (final t in state)
                if (t.id == threadId)
                  t.copyWith(
                    messages: [
                      for (final m in t.messages)
                        if (m.id == message.id) saved else m,
                    ],
                  )
                else
                  t,
            ];
          } catch (_) {}
        }
      });
    }
  }

  void sendRichMessage(String threadId, ChatMessage message) =>
      sendRichMessages(threadId, [message]);

  void sendMessage(
    String threadId,
    String text, {
    ReplyPreview? replyTo,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final message = ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: trimmed,
      timeLabel: formatTimeOfDay(DateTime.now()),
      isOutgoing: true,
      deliveryStatus: MessageDeliveryStatus.sending,
      replyTo: replyTo,
    );
    sendRichMessage(threadId, message);
  }

  void broadcastMessage(List<String> contactIds, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (ref.read(authTokenProvider) != null) {
      _repo.broadcast(contactIds, trimmed).then((_) => refresh()).catchError((_) {});
    }
  }

  void votePoll(String threadId, String messageId, String optionId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: [
              for (final msg in thread.messages)
                if (msg.id == messageId && msg.pollInfo != null)
                  msg.copyWith(
                    pollInfo: _applyPollVote(msg.pollInfo!, optionId),
                  )
                else
                  msg,
            ],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.votePoll(threadId, messageId, optionId).catchError((_) {});
    }
  }

  PollInfo _applyPollVote(PollInfo poll, String optionId) {
    final updatedOptions = poll.options.map((opt) {
      if (opt.id == optionId) {
        final nextVoted = !opt.votedByMe;
        return opt.copyWith(
          votedByMe: nextVoted,
          votes: (opt.votes + (nextVoted ? 1 : -1)).clamp(0, 9999),
        );
      }
      if (!poll.allowMultiple && opt.votedByMe) {
        return opt.copyWith(
          votedByMe: false,
          votes: (opt.votes - 1).clamp(0, 9999),
        );
      }
      return opt;
    }).toList();
    return poll.copyWith(options: updatedOptions);
  }

  void rsvpEvent(String threadId, String messageId, EventRsvp rsvp) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: [
              for (final msg in thread.messages)
                if (msg.id == messageId && msg.eventInfo != null)
                  msg.copyWith(eventInfo: _applyRsvp(msg.eventInfo!, rsvp))
                else
                  msg,
            ],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.rsvpEvent(threadId, messageId, rsvp).catchError((_) {});
    }
  }

  EventInfo _applyRsvp(EventInfo event, EventRsvp next) {
    var count = event.goingCount;
    if (event.myRsvp == EventRsvp.going && next != EventRsvp.going) {
      count = (count - 1).clamp(0, 9999);
    } else if (event.myRsvp != EventRsvp.going && next == EventRsvp.going) {
      count++;
    }
    return event.copyWith(myRsvp: next, goingCount: count);
  }

  void toggleReaction(String threadId, String messageId, String emoji) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: [
              for (final msg in thread.messages)
                if (msg.id == messageId) _applyReaction(msg, emoji) else msg,
            ],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.toggleReaction(threadId, messageId, emoji).catchError((_) {});
    }
  }

  ChatMessage _applyReaction(ChatMessage msg, String emoji) {
    final next = Map<String, int>.from(msg.reactions);
    if (next.containsKey(emoji)) {
      final count = next[emoji]! - 1;
      if (count <= 0) {
        next.remove(emoji);
      } else {
        next[emoji] = count;
      }
    } else {
      next[emoji] = 1;
    }
    return msg.copyWith(reactions: next);
  }

  void toggleStar(String threadId, String messageId) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: [
              for (final msg in thread.messages)
                if (msg.id == messageId)
                  msg.copyWith(isStarred: !msg.isStarred)
                else
                  msg,
            ],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.toggleStar(threadId, messageId).catchError((_) {});
    }
  }

  void editMessage(String threadId, String messageId, String newText) {
    final trimmed = newText.trim();
    if (trimmed.isEmpty) return;
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            messages: [
              for (final msg in thread.messages)
                if (msg.id == messageId)
                  msg.copyWith(text: trimmed, isEdited: true)
                else
                  msg,
            ],
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo.editMessage(threadId, messageId, trimmed).catchError((_) {});
    }
  }

  void deleteMessage(
    String threadId,
    String messageId, {
    bool forEveryone = true,
  }) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            clearPinnedMessage: thread.pinnedMessageId == messageId,
            messages: forEveryone
                ? [
                    for (final msg in thread.messages)
                      if (msg.id == messageId)
                        msg.copyWith(
                          text: 'This message was deleted',
                          isDeleted: true,
                          reactions: const {},
                          isStarred: false,
                        )
                      else
                        msg,
                  ]
                : thread.messages.where((m) => m.id != messageId).toList(),
          )
        else
          thread,
    ];
    if (ref.read(authTokenProvider) != null) {
      _repo
          .deleteMessage(threadId, messageId, forEveryone: forEveryone)
          .catchError((_) {});
    }
  }

  void forwardMessage(String targetThreadId, ChatMessage original) {
    final forwarded = ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: original.text,
      timeLabel: formatTimeOfDay(DateTime.now()),
      isOutgoing: true,
      type: original.type,
      deliveryStatus: MessageDeliveryStatus.delivered,
      imageAsset: original.imageAsset,
      audioDurationSeconds: original.audioDurationSeconds,
      videoDurationLabel: original.videoDurationLabel,
      documentInfo: original.documentInfo,
      locationInfo: original.locationInfo,
      contactInfo: original.contactInfo,
      pollInfo: original.pollInfo,
      eventInfo: original.eventInfo,
      stickerEmoji: original.stickerEmoji,
      stickerLabel: original.stickerLabel,
    );
    sendRichMessage(targetThreadId, forwarded);
  }

  ChatThread ensureThreadForContact({
    required String id,
    required String name,
    String? avatarPath,
    PresenceStatus status = PresenceStatus.online,
  }) {
    final existing = state.where((t) => t.id == id);
    if (existing.isNotEmpty) return existing.first;

    final newThread = ChatThread(
      id: id,
      name: name,
      avatarPath: avatarPath,
      initials: _initials(name),
      lastMessage: 'Start a conversation',
      timeLabel: 'Now',
      status: status,
      lastSeenLabel: status.label,
      messages: const [],
    );
    state = [newThread, ...state];
    if (ref.read(authTokenProvider) != null) {
      _repo.createDirectChat(id).then((_) => refresh()).catchError((_) {});
    }
    return newThread;
  }

  ChatThread createGroup({
    required String name,
    required List<String> members,
  }) {
    final id = 'group-${DateTime.now().millisecondsSinceEpoch}';
    final group = ChatThread(
      id: id,
      name: name.trim().isEmpty ? 'New Group' : name.trim(),
      initials: _initials(name),
      lastMessage: 'Group created with ${members.length} members',
      timeLabel: formatTimeOfDay(DateTime.now()),
      isGroup: true,
      groupMembers: [...members, 'You'],
      lastSeenLabel: '${members.length + 1} participants',
      status: PresenceStatus.online,
      messages: const [],
    );
    state = [group, ...state];
    if (ref.read(authTokenProvider) != null) {
      _repo.createGroup(name, members).then((_) => refresh()).catchError((_) {});
    }
    return group;
  }

  void updateLocationMessage(
    String threadId,
    String messageId,
    SharedLocationInfo locationInfo,
  ) {
    state = [
      for (final thread in state)
        if (thread.id == threadId)
          thread.copyWith(
            lastMessage: '📍 ${locationInfo.placeName}',
            messages: [
              for (final m in thread.messages)
                if (m.id == messageId)
                  m.copyWith(locationInfo: locationInfo)
                else
                  m,
            ],
          )
        else
          thread,
    ];
  }

  String _initials(String name) {
    final parts = name.trim().split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'G';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

final chatsProvider = NotifierProvider<ChatsNotifier, List<ChatThread>>(
  ChatsNotifier.new,
);
