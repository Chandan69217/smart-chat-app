/// Single source of truth for disappearing message timer options across
/// Flutter and the Node/Prisma backend (`DISAPPEARING_TIMER_VALUES`).
const List<String> kDisappearingTimerValues = ['Off', '24h', '7d', '90d'];

String disappearingTimerLabel(String value) => switch (value) {
      '24h' => '24 hours',
      '7d' => '7 days',
      '90d' => '90 days',
      _ => 'Off',
    };
