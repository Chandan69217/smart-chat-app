import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat/core/utils/app_formatters.dart';

void main() {
  final now = DateTime(2026, 12, 28, 14, 30); // Mon, Dec 28, 2026 2:30 PM

  group('formatLastSeen', () {
    test('returns active presence labels when online, away, or busy', () {
      expect(formatLastSeen(PresenceStatus.online, null, now: now), 'Online');
      expect(
        formatLastSeen(PresenceStatus.online, DateTime(2026, 12, 1), now: now),
        'Online',
      );
      expect(formatLastSeen(PresenceStatus.away, null, now: now), 'Away');
      expect(formatLastSeen(PresenceStatus.busy, null, now: now), 'Busy');
    });

    test('returns Offline when hidden or timestamp is missing', () {
      expect(
        formatLastSeen(
          PresenceStatus.online,
          now,
          presenceHidden: true,
          now: now,
        ),
        'Offline',
      );
      expect(formatLastSeen(PresenceStatus.offline, null, now: now), 'Offline');
    });

    test('formats today and yesterday with exact clock time', () {
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2026, 12, 28, 9, 5),
          now: now,
        ),
        'last seen today at 9:05 AM',
      );
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2026, 12, 27, 21, 10),
          now: now,
        ),
        'last seen yesterday at 9:10 PM',
      );
    });

    test('formats 2–6 days ago with weekday and time', () {
      // Dec 25, 2026 is Friday
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2026, 12, 25, 16, 20),
          now: now,
        ),
        'last seen Fri at 4:20 PM',
      );
    });

    test('formats 1 week or older with calendar date', () {
      // Exactly 7 days ago (same year)
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2026, 12, 21, 11, 45),
          now: now,
        ),
        'last seen 21 Dec at 11:45 AM',
      );
      // Over a month ago (same year)
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2026, 11, 14, 16, 5),
          now: now,
        ),
        'last seen 14 Nov at 4:05 PM',
      );
      // Previous year
      expect(
        formatLastSeen(
          PresenceStatus.offline,
          DateTime(2025, 12, 14, 16, 5),
          now: now,
        ),
        'last seen 14 Dec 2025',
      );
    });
  });
}
