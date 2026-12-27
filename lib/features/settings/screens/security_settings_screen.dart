import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../providers/settings_provider.dart';

class SecuritySettingsScreen extends ConsumerWidget {
  const SecuritySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final s = ref.watch(appSettingsProvider);
    final update = ref.read(appSettingsProvider.notifier).update;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Security')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.secondaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_rounded,
                    color: palette.secondary, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Encrypted in Transit',
                        style: context.textTheme.titleMedium?.copyWith(
                          color: palette.onSecondaryFixed,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your messages, calls, status updates, and media are encrypted in transit over HTTPS/TLS. End-to-end encryption is planned for a future update.',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: palette.onSecondaryFixed
                              .withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.primaryFixed),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Two-step verification'),
                  subtitle: const Text(
                    'Require a 6-digit PIN when registering your number',
                  ),
                  value: s.twoStepVerification,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(twoStepVerification: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('App lock'),
                  subtitle: const Text(
                    'Unlock Candy with biometrics or passcode',
                  ),
                  value: s.appLock,
                  activeTrackColor: palette.primary,
                  onChanged: (v) => update((st) => st.copyWith(appLock: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
