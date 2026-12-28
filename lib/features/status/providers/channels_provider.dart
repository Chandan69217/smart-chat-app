import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/offline_cache_service.dart';

class ChannelItem {
  const ChannelItem({
    required this.id,
    required this.name,
    required this.category,
    required this.followersLabel,
    required this.latestPost,
    this.isVerified = true,
    this.isFollowing = false,
  });

  final String id;
  final String name;
  final String category;
  final String followersLabel;
  final String latestPost;
  final bool isVerified;
  final bool isFollowing;

  ChannelItem copyWith({bool? isFollowing}) {
    return ChannelItem(
      id: id,
      name: name,
      category: category,
      followersLabel: followersLabel,
      latestPost: latestPost,
      isVerified: isVerified,
      isFollowing: isFollowing ?? this.isFollowing,
    );
  }
}

/// Live Channels backed by `/api/channels/**` (zero static seed data).
class ChannelsNotifier extends Notifier<List<ChannelItem>> {
  @override
  List<ChannelItem> build() => const [];

  void clearLocal() => state = const [];

  Future<void> loadFromCache() async {
    final raw = await ref.read(offlineCacheProvider).readList('channels');
    if (raw != null && raw.isNotEmpty && state.isEmpty) {
      _applyRaw(raw);
    }
  }

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/channels');
    final raw = (json['channels'] as List<dynamic>? ?? []);
    ref.read(offlineCacheProvider).writeJson('channels', raw);
    _applyRaw(raw);
  }

  void _applyRaw(List<dynamic> raw) {
    state = raw.map((e) {
      final m = e as Map<String, dynamic>;
      return ChannelItem(
        id: m['id'] as String,
        name: m['name'] as String? ?? 'Channel',
        category: m['category'] as String? ?? '',
        followersLabel: m['followersLabel'] as String? ?? '',
        latestPost: m['latestPost'] as String? ?? '',
        isVerified: m['isVerified'] as bool? ?? true,
        isFollowing: m['isFollowing'] as bool? ?? false,
      );
    }).toList();
  }

  void toggleFollow(String id) {
    state = [
      for (final c in state)
        if (c.id == id) c.copyWith(isFollowing: !c.isFollowing) else c,
    ];
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .post('/channels/$id/follow')
          .catchError((_) => <String, dynamic>{});
    }
  }
}

final channelsProvider = NotifierProvider<ChannelsNotifier, List<ChannelItem>>(
  ChannelsNotifier.new,
);
