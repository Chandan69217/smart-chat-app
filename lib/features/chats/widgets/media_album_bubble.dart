import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/smart_image.dart';
import '../models/chat_message.dart';

/// WhatsApp-style single bubble box grouping consecutive **photos/videos**
/// (2×2 album grid with `+N` overflow + swipeable viewer) OR consecutive
/// **documents** (stacked file rows inside one shared bubble).
class MediaAlbumBubble extends StatelessWidget {
  const MediaAlbumBubble({
    super.key,
    required this.messages,
    required this.topSpacing,
    required this.onLongPressMessage,
  });

  final List<ChatMessage> messages;
  final double topSpacing;
  final ValueChanged<ChatMessage> onLongPressMessage;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final first = messages.first;
    final last = messages.last;
    final isOutgoing = first.isOutgoing;
    final isDocs = first.type == MessageType.document;
    final fg = isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    final maxWidth =
        MediaQuery.sizeOf(context).width * AppDimensions.bubbleMaxWidthFactor;

    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(isOutgoing ? 20 : AppDimensions.radiusXs),
      bottomRight: Radius.circular(isOutgoing ? AppDimensions.radiusXs : 20),
    );

    final captionText = messages
        .map((m) => m.text.trim())
        .firstWhere((t) => t.isNotEmpty, orElse: () => '');

    return Padding(
      padding: EdgeInsets.only(top: topSpacing),
      child: Align(
        alignment: isOutgoing ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment:
                isOutgoing ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onLongPress: () => onLongPressMessage(last),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isOutgoing ? null : palette.incomingBubble,
                    gradient: isOutgoing ? palette.primaryGradient : null,
                    borderRadius: borderRadius,
                    border: isOutgoing
                        ? null
                        : Border.all(
                            color: palette.incomingBubbleBorder,
                            width: 1.4,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: isOutgoing
                            ? palette.primaryShadow.withValues(alpha: 0.24)
                            : palette.secondaryShadow.withValues(alpha: 0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isDocs)
                        _buildDocsStack(context, palette, fg, isOutgoing)
                      else
                        _buildMediaGrid(context, palette),
                      if (captionText.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                          child: Text(
                            captionText,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: fg,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${messages.length} ${isDocs ? "files" : "items"} · ${last.timeLabel}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: palette.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    if (isOutgoing) ...[
                      const SizedBox(width: 4),
                      Icon(
                        switch (last.deliveryStatus) {
                          MessageDeliveryStatus.sending =>
                            Icons.access_time_rounded,
                          MessageDeliveryStatus.sent => Icons.done_rounded,
                          MessageDeliveryStatus.delivered =>
                            Icons.done_all_rounded,
                          MessageDeliveryStatus.read => Icons.done_all_rounded,
                        },
                        size: 13,
                        color: last.isRead
                            ? palette.primary
                            : palette.onSurfaceVariant.withValues(alpha: 0.5),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGrid(BuildContext context, dynamic palette) {
    const gap = 3.0;
    const width = 248.0;

    if (messages.length == 2) {
      return SizedBox(
        width: width,
        height: 146,
        child: Row(
          children: [
            Expanded(child: _mediaTile(context, 0)),
            const SizedBox(width: gap),
            Expanded(child: _mediaTile(context, 1)),
          ],
        ),
      );
    }

    if (messages.length == 3) {
      return SizedBox(
        width: width,
        height: 224,
        child: Column(
          children: [
            Expanded(flex: 6, child: _mediaTile(context, 0)),
            const SizedBox(height: gap),
            Expanded(
              flex: 5,
              child: Row(
                children: [
                  Expanded(child: _mediaTile(context, 1)),
                  const SizedBox(width: gap),
                  Expanded(child: _mediaTile(context, 2)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final extra = messages.length - 4;
    return SizedBox(
      width: width,
      height: 244,
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: _mediaTile(context, 0)),
                const SizedBox(width: gap),
                Expanded(child: _mediaTile(context, 1)),
              ],
            ),
          ),
          const SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _mediaTile(context, 2)),
                const SizedBox(width: gap),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _mediaTile(context, 3),
                      if (extra > 0)
                        GestureDetector(
                          onTap: () => _openAlbumViewer(context, 3),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.56),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '+$extra',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mediaTile(BuildContext context, int idx) {
    final msg = messages[idx];
    final isVideo = msg.type == MessageType.video;

    return GestureDetector(
      onTap: () => _openAlbumViewer(context, idx),
      onLongPress: () => onLongPressMessage(msg),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox.expand(
          child: isVideo
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF4A2A6A), Colors.black87],
                        ),
                      ),
                    ),
                    const Center(
                      child: Icon(
                        Icons.play_circle_fill_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                    if (msg.videoDurationLabel != null)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            msg.videoDurationLabel!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              : SmartImage(path: msg.imageAsset, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _buildDocsStack(
    BuildContext context,
    dynamic palette,
    Color fg,
    bool isOutgoing,
  ) {
    return SizedBox(
      width: 248,
      child: Column(
        children: List.generate(messages.length, (i) {
          final msg = messages[i];
          final info = msg.documentInfo;
          return Padding(
            padding: EdgeInsets.only(bottom: i < messages.length - 1 ? 6 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onLongPress: () => onLongPressMessage(msg),
              onTap: () {
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(info?.fileName ?? 'Document'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Type: ${info?.extension ?? "FILE"}'),
                        if (info?.sizeLabel.isNotEmpty ?? false)
                          Text('Size: ${info!.sizeLabel}'),
                        if (msg.text.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Caption: ${msg.text}'),
                        ],
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: info?.filePath ?? info?.fileName ?? '',
                            ),
                          );
                          Navigator.pop(ctx);
                          showAppSnackBar(context, 'File info copied');
                        },
                        child: const Text('Copy Info'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isOutgoing
                      ? Colors.black.withValues(alpha: 0.14)
                      : palette.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.tertiary.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        info?.extension ?? 'DOC',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isOutgoing ? fg : palette.tertiary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info?.fileName ?? 'Document',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            info?.sizeLabel ?? 'Tap for details',
                            style: TextStyle(
                              color: fg.withValues(alpha: 0.72),
                              fontSize: 11,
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
        }),
      ),
    );
  }

  void _openAlbumViewer(BuildContext context, int initialIndex) {
    final controller = PageController(initialPage: initialIndex);
    var current = initialIndex;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.96),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final active = messages[current];
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              title: Text(
                '${current + 1} / ${messages.length}',
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            body: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: controller,
                    itemCount: messages.length,
                    onPageChanged: (i) => setState(() => current = i),
                    itemBuilder: (_, i) {
                      final m = messages[i];
                      if (m.type == MessageType.video) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_circle_fill_rounded,
                                color: Colors.white,
                                size: 72,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                m.videoDurationLabel ?? 'Video',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4,
                        child: Center(
                          child: SmartImage(
                            path: m.imageAsset,
                            fit: BoxFit.contain,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (active.text.trim().isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      child: Text(
                        active.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
