import { describe, expect, it, vi, beforeEach } from 'vitest';
import request from 'supertest';

const mockPrisma = vi.hoisted(() => ({
  user: {
    findUnique: vi.fn(),
    update: vi.fn(),
  },
  linkedDevice: {
    findMany: vi.fn().mockResolvedValue([]),
  },
}));

vi.mock('../src/lib/prisma', () => ({ prisma: mockPrisma }));
vi.mock('../src/utils/presence', () => ({
  emitPresenceToPermitted: vi.fn().mockResolvedValue(undefined),
  emitProfileToPermitted: vi.fn().mockResolvedValue(undefined),
}));

import { createApp } from '../src/app';
import { signAccessToken } from '../src/lib/jwt';
import {
  generateOtpCode,
  hashOtp,
  verifyOtpHash,
  hashPin,
  verifyPinHash,
} from '../src/lib/crypto';
import { computeDisappearingExpiry } from '../src/utils/disappearing';

const app = createApp();
const userToken = signAccessToken({ userId: 'u1', phone: '+919876543210' });

describe('Crypto, Auth, Settings & Disappearing Timers (Phase 0)', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('generates 6-digit OTPs and hashes/verifies bound to phone', () => {
    const code = generateOtpCode();
    expect(code).toMatch(/^\d{6}$/);
    const digest = hashOtp('+919876543210', code);
    expect(verifyOtpHash('+919876543210', code, digest)).toBe(true);
    expect(verifyOtpHash('+919876543211', code, digest)).toBe(false);
    expect(verifyOtpHash('+919876543210', '000000', digest)).toBe(false);
  });

  it('hashes and verifies chat lock PINs with salted scrypt', () => {
    const hashA = hashPin('4829');
    const hashB = hashPin('4829');
    expect(hashA).not.toBe(hashB); // unique salt each time
    expect(hashA.includes('4829')).toBe(false);
    expect(verifyPinHash('4829', hashA)).toBe(true);
    expect(verifyPinHash('1234', hashA)).toBe(false);
  });

  it('rejects phone edits on PATCH /api/auth/me', async () => {
    const res = await request(app)
      .patch('/api/auth/me')
      .set('Authorization', `Bearer ${userToken}`)
      .send({ name: 'New Name', phone: '+911111111111' });

    expect(res.status).toBe(400);
    expect(mockPrisma.user.update).not.toHaveBeenCalled();
  });

  it('hides plaintext chatLockPin and returns hasChatLockPin on GET /api/settings', async () => {
    mockPrisma.user.findUnique.mockResolvedValue({
      id: 'u1',
      lastSeenVisibility: 'EVERYONE',
      profilePhotoVisibility: 'EVERYONE',
      aboutVisibility: 'CONTACTS',
      readReceipts: true,
      disappearingDefault: 'Off',
      enterIsSend: false,
      fontSizeScale: 1.0,
      wallpaperIndex: 0,
      chatLockPinHash: hashPin('9876'),
      conversationTones: true,
      messageNotifications: true,
      groupNotifications: true,
      callRingtone: true,
      vibrate: true,
      showPreviews: true,
      twoStepVerification: false,
      appLock: false,
      autoDownloadWifi: true,
      autoDownloadCellular: false,
      cacheSizeMb: 0,
      linkedDevices: [],
    });

    const res = await request(app)
      .get('/api/settings')
      .set('Authorization', `Bearer ${userToken}`);

    expect(res.status).toBe(200);
    expect(res.body.settings.chatLockPin).toBeUndefined();
    expect(res.body.settings.chatLockPinHash).toBeUndefined();
    expect(res.body.settings.hasChatLockPin).toBe(true);
  });

  it('returns 501 NOT_IMPLEMENTED for POST /api/settings/devices', async () => {
    const res = await request(app)
      .post('/api/settings/devices')
      .set('Authorization', `Bearer ${userToken}`)
      .send({ name: 'Safari on iPad', platform: 'Tablet' });

    expect(res.status).toBe(501);
    expect(res.body.error).toBe('NOT_IMPLEMENTED');
  });

  it('computes disappearing message expiry accurately', () => {
    const base = new Date('2026-12-27T12:00:00.000Z');
    expect(computeDisappearingExpiry('Off', base)).toBeNull();
    expect(computeDisappearingExpiry('24h', base)?.toISOString()).toBe('2026-12-28T12:00:00.000Z');
    expect(computeDisappearingExpiry('7d', base)?.toISOString()).toBe('2027-01-03T12:00:00.000Z');
    expect(computeDisappearingExpiry('90d', base)?.toISOString()).toBe('2027-03-27T12:00:00.000Z');
  });
});
