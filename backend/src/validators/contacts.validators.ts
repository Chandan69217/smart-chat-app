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
        // Tolerate messy phonebook strings; the route filters out shortcodes/invalid numbers
        // instead of failing the entire batch when one entry is non-standard.
        phone: z.string().trim().min(5).max(32),
      }),
    )
    .max(2000),
});

export const inviteContactSchema = z.object({
  phone: phoneSchema,
});
