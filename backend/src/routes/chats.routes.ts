import { Router } from 'express';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  createDirectChatSchema,
  createGroupChatSchema,
  updateChatFlagsSchema,
  sendMessageSchema,
  editMessageSchema,
  reactionSchema,
  pollVoteSchema,
  eventRsvpSchema,
  forwardMessageSchema,
  broadcastSchema,
} from '../validators/chats.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { AppError } from '../utils/appError';
import { getSocketServer } from '../lib/socketHub';
import { notifyUser } from '../services/notificationService';
import { applyPresencePrivacy } from '../utils/presence';

export const chatsRouter = Router();
chatsRouter.use(requireAuth);

async function requireParticipant(threadId: string, userId: string) {
  const part = await prisma.chatParticipant.findUnique({
    where: { threadId_userId: { threadId, userId } },
  });
  if (!part) throw new AppError(403, 'Not a participant of this chat', 'FORBIDDEN');
  return part;
}

function serializeMessage(msg: any, userId: string) {
  const reactionsMap: Record<string, number> = {};
  for (const r of msg.reactions ?? []) {
    reactionsMap[r.emoji] = (reactionsMap[r.emoji] ?? 0) + 1;
  }
  const starred = (msg.starredBy ?? []).some((s: any) => s.userId === userId);
  return {
    id: msg.id,
    threadId: msg.threadId,
    senderId: msg.senderId,
    senderName: msg.sender?.name ?? 'User',
    isOutgoing: msg.senderId === userId,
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
          senderName: msg.replyTo.senderId === userId ? 'You' : (msg.replyTo.sender?.name ?? 'User'),
          snippet: msg.replyTo.isDeleted ? 'This message was deleted' : msg.replyTo.text,
        }
      : null,
    reactions: reactionsMap,
    isStarred: starred,
    isEdited: msg.isEdited,
    isDeleted: msg.isDeleted,
    deliveryStatus: msg.deliveryStatus,
    createdAt: msg.createdAt,
  };
}

function formatNotificationBody(msg: any): string {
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

// GET /api/chats — list all threads for current user
chatsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const [participations, mySavedContacts] = await Promise.all([
      prisma.chatParticipant.findMany({
        where: { userId },
        include: {
          thread: {
            include: {
              participants: {
                include: {
                  user: {
                    select: {
                      id: true,
                      name: true,
                      phone: true,
                      avatarUrl: true,
                      status: true,
                      lastSeenAt: true,
                      lastSeenVisibility: true,
                    },
                  },
                },
              },
              messages: {
                orderBy: { createdAt: 'desc' },
                take: 1,
                include: {
                  sender: { select: { name: true } },
                  reactions: true,
                  starredBy: { where: { userId } },
                },
              },
            },
          },
        },
        orderBy: [{ isPinned: 'desc' }, { thread: { updatedAt: 'desc' } }],
      }),
      prisma.contact.findMany({
        where: { ownerId: userId, targetUserId: { not: null } },
        select: { targetUserId: true, name: true },
      }),
    ]);

    // Map each registered user ID to the name saved in THIS user's phonebook
    // (exact WhatsApp behavior).
    const savedNameByUserId = new Map<string, string>();
    for (const c of mySavedContacts) {
      if (c.targetUserId && c.name.trim().length > 0) {
        savedNameByUserId.set(c.targetUserId, c.name.trim());
      }
    }

    const chats = await Promise.all(
      participations.map(async (p) => {
        const other = p.thread.participants.find((tp) => tp.userId !== userId)?.user;
        const last = p.thread.messages[0];
        const presence = await applyPresencePrivacy(userId, other);
        const savedName = other?.id ? savedNameByUserId.get(other.id) : undefined;
        const displayName = p.thread.isGroup
          ? (p.thread.name ?? 'Group')
          : (savedName ?? other?.name ?? other?.phone ?? 'Candy User');
        return {
          id: p.threadId,
          isGroup: p.thread.isGroup,
          name: displayName,
          peerUserId: other?.id ?? null,
          peerPhone: other?.phone ?? null,
          initials: p.thread.initials,
          avatarUrl: p.thread.isGroup ? p.thread.avatarUrl : other?.avatarUrl,
          status: presence.status,
          lastSeenAt: presence.lastSeenAt,
          presenceHidden: presence.presenceHidden,
          isPinned: p.isPinned,
          isMuted: p.isMuted,
          isArchived: p.isArchived,
          isLocked: p.isLocked,
          unreadCount: p.unreadCount,
          disappearingTimer: p.thread.disappearingTimer,
          pinnedMessageId: p.thread.pinnedMessageId,
          groupMembers: p.thread.participants.map(
            (tp) => savedNameByUserId.get(tp.user.id) ?? tp.user.name,
          ),
          lastMessage: last ? serializeMessage(last, userId) : null,
          updatedAt: p.thread.updatedAt,
        };
      }),
    );

    res.json({ success: true, chats });
  } catch (err) {
    next(err);
  }
});

