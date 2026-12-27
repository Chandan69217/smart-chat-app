import { describe, expect, it, vi, beforeEach } from 'vitest';
import request from 'supertest';

const mockPrisma = vi.hoisted(() => ({
  mediaAsset: {
    create: vi.fn(),
    findUnique: vi.fn(),
  },
  chatMessage: {
    findFirst: vi.fn(),
  },
  contact: {
    findFirst: vi.fn(),
  },
}));

vi.mock('../src/lib/prisma', () => ({ prisma: mockPrisma }));

import { createApp } from '../src/app';
import { signAccessToken } from '../src/lib/jwt';

const app = createApp();
const ownerToken = signAccessToken({ userId: 'owner-1', phone: '+919876540001' });
const strangerToken = signAccessToken({ userId: 'stranger-2', phone: '+919876540002' });

describe('Uploads Security & Validation (Phase 0)', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('requires authentication on POST /api/uploads', async () => {
    const res = await request(app)
      .post('/api/uploads')
      .attach('file', Buffer.from('hello'), { filename: 'note.txt', contentType: 'text/plain' });
    expect(res.status).toBe(401);
  });

  it('rejects disallowed MIME types with 415', async () => {
    const res = await request(app)
      .post('/api/uploads')
      .set('Authorization', `Bearer ${ownerToken}`)
      .field('purpose', 'CHAT_MEDIA')
      .attach('file', Buffer.from('<script>alert(1)</script>'), {
        filename: 'evil.html',
        contentType: 'text/html',
      });

    expect(res.status).toBe(415);
    expect(res.body.error).toBe('UNSUPPORTED_MEDIA');
    expect(mockPrisma.mediaAsset.create).not.toHaveBeenCalled();
  });

  it('rejects avatars larger than 5 MB with 413', async () => {
    const sixMb = Buffer.alloc(6 * 1024 * 1024, 0);
    const res = await request(app)
      .post('/api/uploads')
      .set('Authorization', `Bearer ${ownerToken}`)
      .field('purpose', 'AVATAR')
      .attach('file', sixMb, {
        filename: 'big.jpg',
        contentType: 'image/jpeg',
      });

    expect(res.status).toBe(413);
    expect(res.body.error).toBe('FILE_TOO_LARGE');
  });

  it('denies access (403) when a non-participant tries to download a private CHAT_MEDIA asset', async () => {
    mockPrisma.mediaAsset.findUnique.mockResolvedValue({
      id: 'asset-1',
      ownerId: 'owner-1',
      purpose: 'CHAT_MEDIA',
      storageKey: 'abc.png',
      mimeType: 'image/png',
      originalName: 'secret.png',
    });
    mockPrisma.chatMessage.findFirst.mockResolvedValue(null);

    const res = await request(app)
      .get('/api/uploads/asset-1')
      .set('Authorization', `Bearer ${strangerToken}`);

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('FORBIDDEN');
  });
});
