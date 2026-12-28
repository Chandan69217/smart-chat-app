import { NotificationType, Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { getSocketServer } from '../lib/socketHub';

export interface NotifyUserInput {
  userId: string;
  senderId?: string;
  type: NotificationType;
  title: string;
  body: string;
  data?: Record<string, unknown>;
}

/**
 * Persists a notification in MySQL, respects the recipient's notification
 * preferences & blocked contacts, emits a real-time Socket.IO event to the
 * user's personal room (`user:${userId}`), and exposes a clean push hook
 * for FCM/APNs integration.
 */
export async function notifyUser(input: NotifyUserInput) {
  const recipient = await prisma.user.findUnique({
    where: { id: input.userId },
    select: {
      id: true,
      pushToken: true,
      messageNotifications: true,
      groupNotifications: true,
      callRingtone: true,
      showPreviews: true,
      vibrate: true,
      conversationTones: true,
    },
  });

  if (!recipient) return null;

  // Skip notifications from blocked senders.
  if (input.senderId) {
    const blocked = await prisma.contact.findFirst({
      where: {
        ownerId: input.userId,
        targetUserId: input.senderId,
        isBlocked: true,
      },
      select: { id: true },
    });
    if (blocked) return null;
  }

  // Respect user notification toggles.
  if (input.type === 'MESSAGE' && !recipient.messageNotifications) return null;
  if (input.type === 'GROUP_MESSAGE' && !recipient.groupNotifications) return null;
  if (
    (input.type === 'CALL_INCOMING' || input.type === 'CALL_MISSED') &&
    !recipient.callRingtone
  ) {
    return null;
  }

  const storedBody = input.body;
  const visibleBody = recipient.showPreviews ? storedBody : 'New notification';

  const notification = await prisma.notification.create({
    data: {
      userId: input.userId,
      type: input.type,
      title: input.title,
      body: storedBody,
      data: input.data ? (input.data as Prisma.InputJsonValue) : undefined,
    },
  });

  const payload = {
    id: notification.id,
    type: notification.type,
    title: notification.title,
    body: visibleBody,
    data: notification.data,
    isRead: notification.isRead,
    createdAt: notification.createdAt,
    vibrate: recipient.vibrate,
    playSound: recipient.conversationTones,
  };

  getSocketServer()?.to(`user:${input.userId}`).emit('notification:new', payload);

  const devices = await prisma.userDevice
    .findMany({
      where: { userId: input.userId, isActive: true },
      select: { deviceToken: true, platform: true, isVoip: true },
    })
    .catch(() => []);

  if (devices.length > 0) {
    await Promise.all(
      devices.map((d) =>
        sendPushIfConfigured(
          d.deviceToken,
          input.title,
          visibleBody,
          input.data,
          d.platform,
          d.isVoip,
        ),
      ),
    );
  } else if (recipient.pushToken) {
    await sendPushIfConfigured(
      recipient.pushToken,
      input.title,
      visibleBody,
      input.data,
      'ANDROID',
      false,
    );
  }

  return notification;
}

/**
 * Placeholder push transport hook. Plug in Firebase Admin SDK (FCM) for
 * ANDROID and APNs/PushKit for IOS VoIP pushes without changing callers.
 */
async function sendPushIfConfigured(
  _pushToken: string,
  title: string,
  _body: string,
  _data: Record<string, unknown> | undefined,
  platform: string,
  isVoip: boolean,
): Promise<void> {
  if (process.env.NODE_ENV !== 'production') {
    console.log(
      `[PushHook] Would dispatch ${isVoip ? 'VoIP ' : ''}${platform} push: "${title}"`,
    );
  }
}
