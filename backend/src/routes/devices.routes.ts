import crypto from 'crypto';
import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { idParamSchema } from '../validators/contacts.validators';
import { AppError } from '../utils/appError';

export const devicesRouter = Router();
devicesRouter.use(requireAuth);

const registerDeviceSchema = z.object({
  deviceToken: z.string().trim().min(10).max(4096),
  platform: z.enum(['ANDROID', 'IOS', 'WEB']),
  deviceId: z.string().trim().min(1).max(255).optional(),
  isVoip: z.boolean().default(false),
});

function hashToken(token: string): string {
  return crypto.createHash('sha256').update(token).digest('hex');
}

// POST /api/devices/register — multi-device push token registration (FCM / APNs VoIP)
devicesRouter.post(
  '/register',
  validate({ body: registerDeviceSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const { deviceToken, platform, deviceId, isVoip } = req.body;
      const tokenHash = hashToken(deviceToken);

      const device = await prisma.userDevice.upsert({
        where: { tokenHash },
        update: {
          userId,
          deviceToken,
          platform,
          deviceId,
          isVoip,
          isActive: true,
        },
        create: {
          userId,
          deviceToken,
          tokenHash,
          platform,
          deviceId,
          isVoip,
          isActive: true,
        },
        select: {
          id: true,
          platform: true,
          deviceId: true,
          isVoip: true,
          isActive: true,
          updatedAt: true,
        },
      });

      res.status(201).json({ success: true, device });
    } catch (err) {
      next(err);
    }
  },
);

// GET /api/devices — list caller's active registered push devices (never returns raw tokens)
devicesRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const devices = await prisma.userDevice.findMany({
      where: { userId: req.userId!, isActive: true },
      select: {
        id: true,
        platform: true,
        deviceId: true,
        isVoip: true,
        isActive: true,
        updatedAt: true,
      },
      orderBy: { updatedAt: 'desc' },
    });
    res.json({ success: true, devices });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/devices/:id — revoke a push device registration
devicesRouter.delete(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const result = await prisma.userDevice.updateMany({
        where: { id: String(req.params.id), userId: req.userId! },
        data: { isActive: false },
      });
      if (result.count === 0) {
        throw new AppError(404, 'Device not found', 'NOT_FOUND');
      }
      res.json({ success: true });
    } catch (err) {
      next(err);
    }
  },
);
