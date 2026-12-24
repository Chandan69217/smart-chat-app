import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/smart_image.dart';
import '../../chats/models/chat_message.dart';
import '../../chats/providers/chats_provider.dart';

class _SharedEntry {
  const _SharedEntry({
    required this.threadId,
    required this.threadName,
    required this.message,
  });

  final String threadId;
  final String threadName;
  final ChatMessage message;
}

class _SharedLink {
  const _SharedLink({
    required this.threadId,
    required this.threadName,
    required this.url,
    required this.timeLabel,
  });

  final String threadId;
  final String threadName;
  final String url;
  final String timeLabel;
}

/// Full live Shared Content browser across all chats or scoped to a single
/// `threadId`: **Media · Docs · Links · Audio · Polls/Events · Places/Contacts**.
class SharedContentScreen extends ConsumerStatefulWidget {
  const SharedContentScreen({super.key, this.threadId});

  final String? threadId;

  @override
  ConsumerState<SharedContentScreen> createState() =>
      _SharedContentScreenState();
}

class _SharedContentScreenState extends ConsumerState<SharedContentScreen> {
  static final RegExp _urlRegex = RegExp(
    r'(https?:\/\/[^\s]+|www\.[^\s]+)',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (widget.threadId != null) {
        ref.read(chatsProvider.notifier).loadMessages(widget.threadId!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final threads = ref.watch(chatsProvider);
    final scoped = widget.threadId == null
        ? threads
        : threads.where((t) => t.id == widget.threadId).toList();

    final title = widget.threadId == null
        ? 'Shared Content'
        : (scoped.isNotEmpty ? '${scoped.first.name} · Shared' : 'Shared Content');

    final media = <_SharedEntry>[];
    final docs = <_SharedEntry>[];
    final links = <_SharedLink>[];
    final audio = <_SharedEntry>[];
    final pollsEvents = <_SharedEntry>[];
    final placesContacts = <_SharedEntry>[];

    for (final thread in scoped) {
      for (final msg in thread.messages) {
        if (msg.isDeleted) continue;
        final entry = _SharedEntry(
          threadId: thread.id,
          threadName: thread.name,
          message: msg,
        );
        switch (msg.type) {
          case MessageType.image:
          case MessageType.video:
            media.add(entry);
          case MessageType.document:
            docs.add(entry);
          case MessageType.audio:
            audio.add(entry);
          case MessageType.poll:
          case MessageType.event:
            pollsEvents.add(entry);
          case MessageType.location:
          case MessageType.contactCard:
            placesContacts.add(entry);
          case MessageType.text:
            for (final m in _urlRegex.allMatches(msg.text)) {
              final url = m.group(0);
              if (url != null) {
                links.add(
                  _SharedLink(
                    threadId: thread.id,
                    threadName: thread.name,
                    url: url,
                    timeLabel: msg.timeLabel,
                  ),
                );
              }
            }
          case MessageType.sticker:
          case MessageType.gif:
            break;
        }
      }
    }

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          title: Text(title),
          bottom: TabBar(
            isScrollable: true,
            labelColor: palette.primary,
            unselectedLabelColor: palette.onSurfaceVariant,
            indicatorColor: palette.primary,
            tabs: [
              Tab(text: 'Media (${media.length})'),
              Tab(text: 'Docs (${docs.length})'),
              Tab(text: 'Links (${links.length})'),
              Tab(text: 'Audio (${audio.length})'),
              Tab(text: 'Polls & Events (${pollsEvents.length})'),
              Tab(text: 'More (${placesContacts.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMediaTab(context, media),
            _buildDocsTab(context, docs),
            _buildLinksTab(context, links),
            _buildAudioTab(context, audio),
            _buildPollsEventsTab(context, pollsEvents),
            _buildPlacesContactsTab(context, placesContacts),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, IconData icon, String text) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: palette.primaryFixed.withValues(alpha: 0.7),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: palette.primary),
            ),
            const SizedBox(height: 14),
            Text(
              text,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaTab(BuildContext context, List<_SharedEntry> items) {
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.photo_library_outlined,
        'No photos or videos shared yet.',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isVideo = item.message.type == MessageType.video;
        return GestureDetector(
          onTap: () {
            if (!isVideo &&
                item.message.imageAsset != null &&
                item.message.imageAsset!.isNotEmpty) {
              showFullScreenImageViewer(
                context,
                path: item.message.imageAsset!,
                caption: item.message.text,
                subtitle: '${item.threadName} · ${item.message.timeLabel}',
              );
            } else {
              context.push('/chats/${item.threadId}');
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (isVideo)
                  Container(
                    color: Colors.black87,
                    child: const Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  )
                else
                  SmartImage(path: item.message.imageAsset),
                if (isVideo && item.message.videoDurationLabel != null)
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
                        item.message.videoDurationLabel!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDocsTab(BuildContext context, List<_SharedEntry> items) {
    final palette = context.palette;
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.description_outlined,
        'No documents shared yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final doc = item.message.documentInfo;
        return ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.tertiaryFixed,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              doc?.extension ?? 'DOC',
              style: TextStyle(
                color: palette.tertiary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          title: Text(
            doc?.fileName ?? 'Document',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${doc?.sizeLabel ?? ""} · ${item.threadName} · ${item.message.timeLabel}',
          ),
          trailing: IconButton(
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () {
              Clipboard.setData(
                ClipboardData(text: doc?.filePath ?? doc?.fileName ?? ''),
              );
              showAppSnackBar(context, 'File info copied');
            },
          ),
          onTap: () => context.push('/chats/${item.threadId}'),
        );
      },
    );
  }

  Widget _buildLinksTab(BuildContext context, List<_SharedLink> items) {
    final palette = context.palette;
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.link_rounded,
        'No links found in your messages yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: palette.secondaryContainer,
            child: Icon(Icons.link_rounded, color: palette.secondary),
          ),
          title: Text(
            item.url,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text('${item.threadName} · ${item.timeLabel}'),
          trailing: IconButton(
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: item.url));
              showAppSnackBar(context, 'Link copied');
            },
          ),
          onTap: () => context.push('/chats/${item.threadId}'),
        );
      },
    );
  }

