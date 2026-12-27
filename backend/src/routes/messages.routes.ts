import { Router } from 'express';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  sendMessageSchema,
  editMessageSchema,
  reactionSchema,
  pollVoteSchema,
  eventRsvpSchema,
  forwardMessageSchema,
  messageParamsSchema,
} from '../validators/chats.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { AppError } from '../utils/appError';
import { notifyUser } from '../services/notificationService';
import {
  emitMessageToParticipants,
  emitThreadEventToParticipants,
  formatNotificationBody,
  serializeMessageForViewer,
} from '../services/chatEvents';
import { isBlockedBetween } from '../utils/blocks';
import { computeDisappearingExpiry } from '../utils/disappearing';

export const messagesRouter = Router({ mergeParams: true });

export async function requireParticipant(threadId: string, userId: string) {
  const part = await prisma.chatParticipant.findUnique({
    where: { threadId_userId: { threadId, userId } },
  });
  if (!part) throw new AppError(403, 'Not a participant of this chat', 'FORBIDDEN');
  return part;
}

async function requireMessageInThread(threadId: string, messageId: string, userId: string) {
  const part = await requireParticipant(threadId, userId);
  const msg = await prisma.chatMessage.findFirst({
    where: { id: messageId, threadId },
  });
  if (!msg) {
    throw new AppError(404, 'Message not found in this chat', 'NOT_FOUND');
  }
  return { part, msg };
}

// GET /api/chats/:id/messages
messagesRouter.get(
  '/',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const part = await requireParticipant(threadId, userId);

      const now = new Date();
      const messages = await prisma.chatMessage.findMany({
        where: {
          threadId,
          ...(part.clearedAt ? { createdAt: { gt: part.clearedAt } } : {}),
          OR: [{ expiresAt: null }, { expiresAt: { gt: now } }],
          deletedFor: { none: { userId } },
        },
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
        messages: messages.map((m) => serializeMessageForViewer(m, userId)),
      });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages — send message (all 11 types)
messagesRouter.post(
  '/',
  validate({ params: idParamSchema, body: sendMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      await requireParticipant(threadId, userId);

      const threadInfo = await prisma.chatThread.findUnique({
        where: { id: threadId },
        include: { participants: { select: { userId: true, isMuted: true } } },
      });
      if (!threadInfo) throw new AppError(404, 'Chat not found', 'NOT_FOUND');

      // Enforce server-side blocking on 1:1 chats.
      if (!threadInfo.isGroup) {
        const peer = threadInfo.participants.find((p) => p.userId !== userId);
        if (peer && (await isBlockedBetween(userId, peer.userId))) {
          throw new AppError(
            403,
            'Cannot send messages because one of you has blocked the other',
            'USER_BLOCKED',
          );
        }
      }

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

      let replyToId: string | undefined;
      if (req.body.replyToId) {
        const replyTarget = await prisma.chatMessage.findFirst({
          where: { id: req.body.replyToId, threadId },
          select: { id: true },
        });
        if (!replyTarget) {
          throw new AppError(400, 'Replied-to message does not belong to this chat', 'INVALID_REPLY_TARGET');
        }
        replyToId = replyTarget.id;
      }

      const expiresAt = computeDisappearingExpiry(threadInfo.disappearingTimer);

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
          replyToId,
          expiresAt,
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

      // Unhide thread for recipients when a new message arrives.
      await prisma.chatParticipant.updateMany({
        where: { threadId, userId: { not: userId } },
        data: { unreadCount: { increment: 1 }, hiddenAt: null },
      });

      await emitMessageToParticipants('message:new', threadId, created);

      const unmutedRecipients = threadInfo.participants.filter(
        (p) => p.userId !== userId && !p.isMuted,
      );
      if (unmutedRecipients.length > 0) {
        const fallbackSenderName = created.sender?.name ?? 'Candy User';
        const notifBody = formatNotificationBody(created);
        const recipientSavedNames = await prisma.contact.findMany({
          where: {
            ownerId: { in: unmutedRecipients.map((r) => r.userId) },
            targetUserId: userId,
          },
          select: { ownerId: true, name: true },
        });
        const savedNameForRecipient = new Map(
          recipientSavedNames.map((c) => [c.ownerId, c.name]),
        );

        await Promise.all(
          unmutedRecipients.map((r) => {
            const senderName =
              savedNameForRecipient.get(r.userId)?.trim() || fallbackSenderName;
            const notifTitle = threadInfo.isGroup
              ? `${threadInfo.name ?? 'Group'} · ${senderName}`
              : senderName;
            const isCallLog = created.text.startsWith('[CANDY_CALL]|');
            return notifyUser({
              userId: r.userId,
              senderId: userId,
              type: isCallLog
                ? created.text.includes('|missed|')
                  ? 'CALL_MISSED'
                  : 'CALL_INCOMING'
                : threadInfo.isGroup
                  ? 'GROUP_MESSAGE'
                  : 'MESSAGE',
              title: isCallLog && created.text.includes('|missed|')
                ? 'Missed Call'
                : notifTitle,
              body: notifBody,
              data: {
                route: isCallLog ? '/calls' : `/chats/${threadId}`,
                threadId,
                messageId: created.id,
              },
            }).catch(() => null);
          }),
        );
      }

      res.status(201).json({
        success: true,
        message: serializeMessageForViewer(created, userId),
      });
    } catch (err) {
      next(err);
    }
  },
);

// PATCH /api/chats/:id/messages/:messageId — edit own message
messagesRouter.patch(
  '/:messageId',
  validate({ params: messageParamsSchema, body: editMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const { msg } = await requireMessageInThread(threadId, messageId, userId);

      if (msg.senderId !== userId) {
        throw new AppError(403, 'You can only edit your own messages', 'FORBIDDEN');
      }

      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { text: req.body.text, isEdited: true },
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
      });
      await emitMessageToParticipants('message:updated', threadId, updated);
      res.json({ success: true, message: serializeMessageForViewer(updated, userId) });
    } catch (err) {
      next(err);
    }
  },
);

