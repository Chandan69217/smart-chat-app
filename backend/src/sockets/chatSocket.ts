import { Server as HttpServer } from 'http';
import { Server as SocketServer } from 'socket.io';
import { verifyAccessToken } from '../lib/jwt';
import { prisma } from '../lib/prisma';
import { notifyUser } from '../services/notificationService';
import { isBlockedBetween } from '../utils/blocks';
import { emitPresenceToPermitted } from '../utils/presence';
import {
  presenceSetSocketSchema,
  threadIdSocketSchema,
  callInviteSocketSchema,
  callRefSocketSchema,
  callEndSocketSchema,
  callToggleVideoSocketSchema,
  callMediaStateSocketSchema,
  callHoldSocketSchema,
  callOfferSocketSchema,
  callAnswerSocketSchema,
  callIceSocketSchema,
} from '../validators/socket.validators';
import {
  atomicAcceptCallSession,
  atomicEndCallSession,
  atomicRejectCallSession,
} from '../services/callSessionService';

async function resolveTargetUserId(
  callerId: string,
  rawTarget: string,
): Promise<string | null> {
  if (!rawTarget) return null;

  const directUser = await prisma.user.findUnique({
    where: { id: rawTarget },
    select: { id: true },
  });
  if (directUser) return directUser.id;

  const contact = await prisma.contact.findFirst({
    where: { id: rawTarget, ownerId: callerId },
    select: { targetUserId: true, phone: true },
  });
  if (contact?.targetUserId) return contact.targetUserId;

  // Fallback: match saved contact's phone against registered users in case
  // targetUserId wasn't linked when the contact was created.
  if (contact?.phone) {
    const cleaned = contact.phone.replace(/[^\d+]/g, '');
    const digits = cleaned.replace(/\D/g, '');
    const byPhone = await prisma.user.findFirst({
      where: {
        OR: [
          { phone: cleaned },
          ...(digits.length >= 10
            ? [{ phone: { endsWith: digits.slice(-10) } }]
            : []),
        ],
      },
      select: { id: true },
    });
    if (byPhone) return byPhone.id;
  }

  const thread = await prisma.chatThread.findUnique({
    where: { id: rawTarget },
    include: { participants: { select: { userId: true } } },
  });
  if (thread && !thread.isGroup) {
    const other = thread.participants.find((p) => p.userId !== callerId);
    if (other) return other.userId;
  }

  return null;
}

async function isThreadMember(threadId: string, userId: string): Promise<boolean> {
  const part = await prisma.chatParticipant.findUnique({
    where: { threadId_userId: { threadId, userId } },
    select: { id: true },
  });
  return Boolean(part);
}

/**
 * Fetches an active CallSession and returns the verified peer userId ONLY if
 * `userId` is one of the two participants. Prevents relaying SDP/ICE or call
 * control events to arbitrary users.
 */
async function getVerifiedCallPeer(
  callId: string,
  userId: string,
): Promise<{ session: { id: string; callerId: string; calleeId: string; isVideo: boolean; status: string }; peerId: string } | null> {
  const session = await prisma.callSession.findUnique({
    where: { id: callId },
    select: { id: true, callerId: true, calleeId: true, isVideo: true, status: true },
  });
  if (!session) return null;
  if (session.callerId !== userId && session.calleeId !== userId) return null;
  const peerId = session.callerId === userId ? session.calleeId : session.callerId;
  return { session, peerId };
}

interface PendingCallInvite {
  callId: string;
  from: string;
  to: string;
  callerName: string;
  callerAvatar: string;
  isVideo: boolean;
  timer: NodeJS.Timeout;
}

const pendingCallInvites = new Map<string, PendingCallInvite>();

