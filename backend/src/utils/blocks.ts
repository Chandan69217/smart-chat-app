import { prisma } from '../lib/prisma';

/**
 * Checks whether EITHER user has blocked the other (bidirectional block check).
 * Used to block direct messages, chat creation, broadcasts, and calls.
 */
export async function isBlockedBetween(userA: string, userB: string): Promise<boolean> {
  if (!userA || !userB || userA === userB) return false;
  const row = await prisma.contact.findFirst({
    where: {
      isBlocked: true,
      OR: [
        { ownerId: userA, targetUserId: userB },
        { ownerId: userB, targetUserId: userA },
      ],
    },
    select: { id: true },
  });
  return Boolean(row);
}

/** Returns user IDs blocked by `userId` OR who have blocked `userId`. */
export async function getBlockedPeerUserIds(userId: string): Promise<Set<string>> {
  const rows = await prisma.contact.findMany({
    where: {
      isBlocked: true,
      OR: [
        { ownerId: userId, targetUserId: { not: null } },
        { targetUserId: userId },
      ],
    },
    select: { ownerId: true, targetUserId: true },
  });

  const ids = new Set<string>();
  for (const r of rows) {
    if (r.ownerId === userId && r.targetUserId) ids.add(r.targetUserId);
    if (r.targetUserId === userId) ids.add(r.ownerId);
  }
  return ids;
}
