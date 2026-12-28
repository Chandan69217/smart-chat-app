import dotenv from 'dotenv';
import { z } from 'zod';

dotenv.config();

const envSchema = z
  .object({
    PORT: z.coerce.number().int().positive().default(4000),
    NODE_ENV: z.enum(['development', 'production', 'test']).default('development'),
    CORS_ORIGIN: z.string().default('*'),
    PUBLIC_BASE_URL: z.string().url().optional(),
    DATABASE_URL: z.string().min(1, 'DATABASE_URL is required'),
    JWT_SECRET: z.string().min(32, 'JWT_SECRET is required and must be at least 32 characters'),
    JWT_EXPIRES_IN: z.string().default('30d'),
    DEV_RETURN_OTP: z
      .string()
      .optional()
      .transform((v) => v === 'true'),
    UPLOAD_DIR: z.string().min(1).default('./uploads'),
    MAX_UPLOAD_MB: z.coerce.number().int().min(1).max(100).default(25),
    STUN_URLS: z
      .string()
      .default('stun:stun.l.google.com:19302,stun:stun1.l.google.com:19302'),
    TURN_URL: z.string().optional(),
    TURN_USERNAME: z.string().optional(),
    TURN_CREDENTIAL: z.string().optional(),
  })
  .superRefine((val, ctx) => {
    if (val.NODE_ENV === 'production' && val.DEV_RETURN_OTP) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['DEV_RETURN_OTP'],
        message: 'DEV_RETURN_OTP cannot be true in production',
      });
    }
  });

const parsed = envSchema.safeParse(process.env);
if (!parsed.success) {
  console.error('❌ Invalid environment configuration:', parsed.error.flatten().fieldErrors);
  process.exit(1);
}

export const env = parsed.data;
