enum CallDirection { incoming, outgoing, missed }

class CallRecord {
  const CallRecord({
    required this.id,
    required this.contactId,
    required this.contactName,
    required this.avatarPath,
    required this.timeLabel,
    required this.isVideo,
    required this.direction,
    this.durationLabel,
    this.timestamp,
  });

  final String id;
  final String contactId;
  final String contactName;
  final String avatarPath;
  final String timeLabel;
  final bool isVideo;
  final CallDirection direction;
  final String? durationLabel;
  final DateTime? timestamp;

  bool get isMissed => direction == CallDirection.missed;
}