// DELETE /api/chats/:id/messages/:messageId?scope=me|everyone
messagesRouter.delete(
  '/:messageId',
  validate({ params: messageParamsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const rawScope = req.query.scope;
      if (rawScope !== undefined && rawScope !== 'me' && rawScope !== 'everyone') {
        throw new AppError(400, 'Invalid delete scope; expected "me" or "everyone"', 'VALIDATION_ERROR');
      }
      const scope = rawScope === 'me' ? 'me' : 'everyone';

      const { part, msg } = await requireMessageInThread(threadId, messageId, userId);

      if (scope === 'me') {
        await prisma.deletedMessage.upsert({
          where: { userId_messageId: { userId, messageId: msg.id } },
          update: {},
          create: { userId, messageId: msg.id },
        });
        res.json({ success: true, scope: 'me', messageId: msg.id });
        return;
      }

      // Delete for everyone: sender OR group admin only.
      const isSender = msg.senderId === userId;
      const isGroupAdmin = part.role === 'ADMIN';
      if (!isSender && !isGroupAdmin) {
        throw new AppError(
          403,
          'Only the sender or a group admin can delete this message for everyone',
          'FORBIDDEN',
        );
      }

      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { text: 'This message was deleted', isDeleted: true },
      });
      await prisma.messageReaction.deleteMany({ where: { messageId: msg.id } });
      await emitThreadEventToParticipants('message:deleted', threadId, { id: msg.id });
      res.json({ success: true, scope: 'everyone', message: updated });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/delete-for-me
messagesRouter.post(
  '/:messageId/delete-for-me',
  validate({ params: messageParamsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const { msg } = await requireMessageInThread(threadId, messageId, userId);

      await prisma.deletedMessage.upsert({
        where: { userId_messageId: { userId, messageId: msg.id } },
        update: {},
        create: { userId, messageId: msg.id },
      });
      res.json({ success: true, scope: 'me', messageId: msg.id });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/reactions
messagesRouter.post(
  '/:messageId/reactions',
  validate({ params: messageParamsSchema, body: reactionSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      await requireMessageInThread(threadId, messageId, userId);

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
      const reactionsMap: Record<string, number> = {};
      for (const r of reactions) {
        reactionsMap[r.emoji] = (reactionsMap[r.emoji] ?? 0) + 1;
      }

      await emitThreadEventToParticipants('message:reactions', threadId, {
        messageId,
        reactions: reactionsMap,
      });
      res.json({ success: true, reactions: reactionsMap });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/star
messagesRouter.post(
  '/:messageId/star',
  validate({ params: messageParamsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      await requireMessageInThread(threadId, messageId, userId);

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
  },
);

// POST /api/chats/:id/messages/:messageId/vote
messagesRouter.post(
  '/:messageId/vote',
  validate({ params: messageParamsSchema, body: pollVoteSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const { msg } = await requireMessageInThread(threadId, messageId, userId);

      if (!msg.pollData) throw new AppError(404, 'Poll not found', 'NOT_FOUND');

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
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
      });
      await emitMessageToParticipants('message:updated', threadId, updated);
      res.json({ success: true, pollData: updated.pollData });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/rsvp
messagesRouter.post(
  '/:messageId/rsvp',
  validate({ params: messageParamsSchema, body: eventRsvpSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const threadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const { msg } = await requireMessageInThread(threadId, messageId, userId);

      if (!msg.eventData) throw new AppError(404, 'Event not found', 'NOT_FOUND');

      const event = msg.eventData as any;
      const rsvps = { ...(event.rsvps ?? {}), [userId]: req.body.rsvp };
      const goingCount = Object.values(rsvps).filter((v) => v === 'going').length;

      const updated = await prisma.chatMessage.update({
        where: { id: msg.id },
        data: { eventData: { ...event, rsvps, goingCount } },
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
      });
      await emitMessageToParticipants('message:updated', threadId, updated);
      res.json({ success: true, eventData: updated.eventData });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/chats/:id/messages/:messageId/forward
messagesRouter.post(
  '/:messageId/forward',
  validate({ params: messageParamsSchema, body: forwardMessageSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const sourceThreadId = String(req.params.id);
      const messageId = String(req.params.messageId);
      const targetThreadId = req.body.targetThreadId as string;

      // Require membership in BOTH source thread (where msg belongs) AND target thread.
      const { msg: orig } = await requireMessageInThread(sourceThreadId, messageId, userId);
      await requireParticipant(targetThreadId, userId);

      const targetThread = await prisma.chatThread.findUnique({
        where: { id: targetThreadId },
        include: { participants: { select: { userId: true } } },
      });
      if (!targetThread) throw new AppError(404, 'Target chat not found', 'NOT_FOUND');

      if (!targetThread.isGroup) {
        const peer = targetThread.participants.find((p) => p.userId !== userId);
        if (peer && (await isBlockedBetween(userId, peer.userId))) {
          throw new AppError(403, 'Cannot forward to a blocked user', 'USER_BLOCKED');
        }
      }

      const copy = await prisma.chatMessage.create({
        data: {
          threadId: targetThreadId,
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
          expiresAt: computeDisappearingExpiry(targetThread.disappearingTimer),
        },
        include: {
          sender: { select: { name: true } },
          replyTo: { include: { sender: { select: { name: true } } } },
          reactions: true,
          starredBy: { where: { userId } },
        },
      });

      await prisma.chatThread.update({
        where: { id: targetThreadId },
        data: { updatedAt: new Date() },
      });
      await prisma.chatParticipant.updateMany({
        where: { threadId: targetThreadId, userId: { not: userId } },
        data: { unreadCount: { increment: 1 }, hiddenAt: null },
      });

      await emitMessageToParticipants('message:new', targetThreadId, copy);
      res.status(201).json({
        success: true,
        message: serializeMessageForViewer(copy, userId),
      });
    } catch (err) {
      next(err);
    }
  },
);
