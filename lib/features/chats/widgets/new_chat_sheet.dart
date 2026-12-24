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

/// Bottom sheet to start a new 1-on-1 chat or create a named Group chat.
Future<void> showNewChatSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _NewChatSheetBody(),
  );
}

class _NewChatSheetBody extends ConsumerStatefulWidget {
  const _NewChatSheetBody();

  @override
  ConsumerState<_NewChatSheetBody> createState() => _NewChatSheetBodyState();
}

class _NewChatSheetBodyState extends ConsumerState<_NewChatSheetBody> {
  bool _groupMode = false;
  final TextEditingController _groupNameController = TextEditingController();
  final Set<String> _selectedMembers = {};

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final contacts = ref.watch(contactsProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    _groupMode ? 'New Group' : 'New Chat',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _groupMode = !_groupMode;
                      _selectedMembers.clear();
                    }),
                    icon: Icon(
                      _groupMode
                          ? Icons.person_outline_rounded
                          : Icons.group_add_rounded,
                      size: 18,
                      color: palette.primary,
                    ),
                    label: Text(
                      _groupMode ? '1-on-1' : 'New Group',
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (_groupMode) ...[
                const SizedBox(height: 10),
                AppTextField(
                  controller: _groupNameController,
                  hintText: 'Group name (e.g., Weekend Crew)',
                  fillColor: palette.surfaceContainerLow,
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: contacts.length,
                  itemBuilder: (context, index) {
                    final contact = contacts[index];
                    final selected = _selectedMembers.contains(contact.name);
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      leading: AppAvatar(
                        assetPath: contact.avatarPath,
                        initials: contact.name[0],
                        size: 44,
                        status: contact.status,
                      ),
                      title: Text(
                        contact.name,
                        style: TextStyle(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        contact.about,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      trailing: !contact.isRegistered
                          ? FilledButton.tonal(
                              onPressed: () async {
                                await ref
                                    .read(contactsProvider.notifier)
                                    .inviteContact(contact.phone);
                                if (context.mounted) {
                                  showAppSnackBar(
                                    context,
                                    'Invite SMS sent to ${contact.name} (dummy SMS)',
                                  );
                                }
                              },
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: palette.secondaryContainer,
                                foregroundColor: palette.secondary,
                              ),
                              child: const Text('Invite'),
                            )
                          : _groupMode
                              ? Checkbox(
                                  value: selected,
                                  activeColor: palette.primary,
                                  onChanged: (_) => setState(() {
                                    if (!selected) {
                                      _selectedMembers.add(contact.name);
                                    } else {
                                      _selectedMembers.remove(contact.name);
                                    }
                                  }),
                                )
                              : Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: palette.primary,
                                  size: 20,
                                ),
                      onTap: () {
                        if (!contact.isRegistered) {
                          ref
                              .read(contactsProvider.notifier)
                              .inviteContact(contact.phone);
                          showAppSnackBar(
                            context,
                            '${contact.name} is not on Candy yet — invite sent!',
                          );
                          return;
                        }
                        if (_groupMode) {
                          setState(() {
                            if (!selected) {
                              _selectedMembers.add(contact.name);
                            } else {
                              _selectedMembers.remove(contact.name);
                            }
                          });
                        } else {
                          final thread = ref
                              .read(chatsProvider.notifier)
                              .ensureThreadForContact(
                                id: contact.id,
                                name: contact.name,
                                avatarPath: contact.avatarPath,
                                status: contact.status,
                              );
                          Navigator.pop(context);
                          context.push('/chats/${thread.id}');
                        }
                      },
                    );
                  },
                ),
              ),
              if (_groupMode) ...[
                const SizedBox(height: 10),
                AppButton(
                  label: 'Create Group (${_selectedMembers.length})',
                  onPressed: _selectedMembers.isEmpty
                      ? null
                      : () {
                          final group =
                              ref.read(chatsProvider.notifier).createGroup(
                                    name: _groupNameController.text,
                                    members: _selectedMembers.toList(),
                                  );
                          Navigator.pop(context);
                          context.push('/chats/${group.id}');
                        },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
