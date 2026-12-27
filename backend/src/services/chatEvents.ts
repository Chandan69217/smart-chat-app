import { prisma } from '../lib/prisma';
import { getSocketServer } from '../lib/socketHub';

export function serializeMessageForViewer(
  msg: any,
  viewerId: string,
  savedNamesMap?: Map<string, string>,
) {
  const reactionsMap: Record<string, number> = {};
  for (const r of msg.reactions ?? []) {
    reactionsMap[r.emoji] = (reactionsMap[r.emoji] ?? 0) + 1;
  }
  const starred = (msg.starredBy ?? []).some((s: any) => s.userId === viewerId);
  const senderDisplayName =
    msg.senderId === viewerId
      ? (msg.sender?.name ?? 'You')
      : (savedNamesMap?.get(msg.senderId) ?? msg.sender?.name ?? 'User');

  return {
    id: msg.id,
    threadId: msg.threadId,
    senderId: msg.senderId,
    senderName: senderDisplayName,
    isOutgoing: msg.senderId === viewerId,
    type: msg.type,
    text: msg.text,
    mediaUrl: msg.mediaUrl,
    audioDurationSeconds: msg.audioDurationSeconds,
    videoDurationLabel: msg.videoDurationLabel,
    documentName: msg.documentName,
    documentSize: msg.documentSize,
    documentExt: msg.documentExt,
    locationPlace: msg.locationPlace,
    locationAddress: msg.locationAddress,
    locationCoords: msg.locationCoords,
    sharedContactId: msg.sharedContactId,
    sharedContactName: msg.sharedContactName,
    sharedContactPhone: msg.sharedContactPhone,
    pollData: msg.pollData,
    eventData: msg.eventData,
    stickerEmoji: msg.stickerEmoji,
    stickerLabel: msg.stickerLabel,
    replyTo: msg.replyTo
      ? {
          messageId: msg.replyTo.id,
          senderName:
            msg.replyTo.senderId === viewerId
              ? 'You'
              : (savedNamesMap?.get(msg.replyTo.senderId) ??
                  msg.replyTo.sender?.name ??
                  'User'),
          snippet: msg.replyTo.isDeleted
            ? 'This message was deleted'
            : msg.replyTo.text,
        }
      : null,
    reactions: reactionsMap,
    isStarred: starred,
    isEdited: msg.isEdited,
    isDeleted: msg.isDeleted,
    deliveryStatus: msg.deliveryStatus,
    expiresAt: msg.expiresAt ?? null,
    createdAt: msg.createdAt,
  };
}

/**
 * Loads participant IDs for a thread and delivers a chat event directly to
 * each participant's personal `user:{id}` room so live updates arrive even if
 * the client hasn't joined a thread room.
 */
export async function emitMessageToParticipants(
  event: 'message:new' | 'message:updated',
  threadId: string,
  fullMessage: any,
): Promise<void> {
  const io = getSocketServer();
  if (!io) return;

  const participants = await prisma.chatParticipant.findMany({
    where: { threadId },
    select: { userId: true },
  });
  const participantIds = participants.map((p) => p.userId);
  if (participantIds.length === 0) return;

  // Resolve each recipient's saved contact names for sender & reply target.
  const targetUserIds = Array.from(
    new Set(
      [fullMessage.senderId, fullMessage.replyTo?.senderId].filter(Boolean) as string[],
    ),
  );
  const contacts = await prisma.contact.findMany({
    where: {
      ownerId: { in: participantIds },
      targetUserId: { in: targetUserIds },
    },
    select: { ownerId: true, targetUserId: true, name: true },
  });

  const savedByOwner = new Map<string, Map<string, string>>();
  for (const c of contacts) {
    if (!c.targetUserId) continue;
    let inner = savedByOwner.get(c.ownerId);
    if (!inner) {
      inner = new Map<string, string>();
      savedByOwner.set(c.ownerId, inner);
    }
    if (c.name.trim().length > 0) inner.set(c.targetUserId, c.name.trim());
  }

  for (const viewerId of participantIds) {
    const payload = serializeMessageForViewer(
      fullMessage,
      viewerId,
      savedByOwner.get(viewerId),
    );
    io.to(`user:${viewerId}`).emit(event, payload);
  }
}

export async function emitThreadEventToParticipants(
  event: 'message:deleted' | 'message:reactions',
  threadId: string,
  payload: Record<string, unknown>,
): Promise<void> {
  const io = getSocketServer();
  if (!io) return;

  const participants = await prisma.chatParticipant.findMany({
    where: { threadId },
    select: { userId: true },
  });
  for (const p of participants) {
    io.to(`user:${p.userId}`).emit(event, { threadId, ...payload });
  }
}

export function formatNotificationBody(msg: any): string {
  const raw = (msg.text ?? '').trim();
  if (raw.startsWith('[CANDY_CALL]|')) {
    const parts = raw.split('|');
    const isVideo = parts[1] === 'video';
    const dir = parts[2] ?? 'outgoing';
    const detail = parts.slice(3).join(' ').trim();
    const kind = isVideo ? 'video call' : 'voice call';
    const label =
      dir === 'missed'
        ? `Missed ${kind}`
        : dir === 'incoming'
          ? `Incoming ${kind}`
          : `Outgoing ${kind}`;
    return detail ? `${label} · ${detail}` : label;
  }
  switch (msg.type) {
    case 'IMAGE':
      return raw ? `📷 ${raw}` : '📷 Photo';
    case 'VIDEO':
      return raw ? `🎥 ${raw}` : '🎥 Video';
    case 'AUDIO':
      return '🎤 Voice message';
    case 'DOCUMENT':
      return `📄 ${msg.documentName ?? 'Document'}`;
    case 'LOCATION':
      return `📍 ${msg.locationPlace ?? 'Shared Location'}`;
    case 'CONTACT_CARD':
      return `👤 ${msg.sharedContactName ?? 'Shared Contact'}`;
    case 'POLL':
      return `📊 Poll: ${msg.pollData?.question ?? 'Vote'}`;
    case 'EVENT':
      return `📅 Event: ${msg.eventData?.title ?? 'Event'}`;
    case 'STICKER':
      return `${msg.stickerEmoji ?? '🎉'} Sticker`;
    case 'GIF':
      return `GIF · ${msg.stickerLabel ?? 'Candy Pop'}`;
    default:
      return raw || 'New message';
  }
}
