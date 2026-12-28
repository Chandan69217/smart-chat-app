import '../../../core/utils/app_formatters.dart';
import 'chat_message.dart';

class ChatThread {
  const ChatThread({
    required this.id,
    required this.name,
    required this.lastMessage,
    required this.timeLabel,
    required this.messages,
    this.peerUserId,
    this.peerPhone,
    this.avatarPath,
    this.initials,
    this.senderPrefix,
    this.unreadCount = 0,
    this.status,
    this.lastSeenAt,
    this.presenceHidden = false,
    this.lastSeenLabel = 'Offline',
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.isLocked = false,
    this.pinnedMessageId,
    this.disappearingTimer = 'Off',
    this.isGroup = false,
    this.groupMembers = const [],
    this.isTyping = false,
  });

  final String id;
  final String name;
  final String lastMessage;
  final String timeLabel;
  final List<ChatMessage> messages;
  final String? peerUserId;
  final String? peerPhone;
  final String? avatarPath;
  final String? initials;
  final String? senderPrefix;
  final int unreadCount;
  final PresenceStatus? status;
  final DateTime? lastSeenAt;
  final bool presenceHidden;
  final String lastSeenLabel;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final bool isLocked;
  final String? pinnedMessageId;
  final String disappearingTimer;
  final bool isGroup;
  final List<String> groupMembers;
  final bool isTyping;

  bool get hasStarredMessages => messages.any((m) => m.isStarred && !m.isDeleted);

  ChatThread copyWith({
    String? name,
    String? lastMessage,
    String? timeLabel,
    List<ChatMessage>? messages,
    int? unreadCount,
    PresenceStatus? status,
    DateTime? lastSeenAt,
    bool? presenceHidden,
    String? lastSeenLabel,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
    bool? isLocked,
    String? pinnedMessageId,
    bool clearPinnedMessage = false,
    String? disappearingTimer,
    bool? isTyping,
    List<String>? groupMembers,
  }) {
    return ChatThread(
      id: id,
      name: name ?? this.name,
      lastMessage: lastMessage ?? this.lastMessage,
      timeLabel: timeLabel ?? this.timeLabel,
      messages: messages ?? this.messages,
      peerUserId: peerUserId,
      peerPhone: peerPhone,
      avatarPath: avatarPath,
      initials: initials,
      senderPrefix: senderPrefix,
      unreadCount: unreadCount ?? this.unreadCount,
      status: status ?? this.status,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      presenceHidden: presenceHidden ?? this.presenceHidden,
      lastSeenLabel: lastSeenLabel ?? this.lastSeenLabel,
      isPinned: isPinned ?? this.isPinned,
      isMuted: isMuted ?? this.isMuted,
      isArchived: isArchived ?? this.isArchived,
      isLocked: isLocked ?? this.isLocked,
      pinnedMessageId:
          clearPinnedMessage ? null : (pinnedMessageId ?? this.pinnedMessageId),
      disappearingTimer: disappearingTimer ?? this.disappearingTimer,
      isGroup: isGroup,
      groupMembers: groupMembers ?? this.groupMembers,
      isTyping: isTyping ?? this.isTyping,
    );
  }
}
