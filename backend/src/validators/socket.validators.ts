import { z } from 'zod';

const idSchema = z.string().trim().min(1).max(120);

export const presenceSetSocketSchema = z.object({
  status: z.enum(['ONLINE', 'OFFLINE', 'AWAY', 'BUSY']),
});

export const threadIdSocketSchema = z.union([
  idSchema,
  z.object({ threadId: idSchema }).transform((v) => v.threadId),
]);

export const callInviteSocketSchema = z.object({
  to: idSchema,
  callId: idSchema,
  isVideo: z.boolean().default(false),
});

export const callRefSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
});

export const callEndSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  missed: z.boolean().optional(),
  isVideo: z.boolean().optional(),
});

export const callToggleVideoSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  enabled: z.boolean(),
});

export const callMediaStateSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  audioMuted: z.boolean().optional(),
  videoEnabled: z.boolean().optional(),
});

export const callHoldSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  isOnHold: z.boolean().default(true),
});

export const callOfferSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  isVideo: z.boolean(),
  sdp: z.object({
    type: z.enum(['offer', 'pranswer', 'answer', 'rollback']),
    sdp: z.string().min(1).max(65000),
  }),
});

export const callAnswerSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  sdp: z.object({
    type: z.enum(['offer', 'pranswer', 'answer', 'rollback']),
    sdp: z.string().min(1).max(65000),
  }),
});

export const callIceSocketSchema = z.object({
  to: idSchema.optional(),
  callId: idSchema,
  candidate: z.object({
    candidate: z.string().max(4000).nullable().optional(),
    sdpMid: z.string().max(64).nullable().optional(),
    sdpMLineIndex: z.number().int().min(0).max(20).nullable().optional(),
  }),
});
