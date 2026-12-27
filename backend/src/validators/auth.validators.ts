import { z } from 'zod';

export const phoneSchema = z
  .string()
  .trim()
  .transform((v) => v.replace(/[\s\-()]/g, ''))
  .refine(
    (v) => {
      if (v.startsWith('+91')) {
        return /^\+91[6-9]\d{9}$/.test(v);
      }
      return /^\+?[1-9]\d{6,14}$/.test(v);
    },
    {
      message:
        'Enter a valid phone number (for India +91: 10 digits starting with 6-9)',
    },
  );

export const requestOtpSchema = z.object({
  phone: phoneSchema,
});

export const verifyOtpSchema = z.object({
  phone: phoneSchema,
  code: z
    .string()
    .trim()
    .regex(/^\d{6}$/, 'OTP code must be exactly 6 digits'),
});

// Phone changes are intentionally disallowed here — they require a dedicated OTP flow.
export const updateProfileSchema = z
  .object({
    name: z.string().trim().min(1).max(60).optional(),
    bio: z.string().trim().max(240).optional(),
    avatarUrl: z.string().trim().max(500).optional(),
    status: z.enum(['ONLINE', 'AWAY', 'BUSY', 'OFFLINE']).optional(),
  })
  .strict();

export const presenceSchema = z.object({
  status: z.enum(['ONLINE', 'AWAY', 'BUSY', 'OFFLINE']),
});
