import { env } from '../config/env';
import { prisma } from '../lib/prisma';

export interface IceServerEntry {
  urls: string | string[];
  username?: string;
  credential?: string;
}

/**
 * Returns WebRTC ICE server config: always includes configured STUN servers
 * and automatically appends Coturn TURN relay credentials when env vars are set.
 */
export function getIceServers(): IceServerEntry[] {
  const stunUrls = env.STUN_URLS.split(',')
    .map((s) => s.trim())
    .filter(Boolean);

  const servers: IceServerEntry[] =
    stunUrls.length > 0 ? [{ urls: stunUrls }] : [];

  if (env.TURN_URL && env.TURN_URL.trim().length > 0) {
    servers.push({
      urls: env.TURN_URL.trim(),
      ...(env.TURN_USERNAME ? { username: env.TURN_USERNAME } : {}),
      ...(env.TURN_CREDENTIAL ? { credential: env.TURN_CREDENTIAL } : {}),
    });
  }

  return servers;
}

/**
 * Atomic RINGING -> ACCEPTED transition so caller cancel vs callee accept
 * race conditions and multi-device double-answers can never both succeed.
 */
export async function atomicAcceptCallSession(callId: string, userId: string) {
  const session = await prisma.callSession.findUnique({
    where: { id: callId },
    select: { id: true, callerId: true, calleeId: true, isVideo: true, status: true },
  });
  if (!session || session.calleeId !== userId) {
    return { ok: false as const, reason: 'INVALID_CALL', session: null };
  }
  if (session.status !== 'RINGING') {
    return { ok: false as const, reason: 'CALL_UNAVAILABLE', session };
  }

  const now = new Date();
  const updated = await prisma.callSession.updateMany({
    where: { id: callId, calleeId: userId, status: 'RINGING' },
    data: { status: 'ACCEPTED', acceptedAt: now },
  });
  if (updated.count === 0) {
    return { ok: false as const, reason: 'CALL_ALREADY_HANDLED', session };
  }
  return { ok: true as const, acceptedAt: now, session };
}

/** Atomic RINGING -> REJECTED transition by the callee. */
export async function atomicRejectCallSession(callId: string, userId: string) {
  const session = await prisma.callSession.findUnique({
    where: { id: callId },
    select: { id: true, callerId: true, calleeId: true, isVideo: true, status: true },
  });
  if (!session || (session.calleeId !== userId && session.callerId !== userId)) {
    return { ok: false as const, reason: 'INVALID_CALL', session: null };
  }

  const updated = await prisma.callSession.updateMany({
    where: { id: callId, status: 'RINGING' },
    data: { status: 'REJECTED', endedAt: new Date() },
  });
  if (updated.count === 0) {
    return { ok: false as const, reason: 'CALL_ALREADY_ENDED', session };
  }
  return { ok: true as const, session };
}

/**
 * Atomic call termination handling:
 * - Caller hanging up while RINGING -> MISSED or CANCELLED
 * - Any participant hanging up while ACCEPTED -> ENDED
 */
export async function atomicEndCallSession(
  callId: string,
  userId: string,
  missed = false,
) {
  const session = await prisma.callSession.findUnique({
    where: { id: callId },
    select: { id: true, callerId: true, calleeId: true, isVideo: true, status: true },
  });
  if (!session || (session.callerId !== userId && session.calleeId !== userId)) {
    return { ok: false as const, reason: 'INVALID_CALL', session: null, nextStatus: null };
  }

  const isCallerRinging = session.status === 'RINGING' && session.callerId === userId;
  const nextStatus = isCallerRinging
    ? (missed ? 'MISSED' : 'CANCELLED')
    : 'ENDED';

  const updated = await prisma.callSession.updateMany({
    where: { id: callId, status: { in: ['RINGING', 'ACCEPTED'] } },
    data: { status: nextStatus, endedAt: new Date() },
  });
  if (updated.count === 0) {
    return { ok: false as const, reason: 'CALL_ALREADY_ENDED', session, nextStatus: null };
  }
  return { ok: true as const, session, nextStatus };
}