  Widget _buildAudioTab(BuildContext context, List<_SharedEntry> items) {
    final palette = context.palette;
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.mic_none_rounded,
        'No voice notes shared yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final secs = item.message.audioDurationSeconds ?? 0;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: palette.primaryFixed,
            child: Icon(Icons.graphic_eq_rounded, color: palette.primary),
          ),
          title: Text(
            'Voice message (${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')})',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text('${item.threadName} · ${item.message.timeLabel}'),
          onTap: () => context.push('/chats/${item.threadId}'),
        );
      },
    );
  }

  Widget _buildPollsEventsTab(BuildContext context, List<_SharedEntry> items) {
    final palette = context.palette;
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.poll_outlined,
        'No polls or events shared yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final isPoll = item.message.type == MessageType.poll;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: isPoll
                ? palette.tertiaryFixed
                : palette.primaryFixed,
            child: Icon(
              isPoll ? Icons.poll_rounded : Icons.event_rounded,
              color: isPoll ? palette.tertiary : palette.primary,
            ),
          ),
          title: Text(
            isPoll
                ? (item.message.pollInfo?.question ?? 'Poll')
                : (item.message.eventInfo?.title ?? 'Event'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            isPoll
                ? '${item.message.pollInfo?.totalVotes ?? 0} vote(s) · ${item.threadName}'
                : '${item.message.eventInfo?.dateLabel ?? ""} · ${item.message.eventInfo?.location ?? ""}',
          ),
          onTap: () => context.push('/chats/${item.threadId}'),
        );
      },
    );
  }

  Widget _buildPlacesContactsTab(
    BuildContext context,
    List<_SharedEntry> items,
  ) {
    final palette = context.palette;
    if (items.isEmpty) {
      return _emptyState(
        context,
        Icons.location_on_outlined,
        'No locations or contact cards shared yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final isLoc = item.message.type == MessageType.location;
        if (isLoc) {
          final loc = item.message.locationInfo;
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: palette.online.withValues(alpha: 0.16),
              child: Icon(Icons.location_on_rounded, color: palette.online),
            ),
            title: Text(
              loc?.placeName ?? 'Location',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('${loc?.address ?? ""} · ${loc?.coordinates ?? ""}'),
            trailing: IconButton(
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(
                    text: '${loc?.placeName ?? ""} (${loc?.coordinates ?? ""})',
                  ),
                );
                showAppSnackBar(context, 'Location copied');
              },
            ),
            onTap: () => context.push('/chats/${item.threadId}'),
          );
        }
        final c = item.message.contactInfo;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: palette.secondaryContainer,
            child: Icon(Icons.person_rounded, color: palette.secondary),
          ),
          title: Text(
            c?.name ?? 'Contact',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text('${c?.phone ?? ""} · ${item.threadName}'),
          onTap: () {
            if (c != null && c.contactId.isNotEmpty) {
              context.push('/contacts/${c.contactId}');
            } else {
              context.push('/chats/${item.threadId}');
            }
          },
        );
      },
    );
  }
}
