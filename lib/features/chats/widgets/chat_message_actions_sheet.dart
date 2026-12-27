import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../calls/utils/call_log_codec.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../providers/chats_provider.dart';

/// Action sheet shown on long-pressing a message bubble, supporting reactions,
/// reply, copy, star, edit, pin, forward, Delete for Me, and Delete for Everyone.
void showChatMessageActionsSheet({
  required BuildContext context,
  required WidgetRef ref,
  required ChatThread thread,
  required ChatMessage message,
  required ValueChanged<ReplyPreview> onReply,
  required ValueChanged<ChatMessage> onEdit,
}) {
  final palette = context.palette;
  const quickReactions = ['❤️', '😂', '😮', '😢', '🙏', '👍'];

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 14),
          if (!message.isDeleted)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: quickReactions.map((emoji) {
                  return InkWell(
                    onTap: () {
                      ref
                          .read(chatsProvider.notifier)
                          .toggleReaction(thread.id, message.id, emoji);
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(emoji, style: const TextStyle(fontSize: 28)),
                    ),
                  );
                }).toList(),
              ),
            ),
          const Divider(height: 16),
          if (!message.isDeleted)
            ListTile(
              leading: Icon(Icons.reply_rounded, color: palette.primary),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(ctx);
                onReply(
                  ReplyPreview(
                    messageId: message.id,
                    senderName: message.isOutgoing ? 'You' : thread.name,
                    snippet: message.previewSnippet,
                  ),
                );
              },
            ),
          if (message.type == MessageType.text && !message.isDeleted)
            ListTile(
              leading: Icon(Icons.copy_rounded, color: palette.onSurface),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: message.text));
                Navigator.pop(ctx);
                showAppSnackBar(context, 'Message copied');
              },
            ),
          if (!message.isDeleted)
            ListTile(
              leading: Icon(
                message.isStarred
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: palette.away,
              ),
              title: Text(message.isStarred ? 'Unstar' : 'Star message'),
              onTap: () {
                ref
                    .read(chatsProvider.notifier)
                    .toggleStar(thread.id, message.id);
                Navigator.pop(ctx);
              },
            ),
          if (message.isOutgoing &&
              message.type == MessageType.text &&
              !CallLogCodec.isCallLog(message.text) &&
              !message.isDeleted)
            ListTile(
              leading: Icon(Icons.edit_outlined, color: palette.secondary),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(ctx);
                onEdit(message);
              },
            ),
          if (!message.isDeleted)
            ListTile(
              leading: Icon(
                thread.pinnedMessageId == message.id
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                color: palette.secondary,
              ),
              title: Text(
                thread.pinnedMessageId == message.id
                    ? 'Unpin message'
                    : 'Pin in chat',
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).pinMessage(
                      thread.id,
                      thread.pinnedMessageId == message.id ? null : message.id,
                    );
                Navigator.pop(ctx);
              },
            ),
          if (!message.isDeleted)
            ListTile(
              leading: Icon(Icons.forward_rounded, color: palette.tertiary),
              title: const Text('Forward'),
              onTap: () {
                Navigator.pop(ctx);
                _showForwardSheet(context, ref, message);
              },
            ),
          ListTile(
            leading: Icon(Icons.delete_outline_rounded, color: palette.error),
            title: Text(
              'Delete for me',
              style: TextStyle(color: palette.error),
            ),
            onTap: () {
              ref.read(chatsProvider.notifier).deleteMessage(
                    thread.id,
                    message.id,
                    forEveryone: false,
                  );
              Navigator.pop(ctx);
            },
          ),
          if (message.isOutgoing && !message.isDeleted)
            ListTile(
              leading: Icon(Icons.delete_forever_rounded, color: palette.error),
              title: Text(
                'Delete for everyone',
                style: TextStyle(
                  color: palette.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: () {
                ref.read(chatsProvider.notifier).deleteMessage(
                      thread.id,
                      message.id,
                      forEveryone: true,
                    );
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    ),
  );
}

void _showForwardSheet(
  BuildContext context,
  WidgetRef ref,
  ChatMessage original,
) {
  final palette = context.palette;
  final allThreads = ref.read(chatsProvider);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Forward to...',
              style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.onSurface,
                  ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: allThreads.length,
                itemBuilder: (context, index) {
                  final target = allThreads[index];
                  return ListTile(
                    leading: AppAvatar(
                      assetPath: target.avatarPath,
                      initials: target.initials,
                      size: 40,
                    ),
                    title: Text(target.name),
                    onTap: () {
                      ref
                          .read(chatsProvider.notifier)
                          .forwardMessage(target.id, original);
                      Navigator.pop(ctx);
                      showAppSnackBar(context, 'Forwarded to ${target.name}');
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
