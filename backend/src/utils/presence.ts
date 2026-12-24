import { PrivacyVisibility } from '@prisma/client';
import { prisma } from '../lib/prisma';

export interface PresenceTarget {
  id: string;
  status: string;
  lastSeenAt?: Date | null;
  lastSeenVisibility?: PrivacyVisibility;
}

/**
 * Checks whether `viewerId` is allowed to see `target`'s online / last-seen
 * status according to `target.lastSeenVisibility`:
 * - `EVERYONE` -> always visible
 * - `NOBODY`   -> always hidden
 * - `CONTACTS` -> visible only if `target` saved `viewerId` in their contacts
 */
export async function canViewPresence(
  viewerId: string,
  target: PresenceTarget,
): Promise<boolean> {
  if (viewerId === target.id) return true;
  const vis = target.lastSeenVisibility ?? 'EVERYONE';
  if (vis === 'EVERYONE') return true;
  if (vis === 'NOBODY') return false;

  const saved = await prisma.contact.findFirst({
    where: { ownerId: target.id, targetUserId: viewerId },
    select: { id: true },
  });
  return Boolean(saved);
}

/**
 * Applies a user's `lastSeenVisibility` privacy rule before returning their
 * `status` / `lastSeenAt` to another viewer.
 */
export async function applyPresencePrivacy(
  viewerId: string,
  target?: PresenceTarget | null,
): Promise<{ status: string; lastSeenAt: Date | null; presenceHidden: boolean }> {
  if (!target) {
    return { status: 'OFFLINE', lastSeenAt: null, presenceHidden: true };
  }
  const allowed = await canViewPresence(viewerId, target);
  if (!allowed) {
    return { status: 'OFFLINE', lastSeenAt: null, presenceHidden: true };
  }
  return {
    status: target.status,
    lastSeenAt: target.lastSeenAt ?? null,
    presenceHidden: false,
  };
}
