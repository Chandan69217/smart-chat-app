import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/smart_image.dart';
import '../../chats/models/chat_message.dart';
import '../../chats/providers/chats_provider.dart';
import '../providers/settings_provider.dart';

class StorageSettingsScreen extends ConsumerWidget {
  const StorageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final s = ref.watch(appSettingsProvider);
    final update = ref.read(appSettingsProvider.notifier).update;
    final threads = ref.watch(chatsProvider);

    var photos = 0;
    var videos = 0;
    var docs = 0;
    var audio = 0;
    var totalLocalBytes = 0;

    for (final t in threads) {
      for (final m in t.messages) {
        if (m.isDeleted) continue;
        switch (m.type) {
          case MessageType.image:
            photos++;
            if (!kIsWeb &&
                m.imageAsset != null &&
                !m.imageAsset!.startsWith('assets/') &&
                !m.imageAsset!.startsWith('http')) {
              try {
                final f = File(m.imageAsset!);
                if (f.existsSync()) totalLocalBytes += f.lengthSync();
              } catch (_) {}
            }
          case MessageType.video:
            videos++;
            if (!kIsWeb &&
                m.imageAsset != null &&
                !m.imageAsset!.startsWith('http')) {
              try {
                final f = File(m.imageAsset!);
                if (f.existsSync()) totalLocalBytes += f.lengthSync();
              } catch (_) {}
            }
          case MessageType.document:
            docs++;
            final fp = m.documentInfo?.filePath;
            if (!kIsWeb && fp != null && fp.isNotEmpty) {
              try {
                final f = File(fp);
                if (f.existsSync()) totalLocalBytes += f.lengthSync();
              } catch (_) {}
            }
          case MessageType.audio:
            audio++;
          default:
            break;
        }
      }
    }

    final usedMb = (totalLocalBytes / (1024 * 1024)) + s.cacheSizeMb;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Storage & Data')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.primaryFixed),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  totalLocalBytes > 0
                      ? '${formatFileSize(totalLocalBytes)} shared media'
                      : '${usedMb.toStringAsFixed(1)} MB used',
                  style: context.textTheme.headlineLarge?.copyWith(
                    color: palette.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$photos photos · $videos videos · $docs docs · $audio voice notes',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (usedMb / 100).clamp(0, 1),
                    minHeight: 10,
                    backgroundColor: palette.surfaceContainerHigh,
                    valueColor: AlwaysStoppedAnimation(palette.primary),
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'Browse Shared Content',
                  trailingIcon: Icons.perm_media_outlined,
                  height: 46,
                  onPressed: () => context.push('/shared-content'),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: s.cacheSizeMb == 0
                        ? null
                        : () {
                            ref.read(appSettingsProvider.notifier).clearCache();
                            showAppSnackBar(context, 'Cache cleared!');
                          },
                    child: const Text('Clear Cached Previews'),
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
                  title: const Text('Auto-download on Wi-Fi'),
                  value: s.autoDownloadWifi,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(autoDownloadWifi: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Auto-download on mobile data'),
                  value: s.autoDownloadCellular,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(autoDownloadCellular: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
