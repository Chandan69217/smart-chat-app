import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../providers/chats_provider.dart';

/// Send one broadcast message to multiple selected contacts simultaneously.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final Set<String> _selectedIds = {};
  final TextEditingController _messageController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _messageController.text.trim();
    if (text.isEmpty || _selectedIds.isEmpty) return;

    final contacts = ref.read(contactsProvider);
    final threadIds = <String>[];
    for (final id in _selectedIds) {
      final matching = contacts.where((c) => c.id == id);
      if (matching.isNotEmpty) {
        final c = matching.first;
        final t = ref.read(chatsProvider.notifier).ensureThreadForContact(
              id: c.id,
              name: c.name,
              avatarPath: c.avatarPath,
              status: c.status,
            );
        threadIds.add(t.id);
      }
    }
    ref.read(chatsProvider.notifier).broadcastMessage(threadIds, text);
    showAppSnackBar(
      context,
      'Broadcast sent to ${threadIds.length} recipient(s)!',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final contacts = ref.watch(contactsProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('New Broadcast')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text(
              'Select contacts to receive your announcement as an individual chat message.',
              style: context.textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: contacts.length,
              itemBuilder: (context, index) {
                final c = contacts[index];
                final selected = _selectedIds.contains(c.id);
                return CheckboxListTile(
                  value: selected,
                  activeColor: palette.primary,
                  secondary: AppAvatar(
                    assetPath: c.avatarPath,
                    initials: c.name[0],
                    size: 42,
                    status: c.status,
                  ),
                  title: Text(
                    c.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(c.phone),
                  onChanged: (_) => setState(() {
                    if (!selected) {
                      _selectedIds.add(c.id);
                    } else {
                      _selectedIds.remove(c.id);
                    }
                  }),
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              border: Border(
                top: BorderSide(
                  color: palette.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: _messageController,
                  hintText: 'Write broadcast message...',
                  fillColor: palette.surfaceContainerLow,
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Send to ${_selectedIds.length} recipient(s)',
                  trailingIcon: Icons.campaign_rounded,
                  onPressed: _selectedIds.isEmpty ? null : _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
