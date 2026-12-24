import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { getSocketServer } from '../lib/socketHub';
import { updateSettingsSchema, linkDeviceSchema } from '../validators/misc.validators';
import { idParamSchema } from '../validators/contacts.validators';

export const settingsRouter = Router();
settingsRouter.use(requireAuth);

settingsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.userId! },
      select: {
        lastSeenVisibility: true,
        profilePhotoVisibility: true,
        aboutVisibility: true,
        readReceipts: true,
        disappearingDefault: true,
        enterIsSend: true,
        fontSizeScale: true,
        wallpaperIndex: true,
        chatLockPin: true,
        conversationTones: true,
        messageNotifications: true,
        groupNotifications: true,
        callRingtone: true,
        vibrate: true,
        showPreviews: true,
        twoStepVerification: true,
        appLock: true,
        autoDownloadWifi: true,
        autoDownloadCellular: true,
        cacheSizeMb: true,
        linkedDevices: { orderBy: { lastActiveAt: 'desc' } },
      },
    });
    res.json({ success: true, settings: user });
  } catch (err) {
    next(err);
  }
});

settingsRouter.patch(
  '/',
  validate({ body: updateSettingsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const updated = await prisma.user.update({
        where: { id: req.userId! },
        data: req.body,
        select: {
          lastSeenVisibility: true,
          profilePhotoVisibility: true,
          aboutVisibility: true,
          readReceipts: true,
          disappearingDefault: true,
          enterIsSend: true,
          fontSizeScale: true,
          wallpaperIndex: true,
          chatLockPin: true,
          conversationTones: true,
          messageNotifications: true,
          groupNotifications: true,
          callRingtone: true,
          vibrate: true,
          showPreviews: true,
          twoStepVerification: true,
          appLock: true,
          autoDownloadWifi: true,
          autoDownloadCellular: true,
          cacheSizeMb: true,
        },
      });
      if (req.body.lastSeenVisibility !== undefined) {
        getSocketServer()?.emit('presence:update', {
          id: req.userId!,
          visibilityChanged: true,
        });
      }
      res.json({ success: true, settings: updated });
    } catch (err) {
      next(err);
    }
  },
);

settingsRouter.post(
  '/devices',
  validate({ body: linkDeviceSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const device = await prisma.linkedDevice.create({
        data: {
          userId: req.userId!,
          name: req.body.name,
          platform: req.body.platform,
        },
      });
      res.status(201).json({ success: true, device });
    } catch (err) {
      next(err);
    }
  },
);

settingsRouter.delete(
  '/devices/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      await prisma.linkedDevice.deleteMany({
        where: { id: String(req.params.id), userId: req.userId! },
      });
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);
