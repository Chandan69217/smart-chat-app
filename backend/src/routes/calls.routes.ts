import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { createCallSchema } from '../validators/misc.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { notifyUser } from '../services/notificationService';
import { getSocketServer } from '../lib/socketHub';
import {
  atomicAcceptCallSession,
  atomicEndCallSession,
  atomicRejectCallSession,
  getIceServers,
} from '../services/callSessionService';
import { AppError } from '../utils/appError';

export const callsRouter = Router();
callsRouter.use(requireAuth);

callsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const calls = await prisma.callRecord.findMany({
      where: {
        OR: [{ callerId: req.userId! }, { calleeId: req.userId! }],
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
    res.json({ success: true, calls });
  } catch (err) {
    next(err);
  }
});

callsRouter.post(
  '/',
  validate({ body: createCallSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const record = await prisma.callRecord.create({
        data: {
          callerId: req.userId!,
          calleeId: req.body.calleeId,
          contactName: req.body.contactName,
          avatarUrl: req.body.avatarUrl,
          isVideo: req.body.isVideo,
          direction: req.body.direction,
          durationLabel: req.body.durationLabel,
        },
      });
      if (record.calleeId) {
        const caller = await prisma.user.findUnique({
          where: { id: req.userId! },
          select: { name: true },
        });
        const label = record.isVideo ? 'video call' : 'voice call';
        await notifyUser({
          userId: record.calleeId,
          senderId: req.userId!,
          type: record.direction === 'MISSED' ? 'CALL_MISSED' : 'CALL_INCOMING',
          title: record.direction === 'MISSED' ? 'Missed Call' : 'Incoming Call',
          body: `${caller?.name ?? 'Someone'} ${record.direction === 'MISSED' ? 'tried to reach you on a' : 'is calling you via'} ${label}`,
          data: { route: '/calls', callId: record.id, isVideo: record.isVideo },
        }).catch(() => null);
      }
      res.status(201).json({ success: true, call: record });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.get('/ice-servers', (_req, res) => {
  res.json({ success: true, iceServers: getIceServers() });
});

callsRouter.get(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const session = await prisma.callSession.findUnique({
        where: { id: String(req.params.id) },
        include: {
          caller: { select: { id: true, name: true, avatarUrl: true } },
          callee: { select: { id: true, name: true, avatarUrl: true } },
        },
      });
      if (
        !session ||
        (session.callerId !== userId && session.calleeId !== userId)
      ) {
        throw new AppError(404, 'Call session not found', 'NOT_FOUND');
      }
      res.json({ success: true, call: session });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.post(
  '/:id/accept',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const callId = String(req.params.id);
      const userId = req.userId!;
      const result = await atomicAcceptCallSession(callId, userId);
      if (!result.ok) {
        throw new AppError(
          result.reason === 'INVALID_CALL' ? 403 : 409,
          result.reason === 'INVALID_CALL'
            ? 'Not authorized to accept this call'
            : 'Call is no longer available',
          result.reason,
        );
      }
      const io = getSocketServer();
      io?.to(`user:${result.session.callerId}`).emit('call:accept', {
        from: userId,
        callId,
        acceptedAt: result.acceptedAt.toISOString(),
      });
      io?.to(`user:${userId}`).emit('call:dismiss', { callId, reason: 'ACCEPTED_ELSEWHERE' });
      res.json({
        success: true,
        callId,
        acceptedAt: result.acceptedAt.toISOString(),
      });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.post(
  '/:id/reject',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const callId = String(req.params.id);
      const userId = req.userId!;
      const result = await atomicRejectCallSession(callId, userId);
      if (!result.ok) {
        throw new AppError(
          result.reason === 'INVALID_CALL' ? 403 : 409,
          'Call is no longer ringing',
          result.reason,
        );
      }
      const peerId =
        result.session.callerId === userId
          ? result.session.calleeId
          : result.session.callerId;
      const io = getSocketServer();
      io?.to(`user:${peerId}`).emit('call:reject', { from: userId, callId });
      io?.to(`user:${userId}`).emit('call:dismiss', { callId, reason: 'REJECTED_ELSEWHERE' });
      res.json({ success: true, callId });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.post(
  '/:id/end',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const callId = String(req.params.id);
      const userId = req.userId!;
      const missed = req.body?.missed === true;
      const result = await atomicEndCallSession(callId, userId, missed);
      if (!result.ok) {
        throw new AppError(
          result.reason === 'INVALID_CALL' ? 403 : 409,
          'Call already ended',
          result.reason,
        );
      }
      const peerId =
        result.session.callerId === userId
          ? result.session.calleeId
          : result.session.callerId;
      getSocketServer()?.to(`user:${peerId}`).emit('call:end', {
        from: userId,
        callId,
        status: result.nextStatus,
      });
      res.json({ success: true, callId, status: result.nextStatus });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.post('/link', (_req, res) => {
  const code = Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
  res.json({ success: true, link: `https://call.candy.app/${code}` });
});

callsRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      await prisma.callRecord.deleteMany({
        where: {
          id: String(req.params.id),
          OR: [{ callerId: userId }, { calleeId: userId }],
        },
      });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

callsRouter.delete('/', async (req: AuthRequest, res, next) => {
  try {
    await prisma.callRecord.deleteMany({
      where: {
        OR: [{ callerId: req.userId! }, { calleeId: req.userId! }],
      },
    });
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
