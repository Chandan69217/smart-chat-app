import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { hashPin, verifyPinHash } from '../lib/crypto';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  updateSettingsSchema,
  setChatLockPinSchema,
  verifyChatLockPinSchema,
  linkDeviceSchema,
} from '../validators/misc.validators';
import { idParamSchema } from '../validators/contacts.validators';
import { emitPresenceToPermitted } from '../utils/presence';
import { AppError } from '../utils/appError';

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
        chatLockPinHash: true,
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
    if (!user) throw new AppError(404, 'User not found', 'NOT_FOUND');

    const { chatLockPinHash, ...safe } = user;
    res.json({
      success: true,
      settings: {
        ...safe,
        hasChatLockPin: Boolean(chatLockPinHash),
      },
    });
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
          chatLockPinHash: true,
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
        await emitPresenceToPermitted(req.userId!, {
          id: req.userId!,
          visibilityChanged: true,
        });
      }
      const { chatLockPinHash, ...safe } = updated;
      res.json({
        success: true,
        settings: {
          ...safe,
          hasChatLockPin: Boolean(chatLockPinHash),
        },
      });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/settings/chat-lock-pin — set or change user's hashed chat lock PIN
settingsRouter.post(
  '/chat-lock-pin',
  validate({ body: setChatLockPinSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const user = await prisma.user.findUnique({
        where: { id: req.userId! },
        select: { chatLockPinHash: true },
      });
      if (user?.chatLockPinHash) {
        if (
          !req.body.currentPin ||
          !verifyPinHash(req.body.currentPin, user.chatLockPinHash)
        ) {
          throw new AppError(403, 'Current PIN is incorrect', 'INVALID_PIN');
        }
      }

      await prisma.user.update({
        where: { id: req.userId! },
        data: {
          chatLockPin: null,
          chatLockPinHash: hashPin(req.body.pin),
        },
      });
      res.json({ success: true, hasChatLockPin: true });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/settings/chat-lock-pin/verify
settingsRouter.post(
  '/chat-lock-pin/verify',
  validate({ body: verifyChatLockPinSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const user = await prisma.user.findUnique({
        where: { id: req.userId! },
        select: { chatLockPinHash: true },
      });
      if (!user?.chatLockPinHash) {
        res.json({ success: true, valid: false, hasPin: false });
        return;
      }
      res.json({
        success: true,
        valid: verifyPinHash(req.body.pin, user.chatLockPinHash),
        hasPin: true,
      });
    } catch (err) {
      next(err);
    }
  },
);

// Device linking disabled until Phase 5 QR session protocol.
settingsRouter.post(
  '/devices',
  validate({ body: linkDeviceSchema }),
  (_req, _res, next) => {
    next(
      new AppError(
        501,
        'QR device linking is not yet available (scheduled for Phase 5)',
        'NOT_IMPLEMENTED',
      ),
    );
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
