import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/maps_launcher.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/smart_image.dart';
import '../../calls/models/call_record.dart';
import '../../calls/utils/call_log_codec.dart';
import '../models/chat_message.dart';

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
                        _ReplyQuote(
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
                      if (message.isEdited && !message.isDeleted) ...[
                        Text(
                          'Edited · ',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color:
                                palette.onSurfaceVariant.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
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
            return _CallLogBubble(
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
              onTap: () => _showVideoPreviewSheet(context, message),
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
      MessageType.audio => _VoiceNotePlayer(
          durationSeconds: message.audioDurationSeconds ?? 12,
          audioPath: message.imageAsset,
          isOutgoing: isOutgoing,
        ),
      MessageType.document => _DocumentCard(
          info: message.documentInfo ??
              const SharedDocumentInfo(
                fileName: 'Document.pdf',
                sizeLabel: '1.2 MB',
                extension: 'PDF',
              ),
          caption: message.text,
          isOutgoing: isOutgoing,
        ),
      MessageType.location => _LocationCard(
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
      MessageType.contactCard => _ContactCard(
          info: message.contactInfo ??
              const SharedContactInfo(
                contactId: 'sarah-chen',
                name: 'Contact',
                phone: '+1 (555) 010-0000',
              ),
          isOutgoing: isOutgoing,
        ),
      MessageType.poll => _PollBubble(
          poll: message.pollInfo ??
              const PollInfo(question: 'Poll', options: []),
          isOutgoing: isOutgoing,
          onVote: onVotePoll,
        ),
      MessageType.event => _EventBubble(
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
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

class _PollBubble extends StatelessWidget {
  const _PollBubble({
    required this.poll,
    required this.isOutgoing,
    this.onVote,
  });

  final PollInfo poll;
  final bool isOutgoing;
  final ValueChanged<String>? onVote;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    final total = poll.totalVotes == 0 ? 1 : poll.totalVotes;

    return SizedBox(
      width: 230,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.poll_rounded, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                poll.allowMultiple ? 'Select one or more' : 'Select one',
                style: TextStyle(
                  color: fg.withValues(alpha: 0.78),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            poll.question,
            style: TextStyle(
              color: fg,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...poll.options.map((opt) {
            final pct = opt.votes / total;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => onVote?.call(opt.id),
                borderRadius: BorderRadius.circular(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          opt.votedByMe
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: fg,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            opt.label,
                            style: TextStyle(
                              color: fg,
                              fontWeight: opt.votedByMe
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          '${opt.votes}',
                          style: TextStyle(
                            color: fg.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: poll.totalVotes == 0 ? 0 : pct,
                        minHeight: 6,
                        backgroundColor: fg.withValues(alpha: 0.2),
                        valueColor: AlwaysStoppedAnimation(fg),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          Text(
            '${poll.totalVotes} vote(s)',
            style: TextStyle(
              color: fg.withValues(alpha: 0.72),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventBubble extends StatelessWidget {
  const _EventBubble({
    required this.event,
    required this.isOutgoing,
    this.onRsvp,
  });

  final EventInfo event;
  final bool isOutgoing;
  final ValueChanged<EventRsvp>? onRsvp;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    return SizedBox(
      width: 235,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: fg.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.event_rounded, color: fg, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      event.dateLabel,
                      style: TextStyle(
                        color: fg.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.location_on_outlined,
                  size: 14, color: fg.withValues(alpha: 0.8)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${event.location} · ${event.goingCount} going',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.8),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final item in const [
                (EventRsvp.going, 'Going'),
                (EventRsvp.maybe, 'Maybe'),
                (EventRsvp.cantGo, "Can't"),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: InkWell(
                      onTap: () => onRsvp?.call(item.$1),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: event.myRsvp == item.$1
                              ? fg
                              : fg.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: event.myRsvp == item.$1
                                ? (isOutgoing
                                    ? palette.primary
                                    : palette.surfaceContainerLowest)
                                : fg,
                          ),
                        ),
                      ),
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

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({required this.reply, required this.isOutgoing});

  final ReplyPreview reply;
  final bool isOutgoing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isOutgoing
            ? Colors.black.withValues(alpha: 0.16)
            : palette.primaryFixed.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: isOutgoing ? palette.onOutgoingBubble : palette.primary,
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reply.senderName,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isOutgoing ? palette.onOutgoingBubble : palette.primary,
            ),
          ),
          Text(
            reply.snippet,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: (isOutgoing
                      ? palette.onOutgoingBubble
                      : palette.onSurfaceVariant)
                  .withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceNotePlayer extends StatefulWidget {
  const _VoiceNotePlayer({
    required this.durationSeconds,
    required this.isOutgoing,
    this.audioPath,
  });

  final int durationSeconds;
  final bool isOutgoing;
  final String? audioPath;

  @override
  State<_VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<_VoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  bool _playing = false;
  double _progress = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static const _bars = [
    0.35, 0.7, 0.5, 0.9, 0.6, 0.4, 0.85, 0.95, 0.55, 0.75, 0.45, 0.8,
    0.65, 0.35, 0.7, 0.9, 0.5, 0.4,
  ];

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.durationSeconds);
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() => _playing = s == PlayerState.playing);
      if (s == PlayerState.completed) {
        setState(() {
          _progress = 0;
          _position = Duration.zero;
        });
      }
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (!mounted || d.inMilliseconds <= 0) return;
      setState(() => _duration = d);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (!mounted) return;
      final totalMs = _duration.inMilliseconds;
      setState(() {
        _position = p;
        _progress = totalMs > 0 ? (p.inMilliseconds / totalMs).clamp(0, 1) : 0;
      });
    });
  }

  Future<void> _toggle() async {
    final path = widget.audioPath?.trim() ?? '';
    if (path.isEmpty) {
      showAppSnackBar(
        context,
        'Audio file is unavailable for this voice note.',
        isError: true,
      );
      return;
    }

    try {
      if (_playing) {
        await _player.pause();
        return;
      }
      if (path.startsWith('http://') || path.startsWith('https://')) {
        await _player.play(UrlSource(path));
      } else if (!kIsWeb && File(path).existsSync()) {
        await _player.play(DeviceFileSource(path));
      } else {
        if (mounted) {
          showAppSnackBar(
            context,
            'Voice recording file not found on this device.',
            isError: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Could not play voice note: $e', isError: true);
      }
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = widget.isOutgoing ? palette.onOutgoingBubble : palette.primary;
    final muted = fg.withValues(alpha: 0.35);
    final shownSecs = _playing ? _position.inSeconds : widget.durationSeconds;
    final mins = shownSecs ~/ 60;
    final secs = (shownSecs % 60).toString().padLeft(2, '0');

    return SizedBox(
      width: 210,
      child: Row(
        children: [
          InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: fg,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 24,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(_bars.length, (i) {
                      final active = i / _bars.length <= _progress;
                      return Container(
                        width: 3,
                        height: 6 + (_bars[i] * 16),
                        decoration: BoxDecoration(
                          color: active ? fg : muted,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$mins:$secs',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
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
                        info.sizeLabel.isNotEmpty ? info.sizeLabel : 'Tap for details',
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

class _LocationCard extends StatelessWidget {
  const _LocationCard({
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
                      label: Text(
                        isLive ? 'Track on Maps' : 'Open Maps',
                      ),
                    ),
                  if (!isEnded)
                    TextButton(
                      onPressed: () {
                        final clean =
                            info.coordinates.replaceFirst('LIVE · ', '');
                        Clipboard.setData(
                          ClipboardData(
                            text: '${info.placeName} ($clean)',
                          ),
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

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.info, required this.isOutgoing});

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

void _showVideoPreviewSheet(BuildContext context, ChatMessage message) {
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
                  child: const Text('Copy Path'),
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

class _CallLogBubble extends StatelessWidget {
  const _CallLogBubble({
    required this.entry,
    required this.isOutgoing,
    this.onCallBack,
  });

  final CallLogEntry entry;
  final bool isOutgoing;
  final VoidCallback? onCallBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    final accentColor = entry.isMissed
        ? palette.error
        : (isOutgoing ? fg : palette.online);

    final iconData = switch ((entry.isVideo, entry.direction)) {
      (true, CallDirection.missed) => Icons.missed_video_call_rounded,
      (true, _) => Icons.videocam_rounded,
      (false, CallDirection.missed) => Icons.call_missed_rounded,
      (false, CallDirection.incoming) => Icons.call_received_rounded,
      (false, CallDirection.outgoing) => Icons.call_made_rounded,
    };

    return SizedBox(
      width: 224,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: entry.isMissed
                  ? palette.error.withValues(alpha: isOutgoing ? 0.28 : 0.14)
                  : fg.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(iconData, color: accentColor, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onCallBack != null)
            IconButton(
              tooltip: entry.isVideo ? 'Video call back' : 'Call back',
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(6),
              onPressed: onCallBack,
              icon: Icon(
                entry.isVideo ? Icons.videocam_outlined : Icons.call_outlined,
                color: fg,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}
