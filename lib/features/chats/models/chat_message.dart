import '../../calls/utils/call_log_codec.dart';

enum MessageType {
  text,
  image,
  video,
  audio,
  document,
  location,
  contactCard,
  poll,
  event,
  sticker,
  gif,
}

enum MessageDeliveryStatus {
  sending,
  sent,
  delivered,
  read,
}

enum EventRsvp { none, going, maybe, cantGo }

class ReplyPreview {
  const ReplyPreview({
    required this.messageId,
    required this.senderName,
    required this.snippet,
  });

  final String messageId;
  final String senderName;
  final String snippet;
}

class SharedDocumentInfo {
  const SharedDocumentInfo({
    required this.fileName,
    required this.sizeLabel,
    required this.extension,
    this.filePath,
  });

  final String fileName;
  final String sizeLabel;
  final String extension;
  final String? filePath;
}

class SharedLocationInfo {
  const SharedLocationInfo({
    required this.placeName,
    required this.address,
    required this.coordinates,
  });

  final String placeName;
  final String address;
  final String coordinates;
}

class SharedContactInfo {
  const SharedContactInfo({
    required this.contactId,
    required this.name,
    required this.phone,
    this.avatarPath,
  });

  final String contactId;
  final String name;
  final String phone;
  final String? avatarPath;
}

class PollOption {
  const PollOption({
    required this.id,
    required this.label,
    this.votes = 0,
    this.votedByMe = false,
  });

  final String id;
  final String label;
  final int votes;
  final bool votedByMe;

  PollOption copyWith({int? votes, bool? votedByMe}) {
    return PollOption(
      id: id,
      label: label,
      votes: votes ?? this.votes,
      votedByMe: votedByMe ?? this.votedByMe,
    );
  }
}

class PollInfo {
  const PollInfo({
    required this.question,
    required this.options,
    this.allowMultiple = true,
  });

  final String question;
  final List<PollOption> options;
  final bool allowMultiple;

  int get totalVotes => options.fold(0, (sum, o) => sum + o.votes);

  PollInfo copyWith({List<PollOption>? options}) {
    return PollInfo(
      question: question,
      options: options ?? this.options,
      allowMultiple: allowMultiple,
    );
  }
}

class EventInfo {
  const EventInfo({
    required this.title,
    required this.dateLabel,
    required this.location,
    this.myRsvp = EventRsvp.none,
    this.goingCount = 1,
  });

  final String title;
  final String dateLabel;
  final String location;
  final EventRsvp myRsvp;
  final int goingCount;

  EventInfo copyWith({EventRsvp? myRsvp, int? goingCount}) {
    return EventInfo(
      title: title,
      dateLabel: dateLabel,
      location: location,
      myRsvp: myRsvp ?? this.myRsvp,
      goingCount: goingCount ?? this.goingCount,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.timeLabel,
    required this.isOutgoing,
    this.type = MessageType.text,
    this.deliveryStatus = MessageDeliveryStatus.delivered,
    this.imageAsset,
    this.audioDurationSeconds,
    this.videoDurationLabel,
    this.documentInfo,
    this.locationInfo,
    this.contactInfo,
    this.pollInfo,
    this.eventInfo,
    this.stickerEmoji,
    this.stickerLabel,
    this.replyTo,
    this.reactions = const {},
    this.isStarred = false,
    this.isEdited = false,
    this.isDeleted = false,
  });

  final String id;
  final String text;
  final String timeLabel;
  final bool isOutgoing;
  final MessageType type;
  final MessageDeliveryStatus deliveryStatus;
  final String? imageAsset;
  final int? audioDurationSeconds;
  final String? videoDurationLabel;
  final SharedDocumentInfo? documentInfo;
  final SharedLocationInfo? locationInfo;
  final SharedContactInfo? contactInfo;
  final PollInfo? pollInfo;
  final EventInfo? eventInfo;
  final String? stickerEmoji;
  final String? stickerLabel;
  final ReplyPreview? replyTo;

  /// Map of emoji -> count (local reactions).
  final Map<String, int> reactions;
  final bool isStarred;
  final bool isEdited;
  final bool isDeleted;

  bool get isRead => deliveryStatus == MessageDeliveryStatus.read;

  String get previewSnippet {
    if (isDeleted) return 'This message was deleted';
    return switch (type) {
      MessageType.text => CallLogCodec.tryDecode(text)?.previewSnippet ?? text,
      MessageType.image => text.isNotEmpty ? '📷 $text' : '📷 Photo',
      MessageType.video => text.isNotEmpty
          ? '🎥 $text'
          : '🎥 Video (${videoDurationLabel ?? "0:15"})',
      MessageType.audio =>
        '🎤 Voice message (${_formatSecs(audioDurationSeconds ?? 8)})',
      MessageType.document => '📄 ${documentInfo?.fileName ?? "Document"}',
      MessageType.location => '📍 ${locationInfo?.placeName ?? "Location"}',
      MessageType.contactCard => '👤 ${contactInfo?.name ?? "Contact"}',
      MessageType.poll => '📊 Poll: ${pollInfo?.question ?? "Vote"}',
      MessageType.event => '📅 Event: ${eventInfo?.title ?? "Event"}',
      MessageType.sticker => '${stickerEmoji ?? "🎉"} Sticker',
      MessageType.gif => 'GIF · ${stickerLabel ?? "Candy Pop"}',
    };
  }

  static String _formatSecs(int total) {
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  ChatMessage copyWith({
    String? text,
    MessageDeliveryStatus? deliveryStatus,
    SharedLocationInfo? locationInfo,
    PollInfo? pollInfo,
    EventInfo? eventInfo,
    Map<String, int>? reactions,
    bool? isStarred,
    bool? isEdited,
    bool? isDeleted,
  }) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      timeLabel: timeLabel,
      isOutgoing: isOutgoing,
      type: type,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      imageAsset: imageAsset,
      audioDurationSeconds: audioDurationSeconds,
      videoDurationLabel: videoDurationLabel,
      documentInfo: documentInfo,
      locationInfo: locationInfo ?? this.locationInfo,
      contactInfo: contactInfo,
      pollInfo: pollInfo ?? this.pollInfo,
      eventInfo: eventInfo ?? this.eventInfo,
      stickerEmoji: stickerEmoji,
      stickerLabel: stickerLabel,
      replyTo: replyTo,
      reactions: reactions ?? this.reactions,
      isStarred: isStarred ?? this.isStarred,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }
}
