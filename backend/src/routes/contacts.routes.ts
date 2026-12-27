import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import {
  createContactSchema,
  idParamSchema,
  syncContactsSchema,
  inviteContactSchema,
} from '../validators/contacts.validators';
import { smsService } from '../services/smsService';
import { AppError } from '../utils/appError';
import { applyPresencePrivacy } from '../utils/presence';

export const contactsRouter = Router();
contactsRouter.use(requireAuth);

contactsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const q = typeof req.query.q === 'string' ? req.query.q.trim().toLowerCase() : '';
    const contacts = await prisma.contact.findMany({
      where: {
        ownerId: req.userId!,
        ...(q
          ? {
              OR: [
                { name: { contains: q } },
                { phone: { contains: q } },
              ],
            }
          : {}),
      },
      include: {
        targetUser: {
          select: {
            id: true,
            status: true,
            lastSeenAt: true,
            lastSeenVisibility: true,
            avatarUrl: true,
            bio: true,
          },
        },
      },
      orderBy: [{ isPinned: 'desc' }, { name: 'asc' }],
    });
    const sanitized = await Promise.all(
      contacts.map(async (c) => {
        if (!c.targetUser) return { ...c, isRegistered: false };
        const p = await applyPresencePrivacy(req.userId!, c.targetUser);
        return {
          ...c,
          isRegistered: true,
          targetUser: {
            id: c.targetUser.id,
            status: p.status,
            lastSeenAt: p.lastSeenAt,
            avatarUrl: c.targetUser.avatarUrl,
            bio: c.targetUser.bio,
            presenceHidden: p.presenceHidden,
          },
        };
      }),
    );
    res.json({
      success: true,
      contacts: sanitized,
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/contacts/sync — matches phonebook entries against registered Candy users
contactsRouter.post(
  '/sync',
  validate({ body: syncContactsSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const ownerId = req.userId!;
      const incoming = req.body.contacts as Array<{ name: string; phone: string }>;
      const normalizedEntries = incoming
        .map((entry) => ({
          name: entry.name.trim(),
          phone: entry.phone.replace(/[^\d+]/g, ''),
        }))
        .filter((e) => /^\+?[1-9]\d{6,14}$/.test(e.phone));

      const allOtherUsers = await prisma.user.findMany({
        where: { id: { not: ownerId } },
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
      const userByExactPhone = new Map<string, (typeof allOtherUsers)[number]>();
      const userByLast10 = new Map<string, (typeof allOtherUsers)[number]>();
      for (const u of allOtherUsers) {
        const clean = u.phone.replace(/[^\d+]/g, '');
        userByExactPhone.set(clean, u);
        const digits = clean.replace(/\D/g, '');
        if (digits.length >= 10) {
          userByLast10.set(digits.slice(-10), u);
        }
      }

      for (const entry of normalizedEntries) {
        const digits = entry.phone.replace(/\D/g, '');
        const match =
          userByExactPhone.get(entry.phone) ??
          (digits.length >= 10 ? userByLast10.get(digits.slice(-10)) : undefined);
        await prisma.contact.upsert({
          where: { ownerId_phone: { ownerId, phone: entry.phone } },
          update: {
            name: entry.name,
            targetUserId: match?.id ?? null,
            ...(match?.avatarUrl ? { avatarUrl: match.avatarUrl } : {}),
            ...(match?.bio ? { about: match.bio } : {}),
          },
          create: {
            ownerId,
            targetUserId: match?.id ?? null,
            name: entry.name,
            phone: entry.phone,
            about: match?.bio ?? 'Invite to Candy Messenger',
            avatarUrl: match?.avatarUrl,
          },
        });
      }

      const synced = await prisma.contact.findMany({
        where: { ownerId },
        include: {
          targetUser: {
            select: {
              id: true,
              status: true,
              lastSeenAt: true,
              lastSeenVisibility: true,
              avatarUrl: true,
              bio: true,
            },
          },
        },
        orderBy: [{ isPinned: 'desc' }, { name: 'asc' }],
      });

      const sanitized = await Promise.all(
        synced.map(async (c) => {
          if (!c.targetUser) return { ...c, isRegistered: false };
          const p = await applyPresencePrivacy(ownerId, c.targetUser);
          return {
            ...c,
            isRegistered: true,
            targetUser: {
              id: c.targetUser.id,
              status: p.status,
              lastSeenAt: p.lastSeenAt,
              avatarUrl: c.targetUser.avatarUrl,
              bio: c.targetUser.bio,
              presenceHidden: p.presenceHidden,
            },
          };
        }),
      );

      res.json({
        success: true,
        registeredCount: synced.filter((c) => c.targetUserId).length,
        inviteCount: synced.filter((c) => !c.targetUserId).length,
        contacts: sanitized,
      });
    } catch (err) {
      next(err);
    }
  },
);

// POST /api/contacts/invite — sends dummy SMS invite (swappable with real SMS provider later)
contactsRouter.post(
  '/invite',
  validate({ body: inviteContactSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const me = await prisma.user.findUnique({
        where: { id: req.userId! },
        select: { name: true },
      });
      const result = await smsService.sendInvite(
        req.body.phone,
        me?.name ?? 'Your friend',
      );
      res.json({
        success: true,
        message: 'Invite sent (dummy SMS provider)',
        provider: result.provider,
      });
    } catch (err) {
      next(err);
    }
  },
);

contactsRouter.post(
  '/',
  validate({ body: createContactSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const normalized = req.body.phone.replace(/[^\d+]/g, '');
      const targetUser = await prisma.user.findUnique({ where: { phone: normalized } });
      const contact = await prisma.contact.upsert({
        where: { ownerId_phone: { ownerId: req.userId!, phone: normalized } },
        update: {
          name: req.body.name,
          targetUserId: targetUser?.id ?? undefined,
          about: req.body.about ?? targetUser?.bio ?? 'Hey there! I am using Candy Messenger.',
          ...(targetUser?.avatarUrl ? { avatarUrl: targetUser.avatarUrl } : {}),
          ...(req.body.isPinned !== undefined ? { isPinned: req.body.isPinned } : {}),
        },
        create: {
          ownerId: req.userId!,
          targetUserId: targetUser?.id,
          name: req.body.name,
          phone: normalized,
          about: req.body.about ?? targetUser?.bio ?? 'Hey there! I am using Candy Messenger.',
          avatarUrl: targetUser?.avatarUrl,
          isPinned: req.body.isPinned ?? false,
        },
        include: {
          targetUser: { select: { id: true, status: true, lastSeenAt: true, avatarUrl: true, bio: true } },
        },
      });
      res.status(201).json({
        success: true,
        contact: { ...contact, isRegistered: Boolean(contact.targetUserId) },
      });
    } catch (err) {
      next(err);
    }
  },
);

contactsRouter.get(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const contact = await prisma.contact.findFirst({
        where: { id: String(req.params.id), ownerId: req.userId! },
        include: {
          targetUser: {
            select: {
              id: true,
              status: true,
              lastSeenAt: true,
              lastSeenVisibility: true,
              bio: true,
              avatarUrl: true,
            },
          },
        },
      });
      if (!contact) throw new AppError(404, 'Contact not found', 'NOT_FOUND');
      const result = contact.targetUser
        ? {
            ...contact,
            targetUser: {
              ...contact.targetUser,
              ...(await applyPresencePrivacy(req.userId!, contact.targetUser)),
            },
          }
        : contact;
      res.json({ success: true, contact: result });
    } catch (err) {
      next(err);
    }
  },
);

contactsRouter.post(
  '/:id/block',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const contact = await prisma.contact.findFirst({
        where: { id: String(req.params.id), ownerId: req.userId! },
      });
      if (!contact) throw new AppError(404, 'Contact not found', 'NOT_FOUND');
      const updated = await prisma.contact.update({
        where: { id: contact.id },
        data: { isBlocked: true },
      });
      res.json({ success: true, contact: updated });
    } catch (err) {
      next(err);
    }
  },
);

contactsRouter.delete(
  '/:id/block',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const contact = await prisma.contact.findFirst({
        where: { id: String(req.params.id), ownerId: req.userId! },
      });
      if (!contact) throw new AppError(404, 'Contact not found', 'NOT_FOUND');
      const updated = await prisma.contact.update({
        where: { id: contact.id },
        data: { isBlocked: false },
      });
      res.json({ success: true, contact: updated });
    } catch (err) {
      next(err);
    }
  },
);
