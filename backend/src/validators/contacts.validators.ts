import { z } from 'zod';
import { phoneSchema } from './auth.validators';

export const createContactSchema = z.object({
  name: z.string().trim().min(1, 'Name is required').max(80),
  phone: phoneSchema,
  about: z.string().trim().max(200).optional(),
  isPinned: z.boolean().optional(),
});

export const idParamSchema = z.object({
  id: z.string().trim().min(1),
});

export const syncContactsSchema = z.object({
  contacts: z
    .array(
      z.object({
        name: z.string().trim().min(1).max(120),
        phone: phoneSchema,
      }),
    )
    .max(2000),
});

export const inviteContactSchema = z.object({
  phone: phoneSchema,
});
