import 'package:flutter/material.dart';

enum PresenceStatus { online, away, busy, offline }

extension PresenceStatusX on PresenceStatus {
  String get label => switch (this) {
    PresenceStatus.online => 'Online',
    PresenceStatus.away => 'Away',
    PresenceStatus.busy => 'Busy',
    PresenceStatus.offline => 'Offline',
  };
}

String formatTimeOfDay(DateTime dateTime) {
  final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final minute = dateTime.minute.toString().padLeft(2, '0');
  final period = dateTime.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

/// Formats a user's live presence or last-seen timestamp like WhatsApp:
/// - Online / Away / Busy when active
/// - Hidden -> "Offline" (respects `lastSeenVisibility`)
/// - Same day -> "last seen today at 2:35 PM"
/// - Yesterday -> "last seen yesterday at 9:10 PM"
/// - 2–6 days ago -> "last seen Mon at 4:20 PM"
/// - >= 7 days (over 1 week) -> "last seen 14 Dec at 4:20 PM"
///   (or "last seen 14 Dec 2025" when from a previous year)
String formatLastSeen(
  PresenceStatus? status,
  DateTime? lastSeenAt, {
  bool presenceHidden = false,
  DateTime? now,
}) {
  if (presenceHidden) return 'Offline';
  if (status == PresenceStatus.online) return 'Online';
  if (status == PresenceStatus.away) return 'Away';
  if (status == PresenceStatus.busy) return 'Busy';
  if (lastSeenAt == null) return 'Offline';

  final current = (now ?? DateTime.now()).toLocal();
  final seen = lastSeenAt.toLocal();
  final todayStart = DateTime(current.year, current.month, current.day);
  final seenStart = DateTime(seen.year, seen.month, seen.day);
  final dayDiff = todayStart.difference(seenStart).inDays;
  final timeStr = formatTimeOfDay(seen);

  if (dayDiff <= 0) {
    return 'last seen today at $timeStr';
  }
  if (dayDiff == 1) {
    return 'last seen yesterday at $timeStr';
  }

  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  if (dayDiff < 7) {
    final dayName = weekdays[(seen.weekday - 1).clamp(0, 6)];
    return 'last seen $dayName at $timeStr';
  }

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final monthName = months[(seen.month - 1).clamp(0, 11)];
  if (seen.year == current.year) {
    return 'last seen ${seen.day} $monthName at $timeStr';
  }
  return 'last seen ${seen.day} $monthName ${seen.year}';
}

String formatCountdown(int totalSeconds) {
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final theme = Theme.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError
            ? theme.colorScheme.error
            : theme.colorScheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
}
