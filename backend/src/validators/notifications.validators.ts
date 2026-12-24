import { z } from 'zod';

export const registerPushTokenSchema = z.object({
  token: z.string().trim().min(10, 'Invalid push token').max(512),
});

export const testNotificationSchema = z.object({
  title: z.string().trim().min(1).max(120).optional(),
  body: z.string().trim().min(1).max(300).optional(),
});
