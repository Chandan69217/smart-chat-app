export const DISAPPEARING_TIMER_VALUES = ['Off', '24h', '7d', '90d'] as const;
export type DisappearingTimer = (typeof DISAPPEARING_TIMER_VALUES)[number];

/** Converts a unified disappearing timer string to a future expiry timestamp. */
export function computeDisappearingExpiry(timer: string | null | undefined, from = new Date()): Date | null {
  switch (timer) {
    case '24h':
      return new Date(from.getTime() + 24 * 60 * 60 * 1000);
    case '7d':
      return new Date(from.getTime() + 7 * 24 * 60 * 60 * 1000);
    case '90d':
      return new Date(from.getTime() + 90 * 24 * 60 * 60 * 1000);
    default:
      return null;
  }
}
