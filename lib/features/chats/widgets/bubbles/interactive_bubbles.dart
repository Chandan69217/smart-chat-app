import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../calls/models/call_record.dart';
import '../../../calls/utils/call_log_codec.dart';
import '../../models/chat_message.dart';

class PollBubble extends StatelessWidget {
  const PollBubble({
    super.key,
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

class EventBubble extends StatelessWidget {
  const EventBubble({
    super.key,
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
              Icon(
                Icons.location_on_outlined,
                size: 14,
                color: fg.withValues(alpha: 0.8),
              ),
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

class ReplyQuoteBubble extends StatelessWidget {
  const ReplyQuoteBubble({
    super.key,
    required this.reply,
    required this.isOutgoing,
  });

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

class CallLogBubble extends StatelessWidget {
  const CallLogBubble({
    super.key,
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
    final viewEntry = entry.forViewer(isOutgoing: isOutgoing);
    final fg =
        isOutgoing ? palette.onOutgoingBubble : palette.onIncomingBubble;
    final accentColor = viewEntry.isMissed
        ? palette.error
        : (isOutgoing ? fg : palette.online);

    final iconData = switch ((viewEntry.isVideo, viewEntry.direction)) {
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
              color: viewEntry.isMissed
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
                  viewEntry.title,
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
                  viewEntry.subtitle,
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
