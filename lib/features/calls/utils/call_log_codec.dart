import '../models/call_record.dart';

/// Parsed call-log payload embedded inside a chat message.
class CallLogEntry {
  const CallLogEntry({
    required this.isVideo,
    required this.direction,
    required this.detail,
  });

  final bool isVideo;
  final CallDirection direction;
  final String detail;

  /// Returns a copy adjusted to the viewer's perspective from the single shared
  /// chat message (`isOutgoing == true` means the viewer placed the call).
  CallLogEntry forViewer({required bool isOutgoing}) {
    final effectiveDirection = isOutgoing
        ? CallDirection.outgoing
        : (direction == CallDirection.missed
            ? CallDirection.missed
            : CallDirection.incoming);
    return CallLogEntry(
      isVideo: isVideo,
      direction: effectiveDirection,
      detail: detail,
    );
  }

  bool get isMissed => direction == CallDirection.missed;

  String get title {
    final kind = isVideo ? 'video call' : 'voice call';
    return switch (direction) {
      CallDirection.incoming => 'Incoming $kind',
      CallDirection.outgoing => 'Outgoing $kind',
      CallDirection.missed => 'Missed $kind',
    };
  }

  String get subtitle {
    if (detail.trim().isNotEmpty) return detail.trim();
    return switch (direction) {
      CallDirection.missed => 'Tap to call back',
      CallDirection.incoming => 'Answered',
      CallDirection.outgoing => 'Ended',
    };
  }

  String get previewSnippet {
    final emoji = isVideo ? '📹' : '📞';
    return detail.trim().isNotEmpty ? '$emoji $title · $detail' : '$emoji $title';
  }
}

/// Encodes and decodes WhatsApp-style in-chat call log messages using standard
/// text storage (works across backend, reloads & search with zero DB migration).
abstract final class CallLogCodec {
  static const String prefix = '[CANDY_CALL]|';

  static bool isCallLog(String text) => text.startsWith(prefix);

  static String encode({
    required bool isVideo,
    required CallDirection direction,
    String? durationLabel,
    String? statusLabel,
  }) {
    final kind = isVideo ? 'video' : 'audio';
    final dir = switch (direction) {
      CallDirection.incoming => 'incoming',
      CallDirection.missed => 'missed',
      CallDirection.outgoing => 'outgoing',
    };
    final detail = (durationLabel != null && durationLabel.trim().isNotEmpty)
        ? durationLabel.trim()
        : (statusLabel ?? '').replaceAll('|', ' ').trim();
    return '$prefix$kind|$dir|$detail';
  }

  static CallLogEntry? tryDecode(String text) {
    if (!isCallLog(text)) return null;
    final parts = text.split('|');
    if (parts.length < 3) return null;

    final isVideo = parts[1] == 'video';
    final direction = switch (parts[2]) {
      'incoming' => CallDirection.incoming,
      'missed' => CallDirection.missed,
      _ => CallDirection.outgoing,
    };
    final detail = parts.length >= 4 ? parts.sublist(3).join('|') : '';
    return CallLogEntry(
      isVideo: isVideo,
      direction: direction,
      detail: detail,
    );
  }
}
