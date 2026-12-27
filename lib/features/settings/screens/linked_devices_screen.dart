import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../providers/settings_provider.dart';

/// WhatsApp-style Linked Devices manager.
class LinkedDevicesScreen extends ConsumerWidget {
  const LinkedDevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final devices = ref.watch(appSettingsProvider).linkedDevices;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Linked Devices')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: palette.primaryFixed),
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: palette.primaryFixed,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.devices_rounded,
                    color: palette.primary,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Use Candy on other devices',
                  style: context.textTheme.headlineMedium?.copyWith(
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Link a desktop browser or tablet to keep your chats synced securely.',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                AppButton(
                  label: 'Link a Device (Coming Soon)',
                  leadingIcon: Icons.qr_code_scanner_rounded,
                  onPressed: null,
                ),
                const SizedBox(height: 10),
                Text(
                  'QR device linking requires end-to-end key verification and is coming in a future update.',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text(
              'DEVICE STATUS (${devices.length})',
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
            child: devices.isEmpty
                ? const ListTile(
                    title: Text('No linked devices'),
                    subtitle: Text('Tap Link a Device to connect a session.'),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < devices.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: palette.secondaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              devices[i].platform == 'Web'
                                  ? Icons.language_rounded
                                  : devices[i].platform == 'Tablet'
                                      ? Icons.tablet_mac_rounded
                                      : Icons.laptop_mac_rounded,
                              color: palette.secondary,
                            ),
                          ),
                          title: Text(
                            devices[i].name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(devices[i].lastActive),
                          trailing: TextButton(
                            onPressed: () {
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .removeDevice(devices[i].id);
                              showAppSnackBar(context, 'Device logged out');
                            },
                            child: Text(
                              'Log out',
                              style: TextStyle(
                                color: palette.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
