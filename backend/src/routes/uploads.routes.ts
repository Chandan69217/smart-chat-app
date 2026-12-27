import crypto from 'crypto';
import path from 'path';
import { Router } from 'express';
import multer from 'multer';
import sharp from 'sharp';
import { MediaPurpose } from '@prisma/client';
import { z } from 'zod';
import { env } from '../config/env';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { idParamSchema } from '../validators/contacts.validators';
import { storageService } from '../services/storageService';
import { AppError } from '../utils/appError';

export const uploadsRouter = Router();
uploadsRouter.use(requireAuth);

const ALLOWED_MIME_BY_PURPOSE: Record<MediaPurpose, Set<string>> = {
  AVATAR: new Set(['image/jpeg', 'image/png', 'image/webp']),
  GROUP_ICON: new Set(['image/jpeg', 'image/png', 'image/webp']),
  STATUS: new Set(['image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/quicktime', 'audio/mp4', 'audio/aac', 'audio/mpeg']),
  CHAT_MEDIA: new Set(['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/quicktime', 'video/webm']),
  VOICE: new Set(['audio/mp4', 'audio/m4a', 'audio/x-m4a', 'audio/aac', 'audio/mpeg', 'audio/ogg', 'audio/webm', 'audio/wav']),
  DOCUMENT: new Set([
    'application/pdf',
    'text/plain',
    'text/csv',
    'application/zip',
    'application/x-zip-compressed',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.ms-powerpoint',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'image/jpeg',
    'image/png',
    'image/webp',
  ]),
};

const MAX_BYTES_BY_PURPOSE: Record<MediaPurpose, number> = {
  AVATAR: 5 * 1024 * 1024,
  GROUP_ICON: 5 * 1024 * 1024,
  VOICE: 15 * 1024 * 1024,
  STATUS: env.MAX_UPLOAD_MB * 1024 * 1024,
  CHAT_MEDIA: env.MAX_UPLOAD_MB * 1024 * 1024,
  DOCUMENT: env.MAX_UPLOAD_MB * 1024 * 1024,
};

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: env.MAX_UPLOAD_MB * 1024 * 1024 },
});

const uploadBodySchema = z.object({
  purpose: z
    .enum(['CHAT_MEDIA', 'VOICE', 'DOCUMENT', 'AVATAR', 'GROUP_ICON', 'STATUS'])
    .default('CHAT_MEDIA'),
});

function extFromMime(mime: string, originalName: string): string {
  const fromName = path.extname(originalName).replace(/[^a-zA-Z0-9.]/g, '');
  if (fromName.length >= 2 && fromName.length <= 8) return fromName.toLowerCase();
  const map: Record<string, string> = {
    'image/jpeg': '.jpg',
    'image/png': '.png',
    'image/webp': '.webp',
    'image/gif': '.gif',
    'video/mp4': '.mp4',
    'video/quicktime': '.mov',
    'video/webm': '.webm',
    'audio/mp4': '.m4a',
    'audio/m4a': '.m4a',
    'audio/x-m4a': '.m4a',
    'audio/aac': '.aac',
    'audio/mpeg': '.mp3',
    'audio/ogg': '.ogg',
    'application/pdf': '.pdf',
    'text/plain': '.txt',
  };
  return map[mime] ?? '.bin';
}

async function canReadAsset(assetId: string, ownerId: string, purpose: MediaPurpose, viewerId: string): Promise<boolean> {
  if (ownerId === viewerId) return true;
  if (purpose === 'AVATAR' || purpose === 'GROUP_ICON') return true;

  // Check if asset URL is referenced in a chat thread where viewer is a participant.
  const sharedMsg = await prisma.chatMessage.findFirst({
    where: {
      mediaUrl: { contains: assetId },
      thread: { participants: { some: { userId: viewerId } } },
    },
    select: { id: true },
  });
  if (sharedMsg) return true;

  // Check mutual-contact status visibility for STATUS uploads.
  if (purpose === 'STATUS') {
    const [a, b] = await Promise.all([
      prisma.contact.findFirst({
        where: { ownerId: viewerId, targetUserId: ownerId, isBlocked: false },
        select: { id: true },
      }),
      prisma.contact.findFirst({
        where: { ownerId, targetUserId: viewerId, isBlocked: false },
        select: { id: true },
      }),
    ]);
    return Boolean(a && b);
  }

  return false;
}

