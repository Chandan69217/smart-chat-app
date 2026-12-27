import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/maps_launcher.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../models/chat_message.dart';

class DocumentCardBubble extends StatelessWidget {
  const DocumentCardBubble({
    super.key,
    required this.info,
    required this.caption,
    required this.isOutgoing,
  });

  final SharedDocumentInfo info;
  final String caption;
  final bool isOutgoing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(info.fileName),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Type: ${info.extension}'),
                    if (info.sizeLabel.isNotEmpty)
                      Text('Size: ${info.sizeLabel}'),
                    if (info.filePath != null && info.filePath!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        info.filePath!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: info.filePath ?? info.fileName),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.tertiary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    info.extension,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isOutgoing ? fg : palette.tertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        info.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        info.sizeLabel.isNotEmpty
                            ? info.sizeLabel
                            : 'Tap for details',
                        style: TextStyle(
                          color: fg.withValues(alpha: 0.72),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: fg.withValues(alpha: 0.72),
                ),
              ],
            ),
          ),
        ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(caption, style: context.textTheme.bodyMedium?.copyWith(color: fg)),
        ],
      ],
    );
  }
}

class LocationCardBubble extends StatelessWidget {
  const LocationCardBubble({
    super.key,
    required this.info,
    required this.caption,
    required this.isOutgoing,
    this.onStopLive,
  });

  final SharedLocationInfo info;
  final String caption;
  final bool isOutgoing;
  final VoidCallback? onStopLive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    final isLive = info.coordinates.startsWith('LIVE');
    final isEnded =
        info.coordinates == 'ENDED' || info.coordinates == 'STOPPED';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      isLive
                          ? Icons.share_location_rounded
                          : Icons.location_on_rounded,
                      color: isEnded ? palette.onSurfaceVariant : palette.online,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(info.placeName)),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.address),
                    if (info.coordinates.isNotEmpty && !isEnded) ...[
                      const SizedBox(height: 8),
                      Text(
                        info.coordinates.replaceFirst('LIVE · ', ''),
                        style: context.textTheme.bodySmall?.copyWith(
                          color: palette.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  if (isLive && isOutgoing && onStopLive != null)
                    TextButton(
                      onPressed: () {
                        onStopLive!();
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        'Stop Sharing',
                        style: TextStyle(color: palette.error),
                      ),
                    ),
                  if (!isEnded && info.coordinates.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        openInGoogleMaps(
                          context,
                          coordinates: info.coordinates,
                          label: info.placeName,
                          isLive: isLive,
                        );
                      },
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: Text(isLive ? 'Track on Maps' : 'Open Maps'),
                    ),
                  if (!isEnded)
                    TextButton(
                      onPressed: () {
                        final clean =
                            info.coordinates.replaceFirst('LIVE · ', '');
                        Clipboard.setData(
                          ClipboardData(text: '${info.placeName} ($clean)'),
                        );
                        Navigator.pop(ctx);
                        showAppSnackBar(context, 'Coordinates copied');
                      },
                      child: const Text('Copy'),
                    ),
                ],
              ),
            );
          },
          child: Container(
            width: 230,
            decoration: BoxDecoration(
              color: palette.tertiaryFixed.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: (isEnded
                                ? palette.onSurfaceVariant
                                : palette.online)
                            .withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isLive
                            ? Icons.share_location_rounded
                            : Icons.location_on_rounded,
                        color: isEnded
                            ? palette.onSurfaceVariant
                            : palette.online,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  info.placeName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.onTertiaryFixed,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              if (isLive) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.online,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: const Text(
                                    'LIVE',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Text(
                            info.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.onTertiaryFixed
                                  .withValues(alpha: 0.78),
                              fontSize: 11,
                            ),
                          ),
                          if (info.coordinates.isNotEmpty && !isEnded)
                            Text(
                              info.coordinates.replaceFirst('LIVE · ', ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.onTertiaryFixed
                                    .withValues(alpha: 0.65),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isEnded && info.coordinates.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Divider(
                    height: 1,
                    color: palette.onTertiaryFixed.withValues(alpha: 0.16),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => openInGoogleMaps(
                            context,
                            coordinates: info.coordinates,
                            label: info.placeName,
                            isLive: isLive,
                          ),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: palette.onTertiaryFixed,
                          ),
                          icon: const Icon(Icons.map_rounded, size: 15),
                          label: Text(
                            isLive ? 'Track Live' : 'Google Maps',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      if (isLive && isOutgoing && onStopLive != null)
                        TextButton(
                          onPressed: onStopLive,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: palette.error,
                          ),
                          child: const Text(
                            'Stop',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(caption, style: context.textTheme.bodyMedium?.copyWith(color: fg)),
        ],
      ],
    );
  }
}

class ContactCardBubble extends StatelessWidget {
  const ContactCardBubble({
    super.key,
    required this.info,
    required this.isOutgoing,
  });

  final SharedContactInfo info;
  final bool isOutgoing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    return SizedBox(
      width: 210,
      child: Column(
        children: [
          Row(
            children: [
              AppAvatar(
                assetPath: info.avatarPath,
                initials: info.name.isNotEmpty ? info.name[0] : 'C',
                size: 40,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      info.phone,
                      style: TextStyle(
                        color: fg.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(color: fg.withValues(alpha: 0.2), height: 1),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: info.phone));
                    showAppSnackBar(context, 'Phone number copied');
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: fg,
                  ),
                  child: const Text(
                    'Copy',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (info.contactId.isNotEmpty)
                Expanded(
                  child: TextButton(
                    onPressed: () => context.push('/contacts/${info.contactId}'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: fg,
                    ),
                    child: const Text(
                      'View',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

void showVideoPreviewSheet(BuildContext context, ChatMessage message) {
  final palette = context.palette;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: palette.secondary.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.videocam_rounded, color: palette.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.text.isNotEmpty ? message.text : 'Shared Video',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${message.videoDurationLabel ?? "Video"} · ${message.timeLabel}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (message.imageAsset != null &&
                message.imageAsset!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                message.imageAsset!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.labelSmall?.copyWith(
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: message.imageAsset ?? message.text),
                    );
                    Navigator.pop(ctx);
                    showAppSnackBar(context, 'Video info copied');
                  },
                  child: const Text('Copy Info'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
