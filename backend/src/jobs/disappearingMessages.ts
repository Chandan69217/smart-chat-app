import { prisma } from '../lib/prisma';
import { storageService } from '../services/storageService';

/**
 * Deletes expired disappearing messages and cleans up their associated
 * uploaded MediaAsset files when no other message references them.
 */
export async function purgeExpiredMessages(now = new Date()): Promise<number> {
  const expired = await prisma.chatMessage.findMany({
    where: {
      expiresAt: { lte: now },
    },
    select: { id: true, mediaUrl: true },
    take: 500,
  });

  if (expired.length === 0) return 0;

  const expiredIds = expired.map((m) => m.id);
  const candidateUrls = expired
    .map((m) => m.mediaUrl)
    .filter((u): u is string => Boolean(u && u.includes('/api/uploads/')));

  await prisma.chatMessage.deleteMany({
    where: { id: { in: expiredIds } },
  });

  for (const url of candidateUrls) {
    const match = url.match(/\/api\/uploads\/([a-zA-Z0-9_-]+)/);
    const assetId = match?.[1];
    if (!assetId) continue;

    const stillReferenced = await prisma.chatMessage.count({
      where: { mediaUrl: { contains: assetId } },
    });
    if (stillReferenced > 0) continue;

    const asset = await prisma.mediaAsset.findUnique({ where: { id: assetId } });
    if (!asset) continue;

    await storageService.remove(asset.storageKey);
    if (asset.thumbnailKey) await storageService.remove(asset.thumbnailKey);
    await prisma.mediaAsset.delete({ where: { id: asset.id } }).catch(() => {});
  }

  return expiredIds.length;
}

let timer: NodeJS.Timeout | null = null;

export function startDisappearingMessagesJob(intervalMs = 60_000): void {
  if (timer) return;
  timer = setInterval(() => {
    purgeExpiredMessages().catch((err) => {
      console.error('[DisappearingMessagesJob] cleanup failed:', err);
    });
  }, intervalMs);
  if (typeof timer.unref === 'function') timer.unref();
}

export function stopDisappearingMessagesJob(): void {
  if (timer) {
    clearInterval(timer);
    timer = null;
  }
}
