import '../models/chat_message.dart';
import '../models/chat_thread.dart';

/// Pure state-patching helpers for live Socket.IO chat events.
/// Keeps `chats_provider.dart` lean and easily unit-testable.
List<ChatThread> applyIncomingMessageEvent(
  List<ChatThread> state, {
  required String threadId,
  required ChatMessage message,
}) {
  final exists = state.any((t) => t.id == threadId);
  if (!exists) return state;

  final updated = <ChatThread>[];
  ChatThread? touched;
  for (final thread in state) {
    if (thread.id != threadId) {
      updated.add(thread);
      continue;
    }
    final alreadyIdx = thread.messages.indexWhere((m) => m.id == message.id);
    final List<ChatMessage> nextMessages;
    if (alreadyIdx >= 0) {
      nextMessages = List<ChatMessage>.from(thread.messages)
        ..[alreadyIdx] = message;
    } else {
      // Avoid duplicating an optimistic outgoing message just confirmed by the server.
      final optIdx = thread.messages.indexWhere(
        (m) =>
            m.deliveryStatus == MessageDeliveryStatus.sending &&
            m.isOutgoing == message.isOutgoing &&
            m.type == message.type &&
            m.text == message.text,
      );
      if (optIdx >= 0) {
        nextMessages = List<ChatMessage>.from(thread.messages)
          ..[optIdx] = message;
      } else {
        nextMessages = [...thread.messages, message];
      }
    }
    touched = thread.copyWith(
      messages: nextMessages,
      lastMessage: message.previewSnippet,
      timeLabel: message.timeLabel,
      unreadCount:
          message.isOutgoing ? thread.unreadCount : thread.unreadCount + 1,
    );
  }
  return touched == null ? updated : [touched, ...updated];
}

List<ChatThread> applyMessageUpdatedEvent(
  List<ChatThread> state, {
  required String threadId,
  required ChatMessage message,
}) {
  return [
    for (final thread in state)
      if (thread.id == threadId)
        thread.copyWith(
          messages: [
            for (final m in thread.messages)
              if (m.id == message.id) message else m,
          ],
          lastMessage: thread.messages.isNotEmpty &&
                  thread.messages.last.id == message.id
              ? message.previewSnippet
              : thread.lastMessage,
        )
      else
        thread,
  ];
}

List<ChatThread> applyMessageDeletedEvent(
  List<ChatThread> state, {
  required String threadId,
  required String messageId,
}) {
  return [
    for (final thread in state)
      if (thread.id == threadId)
        thread.copyWith(
          clearPinnedMessage: thread.pinnedMessageId == messageId,
          messages: [
            for (final m in thread.messages)
              if (m.id == messageId)
                m.copyWith(
                  text: 'This message was deleted',
                  isDeleted: true,
                  reactions: const {},
                  isStarred: false,
                )
              else
                m,
          ],
          lastMessage: thread.messages.isNotEmpty &&
                  thread.messages.last.id == messageId
              ? 'This message was deleted'
              : thread.lastMessage,
        )
      else
        thread,
  ];
}

List<ChatThread> applyMessageReactionsEvent(
  List<ChatThread> state, {
  required String threadId,
  required String messageId,
  required Map<String, int> reactions,
}) {
  return [
    for (final thread in state)
      if (thread.id == threadId)
        thread.copyWith(
          messages: [
            for (final m in thread.messages)
              if (m.id == messageId) m.copyWith(reactions: reactions) else m,
          ],
        )
      else
        thread,
  ];
}
