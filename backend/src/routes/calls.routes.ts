import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { createCallSchema } from '../validators/misc.validators';
import { notifyUser } from '../services/notificationService';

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

callsRouter.post('/link', (_req, res) => {
  const code = Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
  res.json({ success: true, link: `https://call.candy.app/${code}` });
});

callsRouter.delete('/', async (req: AuthRequest, res, next) => {
  try {
    await prisma.callRecord.deleteMany({
      where: { callerId: req.userId! },
    });
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
