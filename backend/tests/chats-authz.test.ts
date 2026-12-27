import { describe, expect, it, vi, beforeEach } from 'vitest';
import request from 'supertest';

const mockPrisma = vi.hoisted(() => ({
  chatParticipant: {
    findUnique: vi.fn(),
    findMany: vi.fn(),
    update: vi.fn(),
    updateMany: vi.fn(),
  },
  chatThread: {
    findUnique: vi.fn(),
    findFirst: vi.fn(),
    update: vi.fn(),
  },
  chatMessage: {
    findFirst: vi.fn(),
    findMany: vi.fn(),
    create: vi.fn(),
    update: vi.fn(),
  },
  contact: {
    findFirst: vi.fn(),
    findMany: vi.fn(),
  },
  deletedMessage: { upsert: vi.fn() },
  messageReaction: { findUnique: vi.fn(), findMany: vi.fn(), create: vi.fn(), delete: vi.fn(), deleteMany: vi.fn() },
  starredMessage: { findUnique: vi.fn(), create: vi.fn(), delete: vi.fn(), findMany: vi.fn() },
  user: { findUnique: vi.fn() },
}));

vi.mock('../src/lib/prisma', () => ({ prisma: mockPrisma }));
vi.mock('../src/services/chatEvents', () => ({
  emitMessageToParticipants: vi.fn().mockResolvedValue(undefined),
  emitThreadEventToParticipants: vi.fn().mockResolvedValue(undefined),
  formatNotificationBody: vi.fn().mockReturnValue('New message'),
  serializeMessageForViewer: vi.fn((m: any) => ({
    id: m.id,
    threadId: m.threadId,
    senderId: m.senderId,
    text: m.text,
    type: m.type,
    isDeleted: m.isDeleted ?? false,
  })),
}));
vi.mock('../src/services/notificationService', () => ({
  notifyUser: vi.fn().mockResolvedValue(undefined),
}));

import { createApp } from '../src/app';
import { signAccessToken } from '../src/lib/jwt';

const app = createApp();
const outsiderToken = signAccessToken({ userId: 'outsider-1', phone: '+919999990001' });
const memberToken = signAccessToken({ userId: 'member-1', phone: '+919999990002' });

