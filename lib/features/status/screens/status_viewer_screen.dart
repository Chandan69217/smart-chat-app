import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../chats/providers/chats_provider.dart';
import '../providers/status_provider.dart';

/// Full-screen interactive Story/Status viewer with progress bars,
/// tap prev/next, like heart, delete own status, and reply into chat.
class StatusViewerScreen extends ConsumerStatefulWidget {
  const StatusViewerScreen({super.key, required this.contactId});

  final String contactId;

  @override
  ConsumerState<StatusViewerScreen> createState() => _StatusViewerScreenState();
}

class _StatusViewerScreenState extends ConsumerState<StatusViewerScreen> {
  final TextEditingController _replyController = TextEditingController();
  int _itemIndex = 0;
  double _progress = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startProgress();
  }

  void _startProgress() {
    _timer?.cancel();
    _progress = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 80), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final groups = ref.read(statusProvider);
      final matching = groups.where((g) => g.contactId == widget.contactId);
      final group = matching.isEmpty ? null : matching.first;
      if (group == null || group.items.isEmpty) {
        timer.cancel();
        return;
      }
      ref
          .read(statusProvider.notifier)
          .markViewed(group.contactId, group.items[_itemIndex].id);
      setState(() {
        _progress += 0.016;
        if (_progress >= 1) {
          if (_itemIndex < group.items.length - 1) {
            _itemIndex++;
            _progress = 0;
          } else {
            timer.cancel();
            context.pop();
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matchingGroups = ref
        .watch(statusProvider)
        .where((g) => g.contactId == widget.contactId);
    final group = matchingGroups.isEmpty ? null : matchingGroups.first;

    if (group == null || group.items.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: TextButton(
            onPressed: () => context.pop(),
            child: const Text('Close', style: TextStyle(color: Colors.white)),
          ),
        ),
      );
    }

    final safeIndex = _itemIndex.clamp(0, group.items.length - 1);
    final item = group.items[safeIndex];
    final colors =
        item.backgroundColors ?? const [Color(0xFF1D1024), Color(0xFF2F1C3A)];

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapUp: (details) {
          final width = MediaQuery.sizeOf(context).width;
          if (details.localPosition.dx < width * 0.32) {
            if (safeIndex > 0) {
              setState(() => _itemIndex = safeIndex - 1);
              _startProgress();
            }
          } else {
            if (safeIndex < group.items.length - 1) {
              setState(() => _itemIndex = safeIndex + 1);
              _startProgress();
            } else {
              context.pop();
            }
          }
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: item.imageAsset == null
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: colors,
                  )
                : null,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (item.imageAsset != null)
                Image.asset(item.imageAsset!, fit: BoxFit.cover),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
              if (item.imageAsset == null && item.text != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      item.text!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Column(
                  children: [
                    // Segmented progress bars
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      child: Row(
                        children: List.generate(group.items.length, (i) {
                          final value = i < safeIndex
                              ? 1.0
                              : i == safeIndex
                                  ? _progress
                                  : 0.0;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: value,
                                  minHeight: 3,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.35),
                                  valueColor: const AlwaysStoppedAnimation(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    // Header
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          AppAvatar(
                            assetPath: group.avatarPath,
                            initials: group.name[0],
                            size: 40,
                            borderColor: Colors.white,
                            borderWidth: 1.5,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  group.isMine ? 'My Status' : group.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  item.timeLabel,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (group.isMine)
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                ref
                                    .read(statusProvider.notifier)
                                    .deleteMyStatus(item.id);
                                context.pop();
                              },
                            ),
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                            onPressed: () => context.pop(),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (item.caption != null && item.caption!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        child: Text(
                          item.caption!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (!group.isMine)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 44,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: TextField(
                                  controller: _replyController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: const InputDecoration(
                                    filled: false,
                                    hintText: 'Reply to status...',
                                    hintStyle: TextStyle(color: Colors.white70),
                                    border: InputBorder.none,
                                  ),
                                  onSubmitted: (val) {
                                    if (val.trim().isEmpty) return;
                                    final thread = ref
                                        .read(chatsProvider.notifier)
                                        .ensureThreadForContact(
                                          id: group.contactId,
                                          name: group.name,
                                          avatarPath: group.avatarPath,
                                        );
                                    ref
                                        .read(chatsProvider.notifier)
                                        .sendMessage(thread.id, val);
                                    _replyController.clear();
                                    showAppSnackBar(
                                      context,
                                      'Reply sent to ${group.name}',
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: Icon(
                                item.likes > 0
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: item.likes > 0
                                    ? const Color(0xFFFF6EC4)
                                    : Colors.white,
                                size: 28,
                              ),
                              onPressed: () => ref
                                  .read(statusProvider.notifier)
                                  .likeStatus(group.contactId, item.id),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
