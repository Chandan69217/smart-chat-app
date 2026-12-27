import { PrivacyVisibility } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { getSocketServer } from '../lib/socketHub';

export interface PresenceTarget {
  id: string;
  status: string;
  lastSeenAt?: Date | null;
  lastSeenVisibility?: PrivacyVisibility;
}

/**
 * Checks whether `viewerId` is allowed to see `target`'s online / last-seen
 * status according to `target.lastSeenVisibility`:
 * - `EVERYONE` -> visible to everyone who knows the user (contacts & chat peers)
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

/**
 * Collects user IDs connected to `userId` (either saved them as a contact,
 * are saved by them, or share a chat thread).
 */
async function getRelatedUserIds(userId: string): Promise<Set<string>> {
  const [savedByMe, savedMe, myThreads] = await Promise.all([
    prisma.contact.findMany({
      where: { ownerId: userId, targetUserId: { not: null }, isBlocked: false },
      select: { targetUserId: true },
    }),
    prisma.contact.findMany({
      where: { targetUserId: userId, isBlocked: false },
      select: { ownerId: true },
    }),
    prisma.chatParticipant.findMany({
      where: { userId },
      select: {
        thread: { select: { participants: { select: { userId: true } } } },
      },
    }),
  ]);

  const ids = new Set<string>();
  for (const c of savedByMe) {
    if (c.targetUserId && c.targetUserId !== userId) ids.add(c.targetUserId);
  }
  for (const c of savedMe) {
    if (c.ownerId !== userId) ids.add(c.ownerId);
  }
  for (const tp of myThreads) {
    for (const p of tp.thread.participants) {
      if (p.userId !== userId) ids.add(p.userId);
    }
  }
  return ids;
}

/**
 * Emits `presence:update` ONLY to related users permitted by
 * `lastSeenVisibility` (never global `io.emit`).
 */
export async function emitPresenceToPermitted(
  userId: string,
  payload: { id: string; status?: string; lastSeenAt?: Date | null; visibilityChanged?: boolean },
): Promise<void> {
  const io = getSocketServer();
  if (!io) return;

  const owner = await prisma.user.findUnique({
    where: { id: userId },
    select: { id: true, status: true, lastSeenAt: true, lastSeenVisibility: true },
  });
  if (!owner) return;

  const related = await getRelatedUserIds(userId);
  if (related.size === 0) return;

  if (owner.lastSeenVisibility === 'NOBODY') {
    for (const viewerId of related) {
      io.to(`user:${viewerId}`).emit('presence:update', {
        id: userId,
        status: 'OFFLINE',
        lastSeenAt: null,
        presenceHidden: true,
        ...(payload.visibilityChanged ? { visibilityChanged: true } : {}),
      });
    }
    return;
  }

  let permittedIds = Array.from(related);
  if (owner.lastSeenVisibility === 'CONTACTS') {
    const savedByOwner = await prisma.contact.findMany({
      where: { ownerId: userId, targetUserId: { in: permittedIds }, isBlocked: false },
      select: { targetUserId: true },
    });
    const allowedSet = new Set(savedByOwner.map((c) => c.targetUserId).filter(Boolean) as string[]);
    for (const viewerId of related) {
      if (allowedSet.has(viewerId)) {
        io.to(`user:${viewerId}`).emit('presence:update', {
          id: userId,
          status: payload.status ?? owner.status,
          lastSeenAt: payload.lastSeenAt ?? owner.lastSeenAt,
          presenceHidden: false,
        });
      } else {
        io.to(`user:${viewerId}`).emit('presence:update', {
          id: userId,
          status: 'OFFLINE',
          lastSeenAt: null,
          presenceHidden: true,
        });
      }
    }
    return;
  }

  // EVERYONE: emit only to related users (contacts & shared chat peers).
  for (const viewerId of permittedIds) {
    io.to(`user:${viewerId}`).emit('presence:update', {
      id: userId,
      status: payload.status ?? owner.status,
      lastSeenAt: payload.lastSeenAt ?? owner.lastSeenAt,
      presenceHidden: false,
    });
  }
}

/**
 * Emits `profile:updated` ONLY to related users (contacts & shared chat peers),
 * respecting `profilePhotoVisibility` and `aboutVisibility`.
 */
export async function emitProfileToPermitted(userId: string): Promise<void> {
  const io = getSocketServer();
  if (!io) return;

  const owner = await prisma.user.findUnique({
    where: { id: userId },
    select: {
      id: true,
      name: true,
      bio: true,
      avatarUrl: true,
      profilePhotoVisibility: true,
      aboutVisibility: true,
    },
  });
  if (!owner) return;

  const related = await getRelatedUserIds(userId);
  if (related.size === 0) return;

  const savedByOwner = await prisma.contact.findMany({
    where: { ownerId: userId, targetUserId: { in: Array.from(related) }, isBlocked: false },
    select: { targetUserId: true },
  });
  const savedSet = new Set(savedByOwner.map((c) => c.targetUserId).filter(Boolean) as string[]);

  for (const viewerId of related) {
    const isContact = savedSet.has(viewerId);
    const canSeePhoto =
      owner.profilePhotoVisibility === 'EVERYONE' ||
      (owner.profilePhotoVisibility === 'CONTACTS' && isContact);
    const canSeeAbout =
      owner.aboutVisibility === 'EVERYONE' ||
      (owner.aboutVisibility === 'CONTACTS' && isContact);

    io.to(`user:${viewerId}`).emit('profile:updated', {
      id: owner.id,
      name: owner.name,
      bio: canSeeAbout ? owner.bio : '',
      avatarUrl: canSeePhoto ? owner.avatarUrl : null,
    });
  }
}