describe('Chat & Message Authorization (Phase 0)', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const nonMemberRoutes: Array<{ name: string; exec: () => request.Test }> = [
    { name: 'GET /api/chats/:id/messages', exec: () => request(app).get('/api/chats/t1/messages') },
    { name: 'POST /api/chats/:id/messages', exec: () => request(app).post('/api/chats/t1/messages').send({ text: 'hi' }) },
    { name: 'PATCH /api/chats/:id/messages/:messageId', exec: () => request(app).patch('/api/chats/t1/messages/m1').send({ text: 'edited' }) },
    { name: 'DELETE /api/chats/:id/messages/:messageId?scope=me', exec: () => request(app).delete('/api/chats/t1/messages/m1?scope=me') },
    { name: 'DELETE /api/chats/:id/messages/:messageId?scope=everyone', exec: () => request(app).delete('/api/chats/t1/messages/m1?scope=everyone') },
    { name: 'POST /api/chats/:id/messages/:messageId/delete-for-me', exec: () => request(app).post('/api/chats/t1/messages/m1/delete-for-me') },
    { name: 'POST /api/chats/:id/messages/:messageId/reactions', exec: () => request(app).post('/api/chats/t1/messages/m1/reactions').send({ emoji: '👍' }) },
    { name: 'POST /api/chats/:id/messages/:messageId/star', exec: () => request(app).post('/api/chats/t1/messages/m1/star') },
    { name: 'POST /api/chats/:id/messages/:messageId/vote', exec: () => request(app).post('/api/chats/t1/messages/m1/vote').send({ optionId: 'o1' }) },
    { name: 'POST /api/chats/:id/messages/:messageId/rsvp', exec: () => request(app).post('/api/chats/t1/messages/m1/rsvp').send({ rsvp: 'going' }) },
    { name: 'POST /api/chats/:id/messages/:messageId/forward', exec: () => request(app).post('/api/chats/t1/messages/m1/forward').send({ targetThreadId: 't2' }) },
    { name: 'PATCH /api/chats/:id/flags', exec: () => request(app).patch('/api/chats/t1/flags').send({ isPinned: true }) },
    { name: 'POST /api/chats/:id/read', exec: () => request(app).post('/api/chats/t1/read') },
    { name: 'DELETE /api/chats/:id', exec: () => request(app).delete('/api/chats/t1') },
    { name: 'GET /api/chats/shared?threadId=t1', exec: () => request(app).get('/api/chats/shared?threadId=t1') },
  ];

  for (const tc of nonMemberRoutes) {
    it(`returns 403 for non-member on ${tc.name}`, async () => {
      mockPrisma.chatParticipant.findUnique.mockResolvedValue(null);
      const res = await tc.exec().set('Authorization', `Bearer ${outsiderToken}`);
      expect(res.status).toBe(403);
      expect(res.body.error).toBe('FORBIDDEN');
    });
  }

  it('prevents non-sender non-admin member from deleting a message for everyone', async () => {
    mockPrisma.chatParticipant.findUnique.mockResolvedValue({
      threadId: 't1',
      userId: 'member-1',
      role: 'MEMBER',
    });
    mockPrisma.chatMessage.findFirst.mockResolvedValue({
      id: 'm1',
      threadId: 't1',
      senderId: 'other-user',
    });

    const res = await request(app)
      .delete('/api/chats/t1/messages/m1?scope=everyone')
      .set('Authorization', `Bearer ${memberToken}`);

    expect(res.status).toBe(403);
    expect(mockPrisma.chatMessage.update).not.toHaveBeenCalled();
  });

  it('rejects invalid delete scope with 400', async () => {
    const res = await request(app)
      .delete('/api/chats/t1/messages/m1?scope=invalid')
      .set('Authorization', `Bearer ${memberToken}`);

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
  });

  it('DELETE /api/chats/:id clears and hides only for the calling participant', async () => {
    mockPrisma.chatParticipant.findUnique.mockResolvedValue({
      threadId: 't1',
      userId: 'member-1',
      role: 'MEMBER',
    });
    mockPrisma.chatParticipant.update.mockResolvedValue({});

    const res = await request(app)
      .delete('/api/chats/t1')
      .set('Authorization', `Bearer ${memberToken}`);

    expect(res.status).toBe(200);
    expect(res.body.scope).toBe('me');
    expect(mockPrisma.chatParticipant.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { threadId_userId: { threadId: 't1', userId: 'member-1' } },
        data: expect.objectContaining({
          unreadCount: 0,
          clearedAt: expect.any(Date),
          hiddenAt: expect.any(Date),
        }),
      }),
    );
  });

  it('blocks 1:1 message send when either participant blocked the other', async () => {
    mockPrisma.chatParticipant.findUnique.mockResolvedValue({ threadId: 't1', userId: 'member-1' });
    mockPrisma.chatThread.findUnique.mockResolvedValue({
      id: 't1',
      isGroup: false,
      disappearingTimer: 'Off',
      participants: [{ userId: 'member-1', isMuted: false }, { userId: 'peer-2', isMuted: false }],
    });
    mockPrisma.contact.findFirst.mockResolvedValue({ id: 'block-row' });

    const res = await request(app)
      .post('/api/chats/t1/messages')
      .set('Authorization', `Bearer ${memberToken}`)
      .send({ text: 'hello' });

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('USER_BLOCKED');
    expect(mockPrisma.chatMessage.create).not.toHaveBeenCalled();
  });

  it('rejects replyToId belonging to a different thread', async () => {
    mockPrisma.chatParticipant.findUnique.mockResolvedValue({ threadId: 't1', userId: 'member-1' });
    mockPrisma.chatThread.findUnique.mockResolvedValue({
      id: 't1',
      isGroup: true,
      disappearingTimer: 'Off',
      participants: [{ userId: 'member-1', isMuted: false }],
    });
    mockPrisma.chatMessage.findFirst.mockResolvedValue(null);

    const res = await request(app)
      .post('/api/chats/t1/messages')
      .set('Authorization', `Bearer ${memberToken}`)
      .send({ text: 'reply', replyToId: 'msg-from-other-thread' });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('INVALID_REPLY_TARGET');
  });
});
