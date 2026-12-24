import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { signAccessToken } from '../lib/jwt';
import { env } from '../config/env';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  requestOtpSchema,
  verifyOtpSchema,
  updateProfileSchema,
  presenceSchema,
} from '../validators/auth.validators';
import { smsService } from '../services/smsService';
import { getSocketServer } from '../lib/socketHub';
import { AppError } from '../utils/appError';

export const authRouter = Router();

function normalizePhone(phone: string): string {
  const digits = phone.replace(/[^\d+]/g, '');
  return digits.startsWith('+') ? digits : `+${digits}`;
}

authRouter.post(
  '/request-otp',
  validate({ body: requestOtpSchema }),
  async (req, res, next) => {
    try {
      const phone = normalizePhone(req.body.phone);
      const otpCode = Math.floor(100000 + Math.random() * 900000).toString();
      const otpExpiresAt = new Date(Date.now() + 5 * 60 * 1000);

      await prisma.user.upsert({
        where: { phone },
        update: { otpCode, otpExpiresAt },
        create: { phone, otpCode, otpExpiresAt, name: 'Candy User' },
      });

      const smsResult = await smsService.sendOtp(phone, otpCode);

      res.json({
        success: true,
        message: 'OTP sent successfully',
        provider: smsResult.provider,
        expiresInSeconds: 300,
        ...(env.DEV_RETURN_OTP ? { devOtp: otpCode } : {}),
      });
    } catch (err) {
      next(err);
    }
  },
);

authRouter.post(
  '/verify-otp',
  validate({ body: verifyOtpSchema }),
  async (req, res, next) => {
    try {
      const phone = normalizePhone(req.body.phone);
      const code = req.body.code as string;

      const user = await prisma.user.findUnique({ where: { phone } });
      if (!user || !user.otpCode || !user.otpExpiresAt) {
        throw new AppError(400, 'Please request a new OTP first', 'OTP_MISSING');
      }
      if (user.otpExpiresAt < new Date()) {
        throw new AppError(400, 'OTP has expired', 'OTP_EXPIRED');
      }
      if (user.otpCode !== code) {
        throw new AppError(400, 'Invalid OTP code', 'OTP_INVALID');
      }

      const updated = await prisma.user.update({
        where: { id: user.id },
        data: { otpCode: null, otpExpiresAt: null, status: 'ONLINE', lastSeenAt: new Date() },
        select: {
          id: true,
          phone: true,
          name: true,
          bio: true,
          avatarUrl: true,
          status: true,
          createdAt: true,
          updatedAt: true,
        },
      });

      const isNewUser =
        updated.name === 'Candy User' ||
        Math.abs(updated.updatedAt.getTime() - updated.createdAt.getTime()) < 5000;

      const token = signAccessToken({ userId: updated.id, phone: updated.phone });
      res.json({
        success: true,
        isNewUser,
        token,
        user: {
          id: updated.id,
          phone: updated.phone,
          name: updated.name,
          bio: updated.bio,
          avatarUrl: updated.avatarUrl,
          status: updated.status,
        },
      });
    } catch (err) {
      next(err);
    }
  },
);

authRouter.get('/me', requireAuth, async (req: AuthRequest, res, next) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.userId! },
      select: {
        id: true,
        phone: true,
        name: true,
        bio: true,
        avatarUrl: true,
        status: true,
        lastSeenAt: true,
      },
    });
    if (!user) throw new AppError(404, 'User not found', 'NOT_FOUND');
    res.json({ success: true, user });
  } catch (err) {
    next(err);
  }
});

authRouter.post(
  '/presence',
  requireAuth,
  validate({ body: presenceSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const updated = await prisma.user.update({
        where: { id: req.userId! },
        data: { status: req.body.status, lastSeenAt: new Date() },
        select: { id: true, status: true, lastSeenAt: true },
      });
      getSocketServer()?.emit('presence:update', updated);
      res.json({ success: true, ...updated });
    } catch (err) {
      next(err);
    }
  },
);

authRouter.patch(
  '/me',
  requireAuth,
  validate({ body: updateProfileSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const data = { ...req.body };
      if (data.phone) data.phone = normalizePhone(data.phone);
      const user = await prisma.user.update({
        where: { id: req.userId! },
        data,
        select: {
          id: true,
          phone: true,
          name: true,
          bio: true,
          avatarUrl: true,
          status: true,
        },
      });

      // Keep referencing contact entries in sync with updated profile data.
      await prisma.contact.updateMany({
        where: { targetUserId: user.id },
        data: {
          ...(data.bio !== undefined ? { about: user.bio } : {}),
          ...(data.avatarUrl !== undefined ? { avatarUrl: user.avatarUrl } : {}),
        },
      });

      getSocketServer()?.emit('profile:updated', user);
      res.json({ success: true, user });
    } catch (err) {
      next(err);
    }
  },
);
