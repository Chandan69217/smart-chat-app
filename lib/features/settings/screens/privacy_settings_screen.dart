import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/disappearing_timers.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../providers/settings_provider.dart';

class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  Future<void> _pickVisibility(
    BuildContext context,
    String title,
    PrivacyVisibility current,
    ValueChanged<PrivacyVisibility> onPicked,
  ) {
    final palette = context.palette;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            ...PrivacyVisibility.values.map(
              (option) => ListTile(
                title: Text(option.label),
                trailing: option == current
                    ? Icon(Icons.check_circle_rounded, color: palette.primary)
                    : null,
                onTap: () {
                  onPicked(option);
                  Navigator.pop(ctx);
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final blockedIds = ref.watch(blockedContactsProvider);
    final contacts = ref.watch(contactsProvider);
    final blockedContacts =
        contacts.where((c) => blockedIds.contains(c.id)).toList();

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionCard(
            title: 'WHO CAN SEE MY INFO',
            children: [
              ListTile(
                title: const Text('Last seen and online'),
                subtitle: Text(settings.lastSeen.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _pickVisibility(
                  context,
                  'Last seen and online',
                  settings.lastSeen,
                  (v) => ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(lastSeen: v)),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Profile photo'),
                subtitle: Text(settings.profilePhoto.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _pickVisibility(
                  context,
                  'Profile photo',
                  settings.profilePhoto,
                  (v) => ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(profilePhoto: v)),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('About'),
                subtitle: Text(settings.about.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _pickVisibility(
                  context,
                  'About',
                  settings.about,
                  (v) => ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(about: v)),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                title: const Text('Read receipts'),
                subtitle: const Text(
                  'If turned off, you won’t send or receive read receipts',
                ),
                value: settings.readReceipts,
                activeTrackColor: palette.primary,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .update((s) => s.copyWith(readReceipts: v)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionCard(
            title: 'DISAPPEARING MESSAGES',
            children: [
              ListTile(
                title: const Text('Default message timer'),
                subtitle: Text(
                  disappearingTimerLabel(settings.disappearingMessages),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  final idx = kDisappearingTimerValues.indexOf(
                    settings.disappearingMessages,
                  );
                  final next = kDisappearingTimerValues[
                      (idx + 1) % kDisappearingTimerValues.length];
                  ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(disappearingMessages: next));
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionCard(
            title: 'BLOCKED CONTACTS (${blockedContacts.length})',
            children: blockedContacts.isEmpty
                ? const [
                    ListTile(
                      title: Text('No blocked contacts'),
                      subtitle: Text('Contacts you block will appear here.'),
                    ),
                  ]
                : blockedContacts
                    .map(
                      (c) => ListTile(
                        leading: AppAvatar(
                          assetPath: c.avatarPath,
                          initials: c.name[0],
                          size: 40,
                        ),
                        title: Text(c.name),
                        subtitle: Text(c.phone),
                        trailing: TextButton(
                          onPressed: () => ref
                              .read(blockedContactsProvider.notifier)
                              .unblock(c.id),
                          child: Text(
                            'Unblock',
                            style: TextStyle(
                              color: palette.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title,
            style: context.textTheme.labelSmall?.copyWith(
              color: palette.primary,
              letterSpacing: 1,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.primaryFixed),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(children: children),
          ),
        ),
      ],
    );
  }
}
