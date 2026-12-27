import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat/core/constants/disappearing_timers.dart';
import 'package:smart_chat/features/chats/models/chat_message.dart';
import 'package:smart_chat/features/chats/models/chat_thread.dart';
import 'package:smart_chat/features/chats/providers/chats_socket_handlers.dart';

void main() {
  ChatThread baseThread({List<ChatMessage> messages = const [], int unread = 0}) {
    return ChatThread(
      id: 't1',
      name: 'Sarah',
      lastMessage: 'old',
      timeLabel: '10:00',
      unreadCount: unread,
      messages: messages,
      pinnedMessageId: 'm1',
    );
  }

  group('chats_socket_handlers', () {
    test('appends incoming message and increments unread count', () {
      final incoming = ChatMessage(
        id: 'm2',
        text: 'hey live!',
        timeLabel: '10:05',
        isOutgoing: false,
      );
      final next = applyIncomingMessageEvent(
        [baseThread()],
        threadId: 't1',
        message: incoming,
      );
      expect(next.first.messages.length, 1);
      expect(next.first.messages.first.id, 'm2');
      expect(next.first.unreadCount, 1);
      expect(next.first.lastMessage, 'hey live!');
    });

    test('replaces optimistic sending message without duplicating', () {
      final opt = ChatMessage(
        id: 'temp-1',
        text: 'hello',
        timeLabel: '10:05',
        isOutgoing: true,
        deliveryStatus: MessageDeliveryStatus.sending,
      );
      final confirmed = ChatMessage(
        id: 'srv-1',
        text: 'hello',
        timeLabel: '10:05',
        isOutgoing: true,
        deliveryStatus: MessageDeliveryStatus.sent,
      );
      final next = applyIncomingMessageEvent(
        [baseThread(messages: [opt])],
        threadId: 't1',
        message: confirmed,
      );
      expect(next.first.messages.length, 1);
      expect(next.first.messages.first.id, 'srv-1');
      expect(next.first.unreadCount, 0);
    });

    test('updates existing message and preview on message:updated', () {
      final orig = ChatMessage(
        id: 'm1',
        text: 'typo',
        timeLabel: '10:00',
        isOutgoing: true,
      );
      final edited = orig.copyWith(text: 'fixed', isEdited: true);
      final next = applyMessageUpdatedEvent(
        [baseThread(messages: [orig])],
        threadId: 't1',
        message: edited,
      );
      expect(next.first.messages.first.text, 'fixed');
      expect(next.first.messages.first.isEdited, true);
      expect(next.first.lastMessage, 'fixed');
    });

    test('tombstones message, clears reactions/star/pin on message:deleted', () {
      final orig = ChatMessage(
        id: 'm1',
        text: 'secret',
        timeLabel: '10:00',
        isOutgoing: true,
        isStarred: true,
        reactions: const {'👍': 2},
      );
      final next = applyMessageDeletedEvent(
        [baseThread(messages: [orig])],
        threadId: 't1',
        messageId: 'm1',
      );
      final msg = next.first.messages.first;
      expect(msg.isDeleted, true);
      expect(msg.text, 'This message was deleted');
      expect(msg.reactions, isEmpty);
      expect(msg.isStarred, false);
      expect(next.first.pinnedMessageId, isNull);
    });

    test('updates reactions live on message:reactions', () {
      final orig = ChatMessage(
        id: 'm1',
        text: 'nice!',
        timeLabel: '10:00',
        isOutgoing: false,
      );
      final next = applyMessageReactionsEvent(
        [baseThread(messages: [orig])],
        threadId: 't1',
        messageId: 'm1',
        reactions: const {'❤️': 3, '😂': 1},
      );
      expect(next.first.messages.first.reactions, {'❤️': 3, '😂': 1});
    });
  });

  group('disappearing_timers', () {
    test('uses unified backend enum values', () {
      expect(kDisappearingTimerValues, ['Off', '24h', '7d', '90d']);
      expect(disappearingTimerLabel('24h'), '24 hours');
      expect(disappearingTimerLabel('7d'), '7 days');
      expect(disappearingTimerLabel('90d'), '90 days');
      expect(disappearingTimerLabel('Off'), 'Off');
    });
  });
}
