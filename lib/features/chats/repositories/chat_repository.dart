import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';

/// Backend API repository replacing all static chat fixtures.
/// Connects directly to `/api/chats/**` on the Node/Express/Prisma server.
class ChatRepository {
  ChatRepository(this._api);

  final ApiClient _api;

  Future<List<dynamic>> fetchThreadsRaw() async {
    final json = await _api.get('/chats');
    return (json['chats'] as List<dynamic>? ?? []);
  }

  List<ChatThread> parseThreads(List<dynamic> rawList) => rawList
      .map((e) => _parseThread(e as Map<String, dynamic>))
      .toList();

  Future<List<ChatThread>> fetchThreads() async =>
      parseThreads(await fetchThreadsRaw());

  Future<List<dynamic>> fetchMessagesRaw(String threadId) async {
    final json = await _api.get('/chats/$threadId/messages');
    return (json['messages'] as List<dynamic>? ?? []);
  }

  List<ChatMessage> parseMessages(List<dynamic> rawList) => rawList
      .map((e) => parseMessage(e as Map<String, dynamic>))
      .toList();

  Future<List<ChatMessage>> fetchMessages(String threadId) async =>
      parseMessages(await fetchMessagesRaw(threadId));

  Future<ChatMessage> sendMessage(String threadId, ChatMessage msg) async {
    final json = await _api.post('/chats/$threadId/messages', body: {
      'type': _encodeType(msg.type),
      'text': msg.text,
      if (msg.imageAsset != null)
        'mediaUrl': msg.imageAsset
      else if (msg.documentInfo?.filePath != null)
        'mediaUrl': msg.documentInfo!.filePath,
      if (msg.audioDurationSeconds != null)
        'audioDurationSeconds': msg.audioDurationSeconds,
      if (msg.videoDurationLabel != null)
        'videoDurationLabel': msg.videoDurationLabel,
      if (msg.documentInfo != null) ...{
        'documentName': msg.documentInfo!.fileName,
        'documentSize': msg.documentInfo!.sizeLabel,
        'documentExt': msg.documentInfo!.extension,
      },
      if (msg.locationInfo != null) ...{
        'locationPlace': msg.locationInfo!.placeName,
        'locationAddress': msg.locationInfo!.address,
        'locationCoords': msg.locationInfo!.coordinates,
      },
      if (msg.contactInfo != null) ...{
        'sharedContactId': msg.contactInfo!.contactId,
        'sharedContactName': msg.contactInfo!.name,
        'sharedContactPhone': msg.contactInfo!.phone,
      },
      if (msg.pollInfo != null)
        'pollData': {
          'question': msg.pollInfo!.question,
          'allowMultiple': msg.pollInfo!.allowMultiple,
          'options': msg.pollInfo!.options
              .map((o) => {'id': o.id, 'label': o.label})
              .toList(),
        },
      if (msg.eventInfo != null)
        'eventData': {
          'title': msg.eventInfo!.title,
          'dateLabel': msg.eventInfo!.dateLabel,
          'location': msg.eventInfo!.location,
        },
      if (msg.stickerEmoji != null) 'stickerEmoji': msg.stickerEmoji,
      if (msg.stickerLabel != null) 'stickerLabel': msg.stickerLabel,
      if (msg.replyTo != null) 'replyToId': msg.replyTo!.messageId,
    });
    return parseMessage(json['message'] as Map<String, dynamic>);
  }

  Future<String> createDirectChat(String contactId) async {
    final json = await _api.post('/chats/direct', body: {
      'contactId': contactId,
    });
    return json['threadId'] as String;
  }

  Future<String> createGroup(String name, List<String> memberIds) async {
    final json = await _api.post('/chats/group', body: {
      'name': name,
      'memberIds': memberIds,
    });
    final thread = json['thread'] as Map<String, dynamic>;
    return thread['id'] as String;
  }

  Future<void> markRead(String threadId) => _api.post('/chats/$threadId/read');

  Future<void> updateFlags(String threadId, Map<String, dynamic> flags) =>
      _api.patch('/chats/$threadId/flags', body: flags);

  Future<void> deleteThread(String threadId) => _api.delete('/chats/$threadId');

  Future<void> editMessage(String threadId, String messageId, String text) =>
      _api.patch('/chats/$threadId/messages/$messageId', body: {'text': text});

