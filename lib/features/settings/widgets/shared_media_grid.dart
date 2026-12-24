import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/smart_image.dart';
import '../../chats/models/chat_message.dart';
import '../../chats/providers/chats_provider.dart';

/// Live Shared Media 3-column bento grid backed directly by `chatsProvider`
/// (zero static hardcoded images or fake `+12` counts).
class SharedMediaGrid extends ConsumerWidget {
  const SharedMediaGrid({
    super.key,
    required this.onViewAll,
    this.threadId,
  });

  final VoidCallback onViewAll;
  final String? threadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final threads = ref.watch(chatsProvider);
    final scoped = threadId == null
        ? threads
        : threads.where((t) => t.id == threadId).toList();

    final mediaMessages = <ChatMessage>[];
    for (final thread in scoped) {
      for (final msg in thread.messages) {
        if (msg.isDeleted) continue;
        if ((msg.type == MessageType.image || msg.type == MessageType.video) &&
            msg.imageAsset != null &&
            msg.imageAsset!.isNotEmpty) {
          mediaMessages.add(msg);
        }
      }
    }

    final extraCount =
        mediaMessages.length > 3 ? mediaMessages.length - 3 : 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.marginMain),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Shared Content',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: onViewAll,
                child: Text(
                  'View All',
                  style: context.textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (mediaMessages.isEmpty)
            Material(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onViewAll,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 22,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: palette.primaryFixed,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.perm_media_outlined,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No shared media yet',
                              style: context.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Tap to browse docs, links, audio, polls & more.',
                              style: context.textTheme.bodySmall?.copyWith(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.primary,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 204,
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _tile(
                      context,
                      mediaMessages[0],
                    ),
                  ),
                  if (mediaMessages.length > 1) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: _tile(context, mediaMessages[1]),
                          ),
                          if (mediaMessages.length > 2) ...[
                            const SizedBox(height: 8),
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _tile(context, mediaMessages[2]),
                                  if (extraCount > 0)
                                    GestureDetector(
                                      onTap: onViewAll,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.48),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '+$extraCount',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, ChatMessage msg) {
    final isVideo = msg.type == MessageType.video;
    return GestureDetector(
      onTap: () {
        if (isVideo) {
          onViewAll();
        } else if (msg.imageAsset != null) {
          showFullScreenImageViewer(
            context,
            path: msg.imageAsset!,
            caption: msg.text,
            subtitle: msg.timeLabel,
          );
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox.expand(
          child: isVideo
              ? Container(
                  color: Colors.black87,
                  child: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                )
              : SmartImage(
                  path: msg.imageAsset,
                  fit: BoxFit.cover,
                ),
        ),
      ),
    );
  }
}
