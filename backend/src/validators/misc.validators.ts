import { z } from 'zod';
import { DISAPPEARING_TIMER_VALUES } from '../utils/disappearing';

export const createCallSchema = z.object({
  calleeId: z.string().trim().optional(),
  contactName: z.string().trim().min(1).max(100),
  avatarUrl: z.string().max(500).optional(),
  isVideo: z.boolean().default(false),
  direction: z.enum(['INCOMING', 'OUTGOING', 'MISSED']).default('OUTGOING'),
  durationLabel: z.string().max(20).optional(),
});

export const createStatusSchema = z
  .object({
    text: z.string().trim().max(700).optional(),
    caption: z.string().trim().max(300).optional(),
    imageUrl: z.string().trim().max(500).optional(),
    bgStartHex: z.string().regex(/^#[0-9A-Fa-f]{6}$/).optional(),
    bgEndHex: z.string().regex(/^#[0-9A-Fa-f]{6}$/).optional(),
  })
  .refine((v) => Boolean(v.text || v.imageUrl), {
    message: 'Status must include either text or imageUrl',
  });

export const updateSettingsSchema = z.object({
  lastSeenVisibility: z.enum(['EVERYONE', 'CONTACTS', 'NOBODY']).optional(),
  profilePhotoVisibility: z.enum(['EVERYONE', 'CONTACTS', 'NOBODY']).optional(),
  aboutVisibility: z.enum(['EVERYONE', 'CONTACTS', 'NOBODY']).optional(),
  readReceipts: z.boolean().optional(),
  disappearingDefault: z.enum(DISAPPEARING_TIMER_VALUES).optional(),
  enterIsSend: z.boolean().optional(),
  fontSizeScale: z.number().min(0.8).max(1.4).optional(),
  wallpaperIndex: z.number().int().min(0).max(10).optional(),
  conversationTones: z.boolean().optional(),
  messageNotifications: z.boolean().optional(),
  groupNotifications: z.boolean().optional(),
  callRingtone: z.boolean().optional(),
  vibrate: z.boolean().optional(),
  showPreviews: z.boolean().optional(),
  twoStepVerification: z.boolean().optional(),
  appLock: z.boolean().optional(),
  autoDownloadWifi: z.boolean().optional(),
  autoDownloadCellular: z.boolean().optional(),
});

export const setChatLockPinSchema = z.object({
  pin: z.string().regex(/^\d{4}$/, 'PIN must be exactly 4 digits'),
  currentPin: z.string().regex(/^\d{4}$/).optional(),
});

export const verifyChatLockPinSchema = z.object({
  pin: z.string().regex(/^\d{4}$/, 'PIN must be exactly 4 digits'),
});

export const linkDeviceSchema = z.object({
  name: z.string().trim().min(1).max(80),
  platform: z.string().trim().min(1).max(40),
});