  Future<void> deleteMessage(
    String threadId,
    String messageId, {
    bool forEveryone = true,
  }) =>
      _api.delete(
        '/chats/$threadId/messages/$messageId',
        query: {'scope': forEveryone ? 'everyone' : 'me'},
      );

  Future<void> toggleReaction(String threadId, String messageId, String emoji) =>
      _api.post(
        '/chats/$threadId/messages/$messageId/reactions',
        body: {'emoji': emoji},
      );

  Future<void> toggleStar(String threadId, String messageId) =>
      _api.post('/chats/$threadId/messages/$messageId/star');

  Future<void> votePoll(String threadId, String messageId, String optionId) =>
      _api.post(
        '/chats/$threadId/messages/$messageId/vote',
        body: {'optionId': optionId},
      );

  Future<void> rsvpEvent(
    String threadId,
    String messageId,
    EventRsvp rsvp,
  ) =>
      _api.post(
        '/chats/$threadId/messages/$messageId/rsvp',
        body: {'rsvp': rsvp.name},
      );

  Future<void> forwardMessage(
    String sourceThreadId,
    String messageId,
    String targetThreadId,
  ) =>
      _api.post(
        '/chats/$sourceThreadId/messages/$messageId/forward',
        body: {'targetThreadId': targetThreadId},
      );

  Future<void> broadcast(List<String> recipientContactIds, String text) =>
      _api.post('/chats/broadcast', body: {
        'recipientContactIds': recipientContactIds,
        'text': text,
      });

  ChatThread _parseThread(Map<String, dynamic> map) {
    final lastRaw = map['lastMessage'] as Map<String, dynamic>?;
    final lastMsg = lastRaw == null ? null : parseMessage(lastRaw);
    final isGroup = map['isGroup'] as bool? ?? false;
    final status = _parsePresence(map['status'] as String?);
    final lastSeenRaw = map['lastSeenAt'] as String?;
    final lastSeenAt =
        lastSeenRaw != null ? DateTime.tryParse(lastSeenRaw)?.toLocal() : null;
    final presenceHidden = map['presenceHidden'] as bool? ?? false;
    final groupMembers = ((map['groupMembers'] as List<dynamic>?) ?? [])
        .map((e) => e.toString())
        .toList();
    final lastSeenLabel = isGroup
        ? (groupMembers.isNotEmpty
            ? '${groupMembers.length} participants'
            : 'Group chat')
        : formatLastSeen(
            status,
            lastSeenAt,
            presenceHidden: presenceHidden,
          );

    return ChatThread(
      id: map['id'] as String,
      name: map['name'] as String? ?? 'Chat',
      peerUserId: map['peerUserId'] as String?,
      peerPhone: map['peerPhone'] as String?,
      initials: map['initials'] as String?,
      avatarPath: map['avatarUrl'] as String?,
      lastMessage: lastMsg?.previewSnippet ?? 'No messages yet',
      timeLabel: lastMsg?.timeLabel ?? '',
      messages: lastMsg == null ? const [] : [lastMsg],
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
      status: status,
      lastSeenAt: lastSeenAt,
      presenceHidden: presenceHidden,
      lastSeenLabel: lastSeenLabel,
      isPinned: map['isPinned'] as bool? ?? false,
      isMuted: map['isMuted'] as bool? ?? false,
      isArchived: map['isArchived'] as bool? ?? false,
      isLocked: map['isLocked'] as bool? ?? false,
      isGroup: isGroup,
      pinnedMessageId: map['pinnedMessageId'] as String?,
      disappearingTimer: map['disappearingTimer'] as String? ?? 'Off',
      groupMembers: groupMembers,
    );
  }

