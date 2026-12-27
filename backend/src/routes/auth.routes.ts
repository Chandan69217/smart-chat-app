import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { prisma } from '../lib/prisma';
import { signAccessToken } from '../lib/jwt';
import { generateOtpCode, hashOtp, verifyOtpHash } from '../lib/crypto';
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
import {
  emitPresenceToPermitted,
  emitProfileToPermitted,
} from '../utils/presence';
import { AppError } from '../utils/appError';

export const authRouter = Router();

const MAX_OTP_ATTEMPTS = 5;
const OTP_LOCK_MS = 15 * 60 * 1000;
const OTP_TTL_MS = 5 * 60 * 1000;

function normalizePhone(phone: string): string {
  const digits = phone.replace(/[^\d+]/g, '');
  return digits.startsWith('+') ? digits : `+${digits}`;
}

const requestOtpLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 5,
  keyGenerator: (req) => `${req.ip}:${String(req.body?.phone ?? '')}`,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error: 'RATE_LIMITED',
    message: 'Too many OTP requests. Please wait a few minutes and try again.',
  },
});

const verifyOtpLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 15,
  keyGenerator: (req) => `${req.ip}:${String(req.body?.phone ?? '')}`,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error: 'RATE_LIMITED',
    message: 'Too many OTP verification attempts. Please wait and try again.',
  },
});

authRouter.post(
  '/request-otp',
  validate({ body: requestOtpSchema }),
  requestOtpLimiter,
  async (req, res, next) => {
    try {
      const phone = normalizePhone(req.body.phone);
      const existing = await prisma.user.findUnique({
        where: { phone },
        select: { otpLockedUntil: true },
      });
      if (existing?.otpLockedUntil && existing.otpLockedUntil > new Date()) {
        throw new AppError(
          429,
          'Too many failed attempts. Please try again later.',
          'OTP_LOCKED',
        );
      }

      const otpCode = generateOtpCode();
      const otpHash = hashOtp(phone, otpCode);
      const otpExpiresAt = new Date(Date.now() + OTP_TTL_MS);

      await prisma.user.upsert({
        where: { phone },
        update: {
          otpCode: null,
          otpHash,
          otpAttempts: 0,
          otpLockedUntil: null,
          otpExpiresAt,
        },
        create: {
          phone,
          otpCode: null,
          otpHash,
          otpAttempts: 0,
          otpExpiresAt,
          name: 'Candy User',
        },
      });

      const smsResult = await smsService.sendOtp(phone, otpCode);

      res.json({
        success: true,
        message: 'OTP sent successfully',
        provider: smsResult.provider,
        expiresInSeconds: Math.floor(OTP_TTL_MS / 1000),
        ...(env.NODE_ENV !== 'production' && env.DEV_RETURN_OTP
          ? { devOtp: otpCode }
          : {}),
      });
    } catch (err) {
      next(err);
    }
  },
);

authRouter.post(
  '/verify-otp',
  validate({ body: verifyOtpSchema }),
  verifyOtpLimiter,
  async (req, res, next) => {
    try {
      const phone = normalizePhone(req.body.phone);
      const code = req.body.code as string;

      const user = await prisma.user.findUnique({ where: { phone } });
      if (!user || !user.otpHash || !user.otpExpiresAt) {
        throw new AppError(400, 'Please request a new OTP first', 'OTP_MISSING');
      }
      if (user.otpLockedUntil && user.otpLockedUntil > new Date()) {
        throw new AppError(
          429,
          'Too many failed attempts. Please wait and request a new OTP.',
          'OTP_LOCKED',
        );
      }
      if (user.otpExpiresAt < new Date()) {
        throw new AppError(400, 'OTP has expired', 'OTP_EXPIRED');
      }

      if (!verifyOtpHash(phone, code, user.otpHash)) {
        const nextAttempts = user.otpAttempts + 1;
        const locked = nextAttempts >= MAX_OTP_ATTEMPTS;
        await prisma.user.update({
          where: { id: user.id },
          data: {
            otpAttempts: nextAttempts,
            ...(locked
              ? {
                  otpHash: null,
                  otpExpiresAt: null,
                  otpLockedUntil: new Date(Date.now() + OTP_LOCK_MS),
                }
              : {}),
          },
        });
        throw new AppError(
          locked ? 429 : 400,
          locked
            ? 'Too many invalid attempts. Request a new OTP in 15 minutes.'
            : 'Invalid OTP code',
          locked ? 'OTP_LOCKED' : 'OTP_INVALID',
        );
      }

      const updated = await prisma.user.update({
        where: { id: user.id },
        data: {
          otpCode: null,
          otpHash: null,
          otpAttempts: 0,
          otpLockedUntil: null,
          otpExpiresAt: null,
          status: 'ONLINE',
          lastSeenAt: new Date(),
        },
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
      await emitPresenceToPermitted(req.userId!, updated);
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
      const user = await prisma.user.update({
        where: { id: req.userId! },
        data: req.body,
        select: {
          id: true,
          phone: true,
          name: true,
          bio: true,
          avatarUrl: true,
          status: true,
        },
      });

      await prisma.contact.updateMany({
        where: { targetUserId: user.id },
        data: {
          ...(req.body.bio !== undefined ? { about: user.bio } : {}),
          ...(req.body.avatarUrl !== undefined ? { avatarUrl: user.avatarUrl } : {}),
        },
      });

      await emitProfileToPermitted(user.id);
      res.json({ success: true, user });
    } catch (err) {
      next(err);
    }
  },
);
