import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks live `typing:update` events per thread with automatic staleness expiry
/// so a dropped disconnect never leaves "typing..." stuck on screen.
class TypingUsersNotifier extends Notifier<Map<String, Set<String>>> {
  final Map<String, Timer> _expiryTimers = {};

  @override
  Map<String, Set<String>> build() {
    ref.onDispose(() {
      for (final timer in _expiryTimers.values) {
        timer.cancel();
      }
      _expiryTimers.clear();
    });
    return const {};
  }

  void handleTypingUpdate({
    required String threadId,
    required String userId,
    required bool isTyping,
  }) {
    final timerKey = '$threadId:$userId';
    _expiryTimers.remove(timerKey)?.cancel();

    final current = Set<String>.from(state[threadId] ?? const {});
    if (isTyping) {
      current.add(userId);
      _expiryTimers[timerKey] = Timer(const Duration(seconds: 6), () {
        handleTypingUpdate(threadId: threadId, userId: userId, isTyping: false);
      });
    } else {
      current.remove(userId);
    }

    final next = Map<String, Set<String>>.from(state);
    if (current.isEmpty) {
      next.remove(threadId);
    } else {
      next[threadId] = current;
    }
    state = next;
  }

  void clearThread(String threadId) {
    final next = Map<String, Set<String>>.from(state)..remove(threadId);
    state = next;
  }
}

final typingUsersProvider =
    NotifierProvider<TypingUsersNotifier, Map<String, Set<String>>>(
  TypingUsersNotifier.new,
);

final isThreadTypingProvider = Provider.family<bool, String>((ref, threadId) {
  final map = ref.watch(typingUsersProvider);
  final users = map[threadId];
  return users != null && users.isNotEmpty;
});
