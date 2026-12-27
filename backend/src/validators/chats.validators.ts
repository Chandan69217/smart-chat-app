import { z } from 'zod';
import { DISAPPEARING_TIMER_VALUES } from '../utils/disappearing';

export const createDirectChatSchema = z.object({
  contactId: z.string().trim().min(1),
});

export const createGroupChatSchema = z.object({
  name: z.string().trim().min(1, 'Group name is required').max(80),
  memberIds: z.array(z.string().trim().min(1)).min(1, 'Select at least one member'),
});

export const updateChatFlagsSchema = z.object({
  isPinned: z.boolean().optional(),
  isMuted: z.boolean().optional(),
  isArchived: z.boolean().optional(),
  isLocked: z.boolean().optional(),
  disappearingTimer: z.enum(DISAPPEARING_TIMER_VALUES).optional(),
  pinnedMessageId: z.string().nullable().optional(),
});

export const messageParamsSchema = z.object({
  id: z.string().trim().min(1),
  messageId: z.string().trim().min(1),
});

export const sendMessageSchema = z.object({
  type: z
    .enum([
      'TEXT',
      'IMAGE',
      'VIDEO',
      'AUDIO',
      'DOCUMENT',
      'LOCATION',
      'CONTACT_CARD',
      'POLL',
      'EVENT',
      'STICKER',
      'GIF',
    ])
    .default('TEXT'),
  text: z.string().max(4000).default(''),
  mediaUrl: z.string().max(500).optional(),
  audioDurationSeconds: z.number().int().positive().max(3600).optional(),
  videoDurationLabel: z.string().max(20).optional(),
  documentName: z.string().max(180).optional(),
  documentSize: z.string().max(40).optional(),
  documentExt: z.string().max(16).optional(),
  locationPlace: z.string().max(160).optional(),
  locationAddress: z.string().max(280).optional(),
  locationCoords: z.string().max(80).optional(),
  sharedContactId: z.string().max(80).optional(),
  sharedContactName: z.string().max(100).optional(),
  sharedContactPhone: z.string().max(40).optional(),
  pollData: z
    .object({
      question: z.string().trim().min(1).max(200),
      allowMultiple: z.boolean().default(true),
      options: z
        .array(
          z.object({
            id: z.string().min(1),
            label: z.string().trim().min(1).max(120),
          }),
        )
        .min(2)
        .max(10),
    })
    .optional(),
  eventData: z
    .object({
      title: z.string().trim().min(1).max(120),
      dateLabel: z.string().trim().min(1).max(80),
      location: z.string().trim().min(1).max(160),
    })
    .optional(),
  stickerEmoji: z.string().max(16).optional(),
  stickerLabel: z.string().max(60).optional(),
  replyToId: z.string().optional(),
});

export const editMessageSchema = z.object({
  text: z.string().trim().min(1).max(4000),
});

export const reactionSchema = z.object({
  emoji: z.string().trim().min(1).max(12),
});

export const pollVoteSchema = z.object({
  optionId: z.string().trim().min(1),
});

export const eventRsvpSchema = z.object({
  rsvp: z.enum(['none', 'going', 'maybe', 'cantGo']),
});

export const forwardMessageSchema = z.object({
  targetThreadId: z.string().trim().min(1),
});

export const broadcastSchema = z.object({
  recipientContactIds: z.array(z.string().trim().min(1)).min(1),
  text: z.string().trim().min(1).max(4000),
});
