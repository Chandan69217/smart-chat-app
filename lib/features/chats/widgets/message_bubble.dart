import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/smart_image.dart';
import '../../calls/utils/call_log_codec.dart';
import '../models/chat_message.dart';
import 'bubbles/interactive_bubbles.dart';
import 'bubbles/media_bubbles.dart';
import 'bubbles/voice_note_player.dart';

/// Rich WhatsApp-style message bubble supporting text, photo, video,
/// playable voice notes, documents, location cards, contact cards,
/// reply quotes, emoji reaction pills, star indicator & delivery ticks.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.showTimestamp,
    required this.topSpacing,
    required this.onLongPress,
    required this.onReactionTap,
    this.onVotePoll,
    this.onEventRsvp,
    this.onStopLiveLocation,
    this.onCallBack,
    this.isHighlighted = false,
  });

  final ChatMessage message;
  final bool showTimestamp;
  final double topSpacing;
  final VoidCallback onLongPress;
  final ValueChanged<String> onReactionTap;
  final ValueChanged<String>? onVotePoll;
  final ValueChanged<EventRsvp>? onEventRsvp;
  final VoidCallback? onStopLiveLocation;
  final ValueChanged<bool>? onCallBack;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maxWidth =
        MediaQuery.sizeOf(context).width * AppDimensions.bubbleMaxWidthFactor;
    final isOutgoing = message.isOutgoing;

    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(isOutgoing ? 20 : AppDimensions.radiusXs),
      bottomRight: Radius.circular(isOutgoing ? AppDimensions.radiusXs : 20),
    );

    final bubbleBody = message.isDeleted
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.block_rounded,
                size: 15,
                color: (isOutgoing
                        ? palette.onOutgoingBubble
                        : palette.onSurfaceVariant)
                    .withValues(alpha: 0.75),
              ),
              const SizedBox(width: 6),
              Text(
                'This message was deleted',
                style: context.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: (isOutgoing
                          ? palette.onOutgoingBubble
                          : palette.onSurfaceVariant)
                      .withValues(alpha: 0.8),
                ),
              ),
            ],
          )
        : _buildContent(context, isOutgoing);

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
                onLongPress: onLongPress,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isOutgoing ? null : palette.incomingBubble,
                    gradient: isOutgoing ? palette.primaryGradient : null,
                    borderRadius: borderRadius,
                    border: isHighlighted
                        ? Border.all(color: palette.tertiary, width: 2.2)
                        : isOutgoing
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
                      if (message.replyTo != null && !message.isDeleted)
                        ReplyQuoteBubble(
                          reply: message.replyTo!,
                          isOutgoing: isOutgoing,
                        ),
                      bubbleBody,
                    ],
                  ),
                ),
              ),
              if (message.reactions.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  children: message.reactions.entries.map((entry) {
                    return GestureDetector(
                      onTap: () => onReactionTap(entry.key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: palette.primary.withValues(alpha: 0.35),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Text(
                          entry.value > 1
                              ? '${entry.key} ${entry.value}'
                              : entry.key,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (showTimestamp) ...[
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (message.isStarred) ...[
                        Icon(
                          Icons.star_rounded,
                          size: 12,
                          color: palette.away,
                        ),
                        const SizedBox(width: 3),
                      ],
                      if (message.isEdited && !message.isDeleted)
                        Text(
                          'Edited · ',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color:
                                palette.onSurfaceVariant.withValues(alpha: 0.7),
                          ),
                        ),
                      Text(
                        message.timeLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color:
                              palette.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                      ),
                      if (isOutgoing) ...[
                        const SizedBox(width: 4),
                        Icon(
                          switch (message.deliveryStatus) {
                            MessageDeliveryStatus.sending =>
                              Icons.access_time_rounded,
                            MessageDeliveryStatus.sent => Icons.done_rounded,
                            MessageDeliveryStatus.delivered =>
                              Icons.done_all_rounded,
                            MessageDeliveryStatus.read =>
                              Icons.done_all_rounded,
                          },
                          size: 13,
                          color: message.isRead
                              ? palette.primary
                              : palette.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, bool isOutgoing) {
    final palette = context.palette;
    final fg = isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;

    return switch (message.type) {
      MessageType.text => () {
          final callEntry = CallLogCodec.tryDecode(message.text);
          if (callEntry != null) {
            return CallLogBubble(
              entry: callEntry,
              isOutgoing: isOutgoing,
              onCallBack: onCallBack == null
                  ? null
                  : () => onCallBack!(callEntry.isVideo),
            );
          }
          return Text(
            message.text,
            style:
                context.textTheme.bodyMedium?.copyWith(color: fg, height: 1.38),
          );
        }(),
      MessageType.image => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.imageAsset != null && message.imageAsset!.isNotEmpty)
              GestureDetector(
                onTap: () => showFullScreenImageViewer(
                  context,
                  path: message.imageAsset!,
                  caption: message.text,
                  subtitle: message.timeLabel,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SmartImage(
                    path: message.imageAsset,
                    width: 230,
                    height: 180,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (message.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                message.text,
                style: context.textTheme.bodyMedium?.copyWith(color: fg),
              ),
            ],
          ],
        ),
      MessageType.video => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => showVideoPreviewSheet(context, message),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (message.imageAsset != null &&
                        message.imageAsset!.startsWith('assets/'))
                      SmartImage(
                        path: message.imageAsset,
                        height: 150,
                        width: 230,
                        fit: BoxFit.cover,
                      )
                    else
                      Container(
                        height: 140,
                        width: 230,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              palette.secondary.withValues(alpha: 0.78),
                              Colors.black87,
                            ],
                          ),
                        ),
                      ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          message.videoDurationLabel ?? 'VIDEO',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (message.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                message.text,
                style: context.textTheme.bodyMedium?.copyWith(color: fg),
              ),
            ],
          ],
        ),
      MessageType.audio => VoiceNotePlayer(
          durationSeconds: message.audioDurationSeconds ?? 12,
          audioPath: message.imageAsset,
          isOutgoing: isOutgoing,
        ),
      MessageType.document => DocumentCardBubble(
          info: message.documentInfo ??
              const SharedDocumentInfo(
                fileName: 'Document.pdf',
                sizeLabel: '1.2 MB',
                extension: 'PDF',
              ),
          caption: message.text,
          isOutgoing: isOutgoing,
        ),
      MessageType.location => LocationCardBubble(
          info: message.locationInfo ??
              const SharedLocationInfo(
                placeName: 'Shared Location',
                address: 'GPS pin',
                coordinates: '',
              ),
          caption: message.text,
          isOutgoing: isOutgoing,
          onStopLive: onStopLiveLocation,
        ),
      MessageType.contactCard => ContactCardBubble(
          info: message.contactInfo ??
              const SharedContactInfo(
                contactId: 'sarah-chen',
                name: 'Contact',
                phone: '+1 (555) 010-0000',
              ),
          isOutgoing: isOutgoing,
        ),
      MessageType.poll => PollBubble(
          poll:
              message.pollInfo ?? const PollInfo(question: 'Poll', options: []),
          isOutgoing: isOutgoing,
          onVote: onVotePoll,
        ),
      MessageType.event => EventBubble(
          event: message.eventInfo ??
              const EventInfo(
                title: 'Event',
                dateLabel: 'TBD',
                location: 'TBD',
              ),
          isOutgoing: isOutgoing,
          onRsvp: onEventRsvp,
        ),
      MessageType.sticker => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.stickerEmoji ?? '🎉',
              style: const TextStyle(fontSize: 64),
            ),
            if (message.stickerLabel != null)
              Text(
                message.stickerLabel!,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      MessageType.gif => Container(
          width: 190,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
          decoration: BoxDecoration(
            gradient: palette.accentBlendGradient,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                message.stickerEmoji ?? '💃',
                style: const TextStyle(fontSize: 44),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'GIF · ${message.stickerLabel ?? "Candy Pop"}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
    };
  }
}