  ChatMessage parseMessage(Map<String, dynamic> map) {
    final createdRaw = map['createdAt'] as String?;
    final dt = createdRaw == null
        ? DateTime.now()
        : (DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now());
    final rawReactions = (map['reactions'] as Map<String, dynamic>?) ?? {};
    final reactions = rawReactions.map(
      (k, v) => MapEntry(k, (v as num).toInt()),
    );

    final pollRaw = map['pollData'] as Map<String, dynamic>?;
    final eventRaw = map['eventData'] as Map<String, dynamic>?;
    final replyRaw = map['replyTo'] as Map<String, dynamic>?;

    return ChatMessage(
      id: map['id'] as String,
      text: map['text'] as String? ?? '',
      timeLabel: formatTimeOfDay(dt),
      isOutgoing: map['isOutgoing'] as bool? ?? false,
      type: _parseType(map['type'] as String?),
      deliveryStatus: _parseDelivery(map['deliveryStatus'] as String?),
      imageAsset: map['mediaUrl'] as String?,
      audioDurationSeconds: (map['audioDurationSeconds'] as num?)?.toInt(),
      videoDurationLabel: map['videoDurationLabel'] as String?,
      documentInfo: map['documentName'] != null
          ? SharedDocumentInfo(
              fileName: map['documentName'] as String,
              sizeLabel: map['documentSize'] as String? ?? '',
              extension: map['documentExt'] as String? ?? 'FILE',
              filePath: map['mediaUrl'] as String?,
            )
          : null,
      locationInfo: map['locationPlace'] != null
          ? SharedLocationInfo(
              placeName: map['locationPlace'] as String,
              address: map['locationAddress'] as String? ?? '',
              coordinates: map['locationCoords'] as String? ?? '',
            )
          : null,
      contactInfo: map['sharedContactName'] != null
          ? SharedContactInfo(
              contactId: map['sharedContactId'] as String? ?? '',
              name: map['sharedContactName'] as String,
              phone: map['sharedContactPhone'] as String? ?? '',
            )
          : null,
      pollInfo: pollRaw == null
          ? null
          : PollInfo(
              question: pollRaw['question'] as String? ?? '',
              allowMultiple: pollRaw['allowMultiple'] as bool? ?? true,
              options: ((pollRaw['options'] as List<dynamic>?) ?? []).map((o) {
                final m = o as Map<String, dynamic>;
                final voters = (m['voterIds'] as List<dynamic>?) ?? [];
                return PollOption(
                  id: m['id'] as String,
                  label: m['label'] as String,
                  votes: voters.length,
                );
              }).toList(),
            ),
      eventInfo: eventRaw == null
          ? null
          : EventInfo(
              title: eventRaw['title'] as String? ?? '',
              dateLabel: eventRaw['dateLabel'] as String? ?? '',
              location: eventRaw['location'] as String? ?? '',
              goingCount: (eventRaw['goingCount'] as num?)?.toInt() ?? 0,
            ),
      stickerEmoji: map['stickerEmoji'] as String?,
      stickerLabel: map['stickerLabel'] as String?,
      replyTo: replyRaw == null
          ? null
          : ReplyPreview(
              messageId: replyRaw['messageId'] as String,
              senderName: replyRaw['senderName'] as String,
              snippet: replyRaw['snippet'] as String,
            ),
      reactions: reactions,
      isStarred: map['isStarred'] as bool? ?? false,
      isEdited: map['isEdited'] as bool? ?? false,
      isDeleted: map['isDeleted'] as bool? ?? false,
    );
  }

  String _encodeType(MessageType t) => switch (t) {
        MessageType.text => 'TEXT',
        MessageType.image => 'IMAGE',
        MessageType.video => 'VIDEO',
        MessageType.audio => 'AUDIO',
        MessageType.document => 'DOCUMENT',
        MessageType.location => 'LOCATION',
        MessageType.contactCard => 'CONTACT_CARD',
        MessageType.poll => 'POLL',
        MessageType.event => 'EVENT',
        MessageType.sticker => 'STICKER',
        MessageType.gif => 'GIF',
      };

  MessageType _parseType(String? raw) => switch (raw) {
        'IMAGE' => MessageType.image,
        'VIDEO' => MessageType.video,
        'AUDIO' => MessageType.audio,
        'DOCUMENT' => MessageType.document,
        'LOCATION' => MessageType.location,
        'CONTACT_CARD' => MessageType.contactCard,
        'POLL' => MessageType.poll,
        'EVENT' => MessageType.event,
        'STICKER' => MessageType.sticker,
        'GIF' => MessageType.gif,
        _ => MessageType.text,
      };

  MessageDeliveryStatus _parseDelivery(String? raw) => switch (raw) {
        'SENDING' => MessageDeliveryStatus.sending,
        'SENT' => MessageDeliveryStatus.sent,
        'READ' => MessageDeliveryStatus.read,
        _ => MessageDeliveryStatus.delivered,
      };

  PresenceStatus _parsePresence(String? raw) => switch (raw) {
        'ONLINE' => PresenceStatus.online,
        'AWAY' => PresenceStatus.away,
        'BUSY' => PresenceStatus.busy,
        _ => PresenceStatus.offline,
      };
}
