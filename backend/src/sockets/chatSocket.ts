import { Server as HttpServer } from 'http';
import { Server as SocketServer } from 'socket.io';
import { verifyAccessToken } from '../lib/jwt';
import { prisma } from '../lib/prisma';
import { notifyUser } from '../services/notificationService';

/**
 * Resolves a peer identifier coming from the Flutter client (which may be a
 * User ID, a Contact ID, or a 1-on-1 ChatThread ID) to the actual User ID.
 */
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
    select: { targetUserId: true },
  });
  if (contact?.targetUserId) return contact.targetUserId;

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
    // Personal room for notifications, incoming calls, and profile sync events.
    socket.join(`user:${userId}`);
    await prisma.user
      .update({
        where: { id: userId },
        data: { status: 'ONLINE', lastSeenAt: new Date() },
      })
      .catch(() => {});
    io.emit('presence:update', { id: userId, status: 'ONLINE', lastSeenAt: new Date() });

    // Deliver any pending call invite waiting while this user was offline.
    for (const [callId, invite] of pendingCallInvites.entries()) {
      if (invite.to === userId) {
        io.to(`user:${userId}`).emit('call:incoming', {
          callId: invite.callId,
          from: invite.from,
          callerName: invite.callerName,
          callerAvatar: invite.callerAvatar,
          isVideo: invite.isVideo,
        });
        // Keep pending until callee emits call:ringing / accept / reject or timer expires.
        pendingCallInvites.set(callId, invite);
      }
    }

    // Explicit foreground / background presence updates from app lifecycle.
    socket.on('presence:set', async (payload: { status?: 'ONLINE' | 'OFFLINE' | 'AWAY' | 'BUSY' }) => {
      const next = payload?.status === 'ONLINE'
        ? 'ONLINE'
        : payload?.status === 'AWAY'
          ? 'AWAY'
          : payload?.status === 'BUSY'
            ? 'BUSY'
            : 'OFFLINE';
      const now = new Date();
      await prisma.user
        .update({
          where: { id: userId },
          data: { status: next, lastSeenAt: now },
        })
        .catch(() => {});
      io.emit('presence:update', { id: userId, status: next, lastSeenAt: now });
    });

    socket.on('thread:join', (threadId: string) => {
      socket.join(threadId);
    });

    socket.on('thread:leave', (threadId: string) => {
      socket.leave(threadId);
    });

    socket.on('typing:start', (threadId: string) => {
      socket
        .to(threadId)
        .emit('typing:update', { threadId, userId, isTyping: true });
    });

    socket.on('typing:stop', (threadId: string) => {
      socket
        .to(threadId)
        .emit('typing:update', { threadId, userId, isTyping: false });
    });

    // ---------------- Real-time Audio & Video Call Signaling ----------------

    socket.on(
      'call:invite',
      async (payload: {
        to: string;
        callId: string;
        isVideo: boolean;
        callerName?: string;
        callerAvatar?: string;
      }) => {
        const targetUserId = await resolveTargetUserId(userId, payload.to);
        if (!targetUserId) {
          socket.emit('call:unavailable', {
            callId: payload.callId,
            reason: 'User is not on Candy Messenger yet',
          });
          return;
        }

        const caller = await prisma.user.findUnique({
          where: { id: userId },
          select: { name: true, avatarUrl: true },
        });
        const callerName = payload.callerName ?? caller?.name ?? 'Candy User';
        const callerAvatar = payload.callerAvatar ?? caller?.avatarUrl ?? '';

        const targetRoom = io.sockets.adapter.rooms.get(`user:${targetUserId}`);
        const isOnline = Boolean(targetRoom && targetRoom.size > 0);

        // Return resolved peer userId so caller targets the exact user room for ICE/SDP.
        socket.emit('call:resolved', {
          callId: payload.callId,
          targetUserId,
          isOnline,
        });

        if (!isOnline) {
          // Keep caller on "Calling..." (do NOT emit call:ringing or hang up immediately).
          // If the recipient opens the app within 35s, deliver call:incoming right away.
          const existing = pendingCallInvites.get(payload.callId);
          if (existing) clearTimeout(existing.timer);
          const timer = setTimeout(async () => {
            if (!pendingCallInvites.has(payload.callId)) return;
            pendingCallInvites.delete(payload.callId);
            await notifyUser({
              userId: targetUserId,
              senderId: userId,
              type: 'CALL_MISSED',
              title: payload.isVideo ? 'Missed Video Call' : 'Missed Voice Call',
              body: `Missed ${payload.isVideo ? 'video ' : ''}call from ${callerName}`,
              data: { route: '/calls', callId: payload.callId, isVideo: payload.isVideo },
            }).catch(() => null);
            io.to(`user:${userId}`).emit('call:unavailable', {
              callId: payload.callId,
              reason: 'No answer',
            });
          }, 35_000);

          pendingCallInvites.set(payload.callId, {
            callId: payload.callId,
            from: userId,
            to: targetUserId,
            callerName,
            callerAvatar,
            isVideo: payload.isVideo,
            timer,
          });
          return;
        }

        io.to(`user:${targetUserId}`).emit('call:incoming', {
          callId: payload.callId,
          from: userId,
          callerName,
          callerAvatar,
          isVideo: payload.isVideo,
        });

        await notifyUser({
          userId: targetUserId,
          senderId: userId,
          type: 'CALL_INCOMING',
          title: payload.isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
          body: `${callerName} is calling you...`,
          data: {
            route: '/incoming-call',
            callId: payload.callId,
            from: userId,
            isVideo: payload.isVideo,
          },
        }).catch(() => null);
      },
    );

    socket.on('call:ringing', (payload: { to: string; callId: string }) => {
      const pending = pendingCallInvites.get(payload.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(payload.callId);
      }
      io.to(`user:${payload.to}`).emit('call:ringing', {
        from: userId,
        callId: payload.callId,
      });
    });

    socket.on('call:accept', (payload: { to: string; callId: string }) => {
      const pending = pendingCallInvites.get(payload.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(payload.callId);
      }
      io.to(`user:${payload.to}`).emit('call:accept', {
        from: userId,
        callId: payload.callId,
      });
    });

    socket.on('call:reject', (payload: { to: string; callId: string }) => {
      const pending = pendingCallInvites.get(payload.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(payload.callId);
      }
      io.to(`user:${payload.to}`).emit('call:reject', {
        from: userId,
        callId: payload.callId,
      });
    });

    socket.on('call:busy', (payload: { to: string; callId: string }) => {
      io.to(`user:${payload.to}`).emit('call:busy', {
        from: userId,
        callId: payload.callId,
      });
    });

    socket.on('call:end', async (payload: { to: string; callId: string; missed?: boolean; isVideo?: boolean }) => {
      const pending = pendingCallInvites.get(payload.callId);
      if (pending) {
        clearTimeout(pending.timer);
        pendingCallInvites.delete(payload.callId);
      }
      io.to(`user:${payload.to}`).emit('call:end', {
        from: userId,
        callId: payload.callId,
      });
      if (payload.missed) {
        const caller = await prisma.user.findUnique({
          where: { id: userId },
          select: { name: true },
        });
        await notifyUser({
          userId: payload.to,
          senderId: userId,
          type: 'CALL_MISSED',
          title: payload.isVideo ? 'Missed Video Call' : 'Missed Voice Call',
          body: `Missed ${payload.isVideo ? 'video ' : ''}call from ${caller?.name ?? 'Candy User'}`,
          data: { route: '/calls', callId: payload.callId, isVideo: Boolean(payload.isVideo) },
        }).catch(() => null);
      }
    });

    socket.on(
      'call:toggle-video',
      (payload: { to: string; callId: string; enabled: boolean }) => {
        io.to(`user:${payload.to}`).emit('call:toggle-video', {
          from: userId,
          callId: payload.callId,
          enabled: payload.enabled,
        });
      },
    );

    socket.on(
      'call:offer',
      (payload: { to: string; callId?: string; sdp: unknown; isVideo: boolean }) => {
        io.to(`user:${payload.to}`).emit('call:offer', {
          from: userId,
          ...payload,
        });
      },
    );

    socket.on(
      'call:answer',
      (payload: { to: string; callId?: string; sdp: unknown }) => {
        io.to(`user:${payload.to}`).emit('call:answer', {
          from: userId,
          ...payload,
        });
      },
    );

    socket.on(
      'call:ice',
      (payload: { to: string; callId?: string; candidate: unknown }) => {
        io.to(`user:${payload.to}`).emit('call:ice', {
          from: userId,
          ...payload,
        });
      },
    );

    socket.on('disconnect', async () => {
      // Only mark OFFLINE if the user has no other active socket connections.
      const room = io.sockets.adapter.rooms.get(`user:${userId}`);
      if (room && room.size > 0) return;
      const now = new Date();
      await prisma.user
        .update({
          where: { id: userId },
          data: { status: 'OFFLINE', lastSeenAt: now },
        })
        .catch(() => {});
      io.emit('presence:update', { id: userId, status: 'OFFLINE', lastSeenAt: now });
    });
  });

  return io;
}
