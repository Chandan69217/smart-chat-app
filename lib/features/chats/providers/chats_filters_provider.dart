import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import 'chats_provider.dart';

enum ChatFilter { all, unread, groups, starred }

class ChatSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String value) => state = value;
}

final chatSearchProvider = NotifierProvider<ChatSearchNotifier, String>(
  ChatSearchNotifier.new,
);

class ChatFilterNotifier extends Notifier<ChatFilter> {
  @override
  ChatFilter build() => ChatFilter.all;

  void setFilter(ChatFilter filter) => state = filter;
}

final chatFilterProvider = NotifierProvider<ChatFilterNotifier, ChatFilter>(
  ChatFilterNotifier.new,
);

final filteredChatsProvider = Provider<List<ChatThread>>((ref) {
  final threads = ref.watch(chatsProvider);
  final query = ref.watch(chatSearchProvider).trim().toLowerCase();
  final filter = ref.watch(chatFilterProvider);

  final list = threads.where((t) {
    if (t.isArchived || t.isLocked) return false;
    final matchesQuery = query.isEmpty ||
        t.name.toLowerCase().contains(query) ||
        t.lastMessage.toLowerCase().contains(query);
    if (!matchesQuery) return false;
    return switch (filter) {
      ChatFilter.all => true,
      ChatFilter.unread => t.unreadCount > 0,
      ChatFilter.groups => t.isGroup,
      ChatFilter.starred => t.hasStarredMessages,
    };
  }).toList();

  list.sort((a, b) {
    if (a.isPinned == b.isPinned) return 0;
    return a.isPinned ? -1 : 1;
  });
  return list;
});

final archivedChatsProvider = Provider<List<ChatThread>>((ref) {
  return ref
      .watch(chatsProvider)
      .where((t) => t.isArchived && !t.isLocked)
      .toList();
});

final lockedChatsProvider = Provider<List<ChatThread>>((ref) {
  return ref.watch(chatsProvider).where((t) => t.isLocked).toList();
});

final allStarredMessagesProvider =
    Provider<List<({ChatThread thread, ChatMessage message})>>((ref) {
  final results = <({ChatThread thread, ChatMessage message})>[];
  for (final thread in ref.watch(chatsProvider)) {
    for (final msg in thread.messages) {
      if (msg.isStarred && !msg.isDeleted) {
        results.add((thread: thread, message: msg));
      }
    }
  }
  return results;
});