// POST /api/uploads — authenticated multipart file upload
uploadsRouter.post('/', upload.single('file'), async (req: AuthRequest, res, next) => {
  try {
    const file = req.file;
    if (!file) {
      throw new AppError(400, 'No file provided in "file" field', 'FILE_MISSING');
    }

    const parsedBody = uploadBodySchema.safeParse(req.body);
    if (!parsedBody.success) {
      throw new AppError(400, 'Invalid upload purpose', 'VALIDATION_ERROR');
    }
    const purpose = parsedBody.data.purpose as MediaPurpose;

    const allowed = ALLOWED_MIME_BY_PURPOSE[purpose];
    const mime = file.mimetype.toLowerCase();
    if (!allowed.has(mime)) {
      throw new AppError(415, `File type ${mime} is not allowed for ${purpose}`, 'UNSUPPORTED_MEDIA');
    }

    const maxBytes = MAX_BYTES_BY_PURPOSE[purpose];
    if (file.size > maxBytes) {
      throw new AppError(
        413,
        `File exceeds maximum allowed size (${Math.round(maxBytes / (1024 * 1024))} MB)`,
        'FILE_TOO_LARGE',
      );
    }

    const ext = extFromMime(mime, file.originalname);
    const storageKey = `${crypto.randomUUID()}${ext}`;
    await storageService.put(storageKey, file.buffer);

    let thumbnailKey: string | undefined;
    if (mime.startsWith('image/') && mime !== 'image/gif') {
      try {
        const thumbBuf = await sharp(file.buffer)
          .rotate()
          .resize(360, 360, { fit: 'inside', withoutEnlargement: true })
          .webp({ quality: 72 })
          .toBuffer();
        thumbnailKey = `${crypto.randomUUID()}.webp`;
        await storageService.put(thumbnailKey, thumbBuf);
      } catch {
        // Gracefully skip thumbnail if image decoding fails.
      }
    }

    const asset = await prisma.mediaAsset.create({
      data: {
        ownerId: req.userId!,
        purpose,
        storageKey,
        thumbnailKey,
        mimeType: mime,
        sizeBytes: file.size,
        originalName: path.basename(file.originalname).slice(0, 180),
      },
    });

    const base = env.PUBLIC_BASE_URL ?? `${req.protocol}://${req.get('host')}`;
    const url = `${base}/api/uploads/${asset.id}`;
    const thumbnailUrl = thumbnailKey ? `${base}/api/uploads/${asset.id}/thumb` : null;

    res.status(201).json({
      success: true,
      asset: {
        id: asset.id,
        purpose: asset.purpose,
        mimeType: asset.mimeType,
        sizeBytes: asset.sizeBytes,
        originalName: asset.originalName,
        url,
        thumbnailUrl,
      },
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/uploads/:id — authenticated file download
uploadsRouter.get(
  '/:id',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const asset = await prisma.mediaAsset.findUnique({
        where: { id: String(req.params.id) },
      });
      if (!asset) throw new AppError(404, 'File not found', 'NOT_FOUND');

      const allowed = await canReadAsset(asset.id, asset.ownerId, asset.purpose, req.userId!);
      if (!allowed) throw new AppError(403, 'Access denied to this file', 'FORBIDDEN');

      const exists = await storageService.exists(asset.storageKey);
      if (!exists) throw new AppError(404, 'Stored file missing', 'NOT_FOUND');

      res.setHeader('Content-Type', asset.mimeType);
      res.setHeader('X-Content-Type-Options', 'nosniff');
      res.setHeader('Cache-Control', 'private, max-age=86400');
      res.setHeader('Content-Disposition', `inline; filename="${asset.originalName.replace(/"/g, '')}"`);
      const stream = storageService.getStream(asset.storageKey);
      stream.on('error', (streamErr) => next(streamErr));
      stream.pipe(res);
    } catch (err) {
      next(err);
    }
  },
);

// GET /api/uploads/:id/thumb — authenticated thumbnail download
uploadsRouter.get(
  '/:id/thumb',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const asset = await prisma.mediaAsset.findUnique({
        where: { id: String(req.params.id) },
      });
      if (!asset || !asset.thumbnailKey) {
        throw new AppError(404, 'Thumbnail not found', 'NOT_FOUND');
      }

      const allowed = await canReadAsset(asset.id, asset.ownerId, asset.purpose, req.userId!);
      if (!allowed) throw new AppError(403, 'Access denied to this thumbnail', 'FORBIDDEN');

      const exists = await storageService.exists(asset.thumbnailKey);
      if (!exists) throw new AppError(404, 'Stored thumbnail missing', 'NOT_FOUND');

      res.setHeader('Content-Type', 'image/webp');
      res.setHeader('X-Content-Type-Options', 'nosniff');
      res.setHeader('Cache-Control', 'private, max-age=86400');
      const stream = storageService.getStream(asset.thumbnailKey);
      stream.on('error', (streamErr) => next(streamErr));
      stream.pipe(res);
    } catch (err) {
      next(err);
    }
  },
);