export function attachChatSocket(
  server: HttpServer,
  corsOrigin: string,
): SocketServer {
  const io = new SocketServer(server, {
    cors: { origin: corsOrigin === '*' ? true : corsOrigin.split(',') },
  });

  io.use((socket, next) => {
    const token = socket.handshake.auth?.token;
    if (!token || typeof token !== 'string') {
      next(new Error('Unauthorized'));
      return;
    }
    try {
      const decoded = verifyAccessToken(token);
      socket.data.userId = decoded.userId;
      next();
    } catch {
      next(new Error('Invalid token'));
    }
  });

  io.on('connection', async (socket) => {
    const userId = socket.data.userId as string;
    socket.join(`user:${userId}`);

    const now = new Date();
    await prisma.user
      .update({
        where: { id: userId },
        data: { status: 'ONLINE', lastSeenAt: now },
      })
      .catch(() => {});
    await emitPresenceToPermitted(userId, {
      id: userId,
      status: 'ONLINE',
      lastSeenAt: now,
    }).catch(() => {});

    // Deliver any pending call invite waiting while this user was offline.
    for (const invite of pendingCallInvites.values()) {
      if (invite.to === userId) {
        io.to(`user:${userId}`).emit('call:incoming', {
          callId: invite.callId,
          from: invite.from,
          callerName: invite.callerName,
          callerAvatar: invite.callerAvatar,
          isVideo: invite.isVideo,
        });
      }
    }

    socket.on('presence:set', async (raw) => {
      const parsed = presenceSetSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const next = parsed.data.status;
      const ts = new Date();
      await prisma.user
        .update({
          where: { id: userId },
          data: { status: next, lastSeenAt: ts },
        })
        .catch(() => {});
      await emitPresenceToPermitted(userId, {
        id: userId,
        status: next,
        lastSeenAt: ts,
      }).catch(() => {});
    });

    socket.on('thread:join', async (raw) => {
      const parsed = threadIdSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const threadId = parsed.data;
      if (!(await isThreadMember(threadId, userId))) {
        socket.emit('error:forbidden', { event: 'thread:join', threadId });
        return;
      }
      socket.join(threadId);
    });

    socket.on('thread:leave', (raw) => {
      const parsed = threadIdSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      socket.leave(parsed.data);
    });

    socket.on('typing:start', async (raw) => {
      const parsed = threadIdSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const threadId = parsed.data;
      if (!(await isThreadMember(threadId, userId))) return;

      const participants = await prisma.chatParticipant.findMany({
        where: { threadId, userId: { not: userId } },
        select: { userId: true },
      });
      for (const p of participants) {
        io.to(`user:${p.userId}`).emit('typing:update', {
          threadId,
          userId,
          isTyping: true,
        });
      }
    });

    socket.on('typing:stop', async (raw) => {
      const parsed = threadIdSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const threadId = parsed.data;
      if (!(await isThreadMember(threadId, userId))) return;

      const participants = await prisma.chatParticipant.findMany({
        where: { threadId, userId: { not: userId } },
        select: { userId: true },
      });
      for (const p of participants) {
        io.to(`user:${p.userId}`).emit('typing:update', {
          threadId,
          userId,
          isTyping: false,
        });
      }
    });

    // ---------------- Hardened Call Signaling ----------------

    socket.on('call:invite', async (raw) => {
      const parsed = callInviteSocketSchema.safeParse(raw);
      if (!parsed.success) {
        socket.emit('call:unavailable', { reason: 'Invalid call invite payload' });
        return;
      }
      const { to, callId, isVideo } = parsed.data;

      const targetUserId = await resolveTargetUserId(userId, to);
      if (!targetUserId || targetUserId === userId) {
        console.warn(`[CallSocket] unresolved target "${to}" from caller "${userId}"`);
        socket.emit('call:unavailable', {
          callId,
          code: 'NOT_REGISTERED',
          reason: 'User is not on Candy Messenger yet',
        });
        return;
      }

      if (await isBlockedBetween(userId, targetUserId)) {
        socket.emit('call:unavailable', {
          callId,
          code: 'BLOCKED',
          reason: 'Unable to reach this user (blocked)',
        });
        return;
      }

      // Always take caller identity from the database — NEVER trust client fields.
      const caller = await prisma.user.findUnique({
        where: { id: userId },
        select: { name: true, avatarUrl: true },
      });
      const callerName = caller?.name ?? 'Candy User';
      const callerAvatar = caller?.avatarUrl ?? '';

      // Create authoritative CallSession used to verify all subsequent signaling events.
      // Never proceed if session persistence fails, otherwise accept/offer/ICE would be dropped.
      try {
        await prisma.callSession.upsert({
          where: { id: callId },
          update: {
            callerId: userId,
            calleeId: targetUserId,
            isVideo,
            status: 'RINGING',
            endedAt: null,
          },
          create: {
            id: callId,
            callerId: userId,
            calleeId: targetUserId,
            isVideo,
            status: 'RINGING',
          },
        });
      } catch (err) {
        console.error('[CallSocket] Failed to create CallSession:', err);
        socket.emit('call:unavailable', {
          callId,
          code: 'DB_ERROR',
          reason: 'Call service temporarily unavailable',
        });
        return;
      }

      const targetRoom = io.sockets.adapter.rooms.get(`user:${targetUserId}`);
      const isOnline = Boolean(targetRoom && targetRoom.size > 0);

      socket.emit('call:resolved', {
        callId,
        targetUserId,
        isOnline,
      });

      if (!isOnline) {
        const existing = pendingCallInvites.get(callId);
        if (existing) clearTimeout(existing.timer);
        const timer = setTimeout(async () => {
          if (!pendingCallInvites.has(callId)) return;
          pendingCallInvites.delete(callId);
          await prisma.callSession
            .updateMany({
              where: { id: callId, status: 'RINGING' },
              data: { status: 'MISSED', endedAt: new Date() },
            })
            .catch(() => {});
          await notifyUser({
            userId: targetUserId,
            senderId: userId,
            type: 'CALL_MISSED',
            title: isVideo ? 'Missed Video Call' : 'Missed Voice Call',
            body: `Missed ${isVideo ? 'video ' : ''}call from ${callerName}`,
            data: { route: '/calls', callId, isVideo },
          }).catch(() => null);
          io.to(`user:${userId}`).emit('call:unavailable', {
            callId,
            reason: 'No answer',
          });
        }, 35_000);

        pendingCallInvites.set(callId, {
          callId,
          from: userId,
          to: targetUserId,
          callerName,
          callerAvatar,
          isVideo,
          timer,
        });
      } else {
        io.to(`user:${targetUserId}`).emit('call:incoming', {
          callId,
          from: userId,
          callerName,
          callerAvatar,
          isVideo,
        });
      }

      // Always trigger push hook for incoming calls (even if a socket looks
      // connected, mobile backgrounded sockets can be suspended by the OS).
      await notifyUser({
        userId: targetUserId,
        senderId: userId,
        type: 'CALL_INCOMING',
        title: isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
        body: `${callerName} is calling you...`,
        data: {
          route: '/incoming-call',
          callId,
          from: userId,
          isVideo,
        },
      }).catch(() => null);
    });

    socket.on('call:ringing', async (raw) => {
      const parsed = callRefSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified || verified.session.calleeId !== userId) return;

      const pending = pendingCallInvites.get(parsed.data.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(parsed.data.callId);
      }
      io.to(`user:${verified.peerId}`).emit('call:ringing', {
        from: userId,
        callId: parsed.data.callId,
      });
    });

    socket.on('call:accept', async (raw) => {
      const parsed = callRefSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const result = await atomicAcceptCallSession(parsed.data.callId, userId);
      if (!result.ok) {
        if (result.reason !== 'INVALID_CALL') {
          socket.emit('call:unavailable', {
            callId: parsed.data.callId,
            reason: 'Call is no longer available',
          });
        }
        return;
      }

      const pending = pendingCallInvites.get(parsed.data.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(parsed.data.callId);
      }
      io.to(`user:${result.session.callerId}`).emit('call:accept', {
        from: userId,
        callId: parsed.data.callId,
        acceptedAt: result.acceptedAt.toISOString(),
      });
      // Multi-device: dismiss ringing UI on this user's other active devices.
      socket.to(`user:${userId}`).emit('call:dismiss', {
        callId: parsed.data.callId,
        reason: 'ACCEPTED_ELSEWHERE',
      });
    });

    socket.on('call:reject', async (raw) => {
      const parsed = callRefSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const result = await atomicRejectCallSession(parsed.data.callId, userId);
      if (!result.ok) return;

      const pending = pendingCallInvites.get(parsed.data.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(parsed.data.callId);
      }
      const peerId =
        result.session.callerId === userId
          ? result.session.calleeId
          : result.session.callerId;
      io.to(`user:${peerId}`).emit('call:reject', {
        from: userId,
        callId: parsed.data.callId,
      });
      socket.to(`user:${userId}`).emit('call:dismiss', {
        callId: parsed.data.callId,
        reason: 'REJECTED_ELSEWHERE',
      });
    });

    socket.on('call:busy', async (raw) => {
      const parsed = callRefSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified) return;

      await prisma.callSession
        .update({
          where: { id: parsed.data.callId },
          data: { status: 'BUSY', endedAt: new Date() },
        })
        .catch(() => {});
      io.to(`user:${verified.peerId}`).emit('call:busy', {
        from: userId,
        callId: parsed.data.callId,
      });
    });

    socket.on('call:end', async (raw) => {
      const parsed = callEndSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const result = await atomicEndCallSession(
        parsed.data.callId,
        userId,
        Boolean(parsed.data.missed),
      );
      if (!result.ok) return;

      const pending = pendingCallInvites.get(parsed.data.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(parsed.data.callId);
      }
      const peerId =
        result.session.callerId === userId
          ? result.session.calleeId
          : result.session.callerId;

      io.to(`user:${peerId}`).emit('call:end', {
        from: userId,
        callId: parsed.data.callId,
        status: result.nextStatus,
      });

      if (
        (result.nextStatus === 'MISSED' || parsed.data.missed) &&
        result.session.callerId === userId
      ) {
        const caller = await prisma.user.findUnique({
          where: { id: userId },
          select: { name: true },
        });
        await notifyUser({
          userId: peerId,
          senderId: userId,
          type: 'CALL_MISSED',
          title: result.session.isVideo ? 'Missed Video Call' : 'Missed Voice Call',
          body: `Missed ${result.session.isVideo ? 'video ' : ''}call from ${caller?.name ?? 'Candy User'}`,
          data: {
            route: '/calls',
            callId: parsed.data.callId,
            isVideo: result.session.isVideo,
          },
        }).catch(() => null);
      }
    });

    socket.on('call:toggle-video', async (raw) => {
      const parsed = callToggleVideoSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified) return;
      io.to(`user:${verified.peerId}`).emit('call:toggle-video', {
        from: userId,
        callId: parsed.data.callId,
        enabled: parsed.data.enabled,
      });
    });

    socket.on('call:media-state', async (raw) => {
      const parsed = callMediaStateSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified) return;
      io.to(`user:${verified.peerId}`).emit('call:media-state', {
        from: userId,
        callId: parsed.data.callId,
        ...(parsed.data.audioMuted !== undefined
          ? { audioMuted: parsed.data.audioMuted }
          : {}),
        ...(parsed.data.videoEnabled !== undefined
          ? { videoEnabled: parsed.data.videoEnabled }
          : {}),
      });
    });

    socket.on('call:hold', async (raw) => {
      const parsed = callHoldSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified) return;
      io.to(`user:${verified.peerId}`).emit('call:hold', {
        from: userId,
        callId: parsed.data.callId,
        isOnHold: parsed.data.isOnHold,
      });
    });

    socket.on('call:resume', async (raw) => {
      const parsed = callRefSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified) return;
      io.to(`user:${verified.peerId}`).emit('call:hold', {
        from: userId,
        callId: parsed.data.callId,
        isOnHold: false,
      });
    });

    socket.on('call:offer', async (raw) => {
      const parsed = callOfferSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified || verified.session.status === 'ENDED' || verified.session.status === 'REJECTED') {
        return;
      }
      io.to(`user:${verified.peerId}`).emit('call:offer', {
        from: userId,
        callId: parsed.data.callId,
        isVideo: parsed.data.isVideo,
        sdp: parsed.data.sdp,
      });
    });

    socket.on('call:answer', async (raw) => {
      const parsed = callAnswerSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified || verified.session.status === 'ENDED' || verified.session.status === 'REJECTED') {
        return;
      }
      io.to(`user:${verified.peerId}`).emit('call:answer', {
        from: userId,
        callId: parsed.data.callId,
        sdp: parsed.data.sdp,
      });
    });

    socket.on('call:ice', async (raw) => {
      const parsed = callIceSocketSchema.safeParse(raw);
      if (!parsed.success) return;
      const verified = await getVerifiedCallPeer(parsed.data.callId, userId);
      if (!verified || verified.session.status === 'ENDED' || verified.session.status === 'REJECTED') {
        return;
      }
      io.to(`user:${verified.peerId}`).emit('call:ice', {
        from: userId,
        callId: parsed.data.callId,
        candidate: parsed.data.candidate,
      });
    });

    socket.on('disconnect', async () => {
      const room = io.sockets.adapter.rooms.get(`user:${userId}`);
      if (room && room.size > 0) return;
      const ts = new Date();
      await prisma.user
        .update({
          where: { id: userId },
          data: { status: 'OFFLINE', lastSeenAt: ts },
        })
        .catch(() => {});
      await emitPresenceToPermitted(userId, {
        id: userId,
        status: 'OFFLINE',
        lastSeenAt: ts,
      }).catch(() => {});
    });
  });

  return io;
}
