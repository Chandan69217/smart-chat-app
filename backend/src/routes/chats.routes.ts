import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  createDirectChatSchema,
  createGroupChatSchema,
  updateChatFlagsSchema,
  broadcastSchema,
} from '../validators/chats.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { AppError } from '../utils/appError';
import { applyPresencePrivacy } from '../utils/presence';
import { isBlockedBetween } from '../utils/blocks';
import {
  emitMessageToParticipants,
  serializeMessageForViewer,
} from '../services/chatEvents';
import { computeDisappearingExpiry } from '../utils/disappearing';
import { messagesRouter, requireParticipant } from './messages.routes';

export const chatsRouter = Router();
chatsRouter.use(requireAuth);

// GET /api/chats — list non-hidden threads for current user
chatsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const now = new Date();
    const [participations, mySavedContacts] = await Promise.all([
      prisma.chatParticipant.findMany({
        where: { userId, hiddenAt: null },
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
                where: {
                  OR: [{ expiresAt: null }, { expiresAt: { gt: now } }],
                  deletedFor: { none: { userId } },
                },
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

    const savedNameByUserId = new Map<string, string>();
    for (const c of mySavedContacts) {
      if (c.targetUserId && c.name.trim().length > 0) {
        savedNameByUserId.set(c.targetUserId, c.name.trim());
      }
    }

    const chats = await Promise.all(
      participations.map(async (p) => {
        const other = p.thread.participants.find((tp) => tp.userId !== userId)?.user;
        const lastRaw = p.thread.messages[0];
        const last =
          lastRaw && (!p.clearedAt || lastRaw.createdAt > p.clearedAt)
            ? lastRaw
            : null;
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
          lastMessage: last ? serializeMessageForViewer(last, userId, savedNameByUserId) : null,
          updatedAt: p.thread.updatedAt,
        };
      }),
    );

    res.json({ success: true, chats });
  } catch (err) {
    next(err);
  }
});

// GET /api/chats/starred
chatsRouter.get('/starred', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const rows = await prisma.starredMessage.findMany({
      where: {
        userId,
        message: {
          thread: { participants: { some: { userId } } },
          deletedFor: { none: { userId } },
        },
      },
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
        message: serializeMessageForViewer(r.message, userId),
      })),
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/chats/shared
chatsRouter.get('/shared', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const threadId =
      typeof req.query.threadId === 'string' && req.query.threadId.trim().length > 0
        ? req.query.threadId.trim()
        : undefined;

    if (threadId) {
      await requireParticipant(threadId, userId);
    }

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
        deletedFor: { none: { userId } },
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
        message: serializeMessageForViewer(r, userId),
      })),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/chats/direct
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

      if (peerId === userId) {
        throw new AppError(400, 'Cannot create direct chat with yourself', 'INVALID_PEER');
      }

      const peerUser = await prisma.user.findUnique({
        where: { id: peerId },
        select: { id: true },
      });
      if (!peerUser) {
        throw new AppError(404, 'Recipient user not found', 'NOT_FOUND');
      }
      if (await isBlockedBetween(userId, peerId)) {
        throw new AppError(403, 'Cannot start chat with a blocked user', 'USER_BLOCKED');
      }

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
        await prisma.chatParticipant.updateMany({
          where: { threadId: existing.id, userId },
          data: { hiddenAt: null },
        });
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

// POST /api/chats/group
chatsRouter.post(
  '/group',
  validate({ body: createGroupChatSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const requestedMembers = Array.from(new Set(req.body.memberIds as string[]));
      const validUsers = await prisma.user.findMany({
        where: { id: { in: requestedMembers } },
        select: { id: true },
      });
      const uniqueMembers = Array.from(
        new Set([userId, ...validUsers.map((u) => u.id)]),
      );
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

// POST /api/chats/broadcast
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
          where: { id: targetId, ownerId: userId, isBlocked: false },
        });
        const peerId = contact?.targetUserId;
        if (!peerId || peerId === userId) continue;
        if (await isBlockedBetween(userId, peerId)) continue;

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
          data: {
            threadId: thread.id,
            senderId: userId,
            type: 'TEXT',
            text,
            expiresAt: computeDisappearingExpiry(thread.disappearingTimer),
          },
          include: {
            sender: { select: { name: true } },
            reactions: true,
            starredBy: { where: { userId } },
          },
        });
        deliveredTo.push(thread.id);
        await emitMessageToParticipants('message:new', thread.id, msg);
      }

      res.json({ success: true, deliveredCount: deliveredTo.length, threadIds: deliveredTo });
    } catch (err) {
      next(err);
    }
  },
);

// PATCH /api/chats/:id/flags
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
      if (pinnedMessageId !== undefined && pinnedMessageId !== null) {
        const pinnedMsg = await prisma.chatMessage.findFirst({
          where: { id: pinnedMessageId, threadId },
          select: { id: true },
        });
        if (!pinnedMsg) {
          throw new AppError(400, 'Pinned message does not belong to this chat', 'INVALID_PIN_TARGET');
        }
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

// POST /api/chats/:id/read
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

// DELETE /api/chats/:id — per-user clear & hide (NEVER deletes thread for other participants)
chatsRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const threadId = String(req.params.id);
      const userId = req.userId!;
      await requireParticipant(threadId, userId);
      const now = new Date();
      await prisma.chatParticipant.update({
        where: { threadId_userId: { threadId, userId } },
        data: { clearedAt: now, hiddenAt: now, unreadCount: 0 },
      });
      res.json({ success: true, scope: 'me' });
    } catch (err) {
      next(err);
    }
  },
);

// Mount message sub-routes at /api/chats/:id/messages
chatsRouter.use('/:id/messages', messagesRouter);
