import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { idParamSchema } from '../validators/contacts.validators';
import {
  registerPushTokenSchema,
  testNotificationSchema,
} from '../validators/notifications.validators';
import { notifyUser } from '../services/notificationService';
import { AppError } from '../utils/appError';

export const notificationsRouter = Router();
notificationsRouter.use(requireAuth);

// GET /api/notifications — list recent notifications + unread count
notificationsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const [notifications, unreadCount] = await Promise.all([
      prisma.notification.findMany({
        where: { userId },
        orderBy: { createdAt: 'desc' },
        take: 100,
      }),
      prisma.notification.count({
        where: { userId, isRead: false },
      }),
    ]);

    res.json({ success: true, notifications, unreadCount });
  } catch (err) {
    next(err);
  }
});

// PATCH /api/notifications/:id/read — mark single notification as read
notificationsRouter.patch(
  '/:id/read',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const existing = await prisma.notification.findFirst({
        where: { id: String(req.params.id), userId: req.userId! },
      });
      if (!existing) throw new AppError(404, 'Notification not found', 'NOT_FOUND');
      const updated = await prisma.notification.update({
        where: { id: existing.id },
        data: { isRead: true },
      });
      res.json({ success: true, notification: updated });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/notifications/read-all — mark all notifications as read
notificationsRouter.post('/read-all', async (req: AuthRequest, res, next) => {
  try {
    await prisma.notification.updateMany({
      where: { userId: req.userId!, isRead: false },
      data: { isRead: true },
    });
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/notifications/:id — delete notification
notificationsRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      await prisma.notification.deleteMany({
        where: { id: String(req.params.id), userId: req.userId! },
      });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/notifications/push-token — register device push token (FCM/APNs)
notificationsRouter.post(
  '/push-token',
  validate({ body: registerPushTokenSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      await prisma.user.update({
        where: { id: req.userId! },
        data: { pushToken: req.body.token },
      });
      res.json({ success: true, message: 'Push token registered' });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/notifications/test — trigger a real notification to current user
notificationsRouter.post(
  '/test',
  validate({ body: testNotificationSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const notification = await notifyUser({
        userId: req.userId!,
        type: 'SYSTEM',
        title: req.body.title ?? 'Candy Messenger',
        body: req.body.body ?? 'Notifications are working great!',
        data: { route: '/notifications' },
      });
      res.status(201).json({ success: true, notification });
    } catch (err) {
      next(err);
    }
  },
);
