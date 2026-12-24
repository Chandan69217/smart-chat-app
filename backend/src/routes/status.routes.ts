import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { createStatusSchema } from '../validators/misc.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { AppError } from '../utils/appError';

export const statusRouter = Router();
statusRouter.use(requireAuth);

statusRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;

    // Original WhatsApp Status privacy:
    // Show my own statuses + statuses from mutual contacts (I saved their number
    // AND they saved my number, and neither party has blocked the other).
    const [myContacts, savedMe] = await Promise.all([
      prisma.contact.findMany({
        where: { ownerId: userId, targetUserId: { not: null }, isBlocked: false },
        select: { targetUserId: true, name: true },
      }),
      prisma.contact.findMany({
        where: { targetUserId: userId, isBlocked: false },
        select: { ownerId: true },
      }),
    ]);

    const savedNameByUserId = new Map<string, string>();
    const mySavedIds = new Set<string>();
    for (const c of myContacts) {
      if (c.targetUserId) {
        mySavedIds.add(c.targetUserId);
        if (c.name.trim().length > 0) {
          savedNameByUserId.set(c.targetUserId, c.name.trim());
        }
      }
    }
    const savedMeIds = new Set(savedMe.map((c) => c.ownerId));
    const mutualIds = Array.from(mySavedIds).filter((id) => savedMeIds.has(id));
    const visibleOwnerIds = [userId, ...mutualIds];

    const rows = await prisma.statusUpdate.findMany({
      where: {
        expiresAt: { gt: new Date() },
        userId: { in: visibleOwnerIds },
      },
      include: {
        user: { select: { id: true, name: true, avatarUrl: true } },
        views: { where: { viewerId: userId } },
      },
      orderBy: { createdAt: 'asc' },
    });

    const grouped = new Map<string, any>();
    for (const s of rows) {
      const displayName =
        s.userId === userId
          ? 'My Status'
          : (savedNameByUserId.get(s.userId) ?? s.user.name);
      const existing = grouped.get(s.userId) ?? {
        contactId: s.userId,
        name: displayName,
        avatarUrl: s.user.avatarUrl,
        isMine: s.userId === userId,
        items: [],
      };
      existing.items.push({
        id: s.id,
        text: s.text,
        caption: s.caption,
        imageUrl: s.imageUrl,
        bgStartHex: s.bgStartHex,
        bgEndHex: s.bgEndHex,
        likes: s.likes,
        isViewed: s.views.length > 0,
        createdAt: s.createdAt,
        expiresAt: s.expiresAt,
      });
      grouped.set(s.userId, existing);
    }

    res.json({ success: true, statuses: Array.from(grouped.values()) });
  } catch (err) {
    next(err);
  }
});

statusRouter.post(
  '/',
  validate({ body: createStatusSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000);
      const status = await prisma.statusUpdate.create({
        data: {
          userId: req.userId!,
          text: req.body.text,
          caption: req.body.caption,
          imageUrl: req.body.imageUrl,
          bgStartHex: req.body.bgStartHex,
          bgEndHex: req.body.bgEndHex,
          expiresAt,
        },
      });
      res.status(201).json({ success: true, status });
    } catch (err) {
      next(err);
    }
  },
);

statusRouter.post(
  '/:id/view',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const id = String(req.params.id);
      await prisma.statusView.upsert({
        where: { statusId_viewerId: { statusId: id, viewerId: req.userId! } },
        update: {},
        create: { statusId: id, viewerId: req.userId! },
      });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

statusRouter.post(
  '/:id/like',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const status = await prisma.statusUpdate.update({
        where: { id: String(req.params.id) },
        data: { likes: { increment: 1 } },
      });
      res.json({ success: true, likes: status.likes });
    } catch (err) {
      next(err);
    }
  },
);

statusRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const existing = await prisma.statusUpdate.findUnique({
        where: { id: String(req.params.id) },
      });
      if (!existing || existing.userId !== req.userId!) {
        throw new AppError(403, 'Cannot delete another user status', 'FORBIDDEN');
      }
      await prisma.statusUpdate.delete({ where: { id: existing.id } });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);