// GET /api/chats/starred — unified starred messages hub
chatsRouter.get('/starred', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const rows = await prisma.starredMessage.findMany({
      where: { userId },
      include: {
        message: {
          include: {
            sender: { select: { name: true } },
            thread: { select: { id: true, name: true, isGroup: true, avatarUrl: true } },
            reactions: true,
            starredBy: { where: { userId } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
    res.json({
      success: true,
      starred: rows.map((r) => ({
        threadId: r.message.threadId,
        threadName: r.message.thread.name ?? r.message.sender.name,
        message: serializeMessage(r.message, userId),
      })),
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/chats/shared — all shared media, docs, links, audio, polls, events, locations, contacts
chatsRouter.get('/shared', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const threadId =
      typeof req.query.threadId === 'string' && req.query.threadId.trim().length > 0
        ? req.query.threadId.trim()
        : undefined;

    const participations = await prisma.chatParticipant.findMany({
      where: {
        userId,
        ...(threadId ? { threadId } : {}),
      },
      select: { threadId: true },
    });
    const allowedThreadIds = participations.map((p) => p.threadId);
    if (allowedThreadIds.length === 0) {
      res.json({ success: true, items: [] });
      return;
    }

    const rows = await prisma.chatMessage.findMany({
      where: {
        threadId: { in: allowedThreadIds },
        isDeleted: false,
        OR: [
          { type: { not: 'TEXT' } },
          { text: { contains: 'http' } },
          { text: { contains: 'www.' } },
        ],
      },
      include: {
        sender: { select: { name: true } },
        thread: { select: { id: true, name: true, isGroup: true } },
        reactions: true,
        starredBy: { where: { userId } },
      },
      orderBy: { createdAt: 'desc' },
      take: 300,
    });

    res.json({
      success: true,
      items: rows.map((r) => ({
        threadId: r.threadId,
        threadName: r.thread.name ?? r.sender.name,
        message: serializeMessage(r, userId),
      })),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/chats/direct — get or create 1-on-1 thread
chatsRouter.post(
  '/direct',
  validate({ body: createDirectChatSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const contact = await prisma.contact.findFirst({
        where: { id: req.body.contactId, ownerId: userId },
      });
      const peerId = contact?.targetUserId ?? req.body.contactId;

      const existing = await prisma.chatThread.findFirst({
        where: {
          isGroup: false,
          AND: [
            { participants: { some: { userId } } },
            { participants: { some: { userId: peerId } } },
          ],
        },
      });
      if (existing) {
        res.json({ success: true, threadId: existing.id });
        return;
      }

      const created = await prisma.chatThread.create({
        data: {
          isGroup: false,
          participants: {
            create: [{ userId }, { userId: peerId }],
          },
        },
      });
      res.status(201).json({ success: true, threadId: created.id });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/group — create group chat
chatsRouter.post(
  '/group',
  validate({ body: createGroupChatSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const uniqueMembers = Array.from(new Set([userId, ...(req.body.memberIds as string[])]));
      const initials = (req.body.name as string)
        .split(' ')
        .filter(Boolean)
        .slice(0, 2)
        .map((w) => w[0].toUpperCase())
        .join('');

      const group = await prisma.chatThread.create({
        data: {
          isGroup: true,
          name: req.body.name,
          initials: initials || 'G',
          participants: {
            create: uniqueMembers.map((id) => ({
              userId: id,
              role: id === userId ? 'ADMIN' : 'MEMBER',
            })),
          },
        },
      });
      res.status(201).json({ success: true, thread: group });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/broadcast — send announcement to multiple contacts
chatsRouter.post(
  '/broadcast',
  validate({ body: broadcastSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const recipientIds = req.body.recipientContactIds as string[];
      const text = `📢 ${req.body.text}`;
      const deliveredTo: string[] = [];

      for (const targetId of recipientIds) {
        const contact = await prisma.contact.findFirst({
          where: { id: targetId, ownerId: userId },
        });
        const peerId = contact?.targetUserId;
        if (!peerId) continue;

        let thread = await prisma.chatThread.findFirst({
          where: {
            isGroup: false,
            AND: [
              { participants: { some: { userId } } },
              { participants: { some: { userId: peerId } } },
            ],
          },
        });
        if (!thread) {
          thread = await prisma.chatThread.create({
            data: {
              isGroup: false,
              participants: { create: [{ userId }, { userId: peerId }] },
            },
          });
        }
        const msg = await prisma.chatMessage.create({
          data: { threadId: thread.id, senderId: userId, type: 'TEXT', text },
        });
        deliveredTo.push(thread.id);
        getSocketServer()?.to(thread.id).emit('message:new', msg);
      }

      res.json({ success: true, deliveredCount: deliveredTo.length, threadIds: deliveredTo });
    } catch (err) {
      next(err);
    }
  },
);

// PATCH /api/chats/:id/flags — pin, mute, archive, lock, disappearing timer, pinMessage
chatsRouter.patch(
  '/:id/flags',
  validate({ params: idParamSchema, body: updateChatFlagsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      await requireParticipant(threadId, userId);

      const { disappearingTimer, pinnedMessageId, ...partFlags } = req.body;
      if (Object.keys(partFlags).length > 0) {
        await prisma.chatParticipant.update({
          where: { threadId_userId: { threadId, userId } },
          data: partFlags,
        });
      }
      if (disappearingTimer !== undefined || pinnedMessageId !== undefined) {
        await prisma.chatThread.update({
          where: { id: threadId },
          data: {
            ...(disappearingTimer !== undefined ? { disappearingTimer } : {}),
            ...(pinnedMessageId !== undefined ? { pinnedMessageId } : {}),
          },
        });
      }
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/read — reset unread count
chatsRouter.post(
  '/:id/read',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const threadId = String(req.params.id);
      await requireParticipant(threadId, req.userId!);
      await prisma.chatParticipant.update({
        where: { threadId_userId: { threadId, userId: req.userId! } },
        data: { unreadCount: 0 },
      });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

// DELETE /api/chats/:id — delete thread
chatsRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const threadId = String(req.params.id);
      await requireParticipant(threadId, req.userId!);
      await prisma.chatThread.delete({ where: { id: threadId } });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

// GET /api/chats/:id/messages — fetch paginated messages
chatsRouter.get(
  '/:id/messages',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      await requireParticipant(threadId, userId);

      const messages = await prisma.chatMessage.findMany({
        where: { threadId },
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
        orderBy: { createdAt: 'asc' },
      });

      res.json({
        success: true,
        messages: messages.map((m) => serializeMessage(m, userId)),
      });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages — send message (all 11 types)
chatsRouter.post(
  '/:id/messages',
  validate({ params: idParamSchema, body: sendMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      await requireParticipant(threadId, userId);

      const pollPayload = req.body.pollData
        ? {
            question: req.body.pollData.question,
            allowMultiple: req.body.pollData.allowMultiple,
            options: req.body.pollData.options.map((o: any) => ({
              id: o.id,
              label: o.label,
              voterIds: [],
            })),
          }
        : undefined;

      const eventPayload = req.body.eventData
        ? {
            ...req.body.eventData,
            goingCount: 1,
            rsvps: { [userId]: 'going' },
          }
        : undefined;

      const created = await prisma.chatMessage.create({
        data: {
          threadId,
          senderId: userId,
          type: req.body.type,
          text: req.body.text,
          mediaUrl: req.body.mediaUrl,
          audioDurationSeconds: req.body.audioDurationSeconds,
          videoDurationLabel: req.body.videoDurationLabel,
          documentName: req.body.documentName,
          documentSize: req.body.documentSize,
          documentExt: req.body.documentExt,
          locationPlace: req.body.locationPlace,
          locationAddress: req.body.locationAddress,
          locationCoords: req.body.locationCoords,
          sharedContactId: req.body.sharedContactId,
          sharedContactName: req.body.sharedContactName,
          sharedContactPhone: req.body.sharedContactPhone,
          pollData: pollPayload as Prisma.InputJsonValue | undefined,
          eventData: eventPayload as Prisma.InputJsonValue | undefined,
          stickerEmoji: req.body.stickerEmoji,
          stickerLabel: req.body.stickerLabel,
          replyToId: req.body.replyToId,
        },
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
      });

      await prisma.chatThread.update({
        where: { id: threadId },
        data: { updatedAt: new Date() },
      });

      await prisma.chatParticipant.updateMany({
        where: { threadId, userId: { not: userId } },
        data: { unreadCount: { increment: 1 } },
      });

      const payload = serializeMessage(created, userId);
      getSocketServer()?.to(threadId).emit('message:new', payload);

      // Dispatch real-time + persisted notifications to non-muted recipients.
      const [threadInfo, recipients] = await Promise.all([
        prisma.chatThread.findUnique({
          where: { id: threadId },
          select: { isGroup: true, name: true },
        }),
        prisma.chatParticipant.findMany({
          where: { threadId, userId: { not: userId }, isMuted: false },
          select: { userId: true },
        }),
      ]);
      const fallbackSenderName = created.sender?.name ?? 'Candy User';
      const notifBody = formatNotificationBody(created);
      const recipientSavedNames = await prisma.contact.findMany({
        where: {
          ownerId: { in: recipients.map((r) => r.userId) },
          targetUserId: userId,
        },
        select: { ownerId: true, name: true },
      });
      const savedNameForRecipient = new Map(
        recipientSavedNames.map((c) => [c.ownerId, c.name]),
      );

      await Promise.all(
        recipients.map((r) => {
          const senderName =
            savedNameForRecipient.get(r.userId)?.trim() || fallbackSenderName;
          const notifTitle = threadInfo?.isGroup
            ? `${threadInfo.name ?? 'Group'} · ${senderName}`
            : senderName;
          return notifyUser({
            userId: r.userId,
            senderId: userId,
            type: created.text.startsWith('[CANDY_CALL]|')
              ? (created.text.includes('|missed|') ? 'CALL_MISSED' : 'CALL_INCOMING')
              : (threadInfo?.isGroup ? 'GROUP_MESSAGE' : 'MESSAGE'),
            title: created.text.startsWith('[CANDY_CALL]|')
              ? (created.text.includes('|missed|') ? 'Missed Call' : notifTitle)
              : notifTitle,
            body: notifBody,
            data: {
              route: created.text.startsWith('[CANDY_CALL]|')
                ? '/calls'
                : `/chats/${threadId}`,
              threadId,
              messageId: created.id,
            },
          }).catch(() => null);
        }),
      );

      res.status(201).json({ success: true, message: payload });
    } catch (err) {
      next(err);
    }
  },
);

// PATCH /api/chats/:id/messages/:messageId — edit message
chatsRouter.patch(
  '/:id/messages/:messageId',
  validate({ body: editMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const msg = await prisma.chatMessage.findUnique({
        where: { id: String(req.params.messageId) },
      });
      if (!msg || msg.senderId !== req.userId!) {
        throw new AppError(403, 'You can only edit your own messages', 'FORBIDDEN');
      }
      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { text: req.body.text, isEdited: true },
      });
      getSocketServer()?.to(msg.threadId).emit('message:updated', updated);
      res.json({ success: true, message: updated });
    } catch (err) {
      next(err);
    }
  },
);

// DELETE /api/chats/:id/messages/:messageId — delete message
chatsRouter.delete('/:id/messages/:messageId', async (req: AuthRequest, res, next) => {
  try {
    const msg = await prisma.chatMessage.findUnique({
      where: { id: String(req.params.messageId) },
    });
    if (!msg) throw new AppError(404, 'Message not found', 'NOT_FOUND');
    await requireParticipant(msg.threadId, req.userId!);

    const updated = await prisma.chatMessage.update({
      where: { id: msg.id },
      data: { text: 'This message was deleted', isDeleted: true },
    });
    await prisma.messageReaction.deleteMany({ where: { messageId: msg.id } });
    getSocketServer()?.to(msg.threadId).emit('message:deleted', { id: msg.id });
    res.json({ success: true, message: updated });
  } catch (err) {
    next(err);
  }
});

// POST /api/chats/:id/messages/:messageId/reactions — toggle emoji reaction
chatsRouter.post(
  '/:id/messages/:messageId/reactions',
  validate({ body: reactionSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const emoji = req.body.emoji as string;

      const existing = await prisma.messageReaction.findUnique({
        where: { messageId_userId_emoji: { messageId, userId, emoji } },
      });
      if (existing) {
        await prisma.messageReaction.delete({ where: { id: existing.id } });
      } else {
        await prisma.messageReaction.create({ data: { messageId, userId, emoji } });
      }

      const reactions = await prisma.messageReaction.findMany({ where: { messageId } });
      getSocketServer()?.to(threadId).emit('message:reactions', { messageId, reactions });
      res.json({ success: true, reactions });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/star — toggle star
chatsRouter.post('/:id/messages/:messageId/star', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const messageId = String(req.params.messageId);
    const existing = await prisma.starredMessage.findUnique({
      where: { userId_messageId: { userId, messageId } },
    });
    if (existing) {
      await prisma.starredMessage.delete({ where: { id: existing.id } });
      res.json({ success: true, isStarred: false });
    } else {
      await prisma.starredMessage.create({ data: { userId, messageId } });
      res.json({ success: true, isStarred: true });
    }
  } catch (err) {
    next(err);
  }
});

// POST /api/chats/:id/messages/:messageId/vote — vote in poll
chatsRouter.post(
  '/:id/messages/:messageId/vote',
  validate({ body: pollVoteSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const msg = await prisma.chatMessage.findUnique({
        where: { id: String(req.params.messageId) },
      });
      if (!msg || !msg.pollData) {
        throw new AppError(404, 'Poll not found', 'NOT_FOUND');
      }

      const poll = msg.pollData as any;
      const optionId = req.body.optionId as string;
      const updatedOptions = poll.options.map((opt: any) => {
        const voters = new Set<string>(opt.voterIds ?? []);
        if (opt.id === optionId) {
          if (voters.has(userId)) voters.delete(userId);
          else voters.add(userId);
        } else if (!poll.allowMultiple) {
          voters.delete(userId);
        }
        return { ...opt, voterIds: Array.from(voters) };
      });

      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { pollData: { ...poll, options: updatedOptions } },
      });
      getSocketServer()?.to(msg.threadId).emit('message:updated', updated);
      res.json({ success: true, pollData: updated.pollData });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/rsvp — RSVP to event
chatsRouter.post(
  '/:id/messages/:messageId/rsvp',
  validate({ body: eventRsvpSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const msg = await prisma.chatMessage.findUnique({
        where: { id: String(req.params.messageId) },
      });
      if (!msg || !msg.eventData) {
        throw new AppError(404, 'Event not found', 'NOT_FOUND');
      }
      const event = msg.eventData as any;
      const rsvps = { ...(event.rsvps ?? {}), [userId]: req.body.rsvp };
      const goingCount = Object.values(rsvps).filter((v) => v === 'going').length;

      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { eventData: { ...event, rsvps, goingCount } },
      });
      getSocketServer()?.to(msg.threadId).emit('message:updated', updated);
      res.json({ success: true, eventData: updated.eventData });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/forward — forward to another thread
chatsRouter.post(
  '/:id/messages/:messageId/forward',
  validate({ body: forwardMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const orig = await prisma.chatMessage.findUnique({
        where: { id: String(req.params.messageId) },
      });
      if (!orig) throw new AppError(404, 'Message not found', 'NOT_FOUND');
      await requireParticipant(req.body.targetThreadId, userId);

      const copy = await prisma.chatMessage.create({
        data: {
          threadId: req.body.targetThreadId,
          senderId: userId,
          type: orig.type,
          text: orig.text,
          mediaUrl: orig.mediaUrl,
          audioDurationSeconds: orig.audioDurationSeconds,
          videoDurationLabel: orig.videoDurationLabel,
          documentName: orig.documentName,
          documentSize: orig.documentSize,
          documentExt: orig.documentExt,
          locationPlace: orig.locationPlace,
          locationAddress: orig.locationAddress,
          locationCoords: orig.locationCoords,
          stickerEmoji: orig.stickerEmoji,
          stickerLabel: orig.stickerLabel,
          pollData: orig.pollData ?? undefined,
          eventData: orig.eventData ?? undefined,
        },
      });
      res.status(201).json({ success: true, message: copy });
    } catch (err) {
      next(err);
    }
  },
);
