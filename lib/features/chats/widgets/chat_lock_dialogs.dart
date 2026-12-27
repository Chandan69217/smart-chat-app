import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_formatters.dart';
import '../../settings/providers/settings_provider.dart';

/// Prompts the user to verify their chat lock PIN via the backend (scrypt-verified).
/// If no PIN is configured yet, redirects to [promptSetChatLockPin] first.
Future<bool> promptUnlockLockedChats(
  BuildContext context,
  WidgetRef ref,
) async {
  final hasPin = ref.read(appSettingsProvider).hasChatLockPin;
  if (!hasPin) {
    return promptSetChatLockPin(context, ref);
  }
  final pinCtrl = TextEditingController();
  var unlocked = false;
  var checking = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Locked Chats'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter your chat lock PIN to unlock.'),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 8,
              obscureText: true,
              decoration: const InputDecoration(hintText: '••••'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: checking ? null : () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: checking
                ? null
                : () async {
                    final pin = pinCtrl.text.trim();
                    if (pin.length < 4) {
                      showAppSnackBar(
                        context,
                        'Enter at least 4 digits',
                        isError: true,
                      );
                      return;
                    }
                    setDialogState(() => checking = true);
                    final valid = await ref
                        .read(appSettingsProvider.notifier)
                        .verifyChatLockPin(pin);
                    if (!ctx.mounted) return;
                    if (valid) {
                      unlocked = true;
                      Navigator.pop(ctx);
                    } else {
                      setDialogState(() => checking = false);
                      showAppSnackBar(
                        context,
                        'Incorrect PIN',
                        isError: true,
                      );
                    }
                  },
            child: Text(checking ? 'Checking...' : 'Unlock'),
          ),
        ],
      ),
    ),
  );
  return unlocked;
}

/// Prompts the user to create a 4–8 digit chat lock PIN hashed on the server.
Future<bool> promptSetChatLockPin(
  BuildContext context,
  WidgetRef ref,
) async {
  final pinCtrl = TextEditingController();
  var saved = false;
  var saving = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Set Chat Lock PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create a 4–8 digit PIN to protect your locked chats.'),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 8,
              obscureText: true,
              decoration:
                  const InputDecoration(hintText: 'New PIN (4–8 digits)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: saving
                ? null
                : () async {
                    final pin = pinCtrl.text.trim();
                    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
                      showAppSnackBar(
                        context,
                        'PIN must be 4 to 8 digits',
                        isError: true,
                      );
                      return;
                    }
                    setDialogState(() => saving = true);
                    try {
                      await ref
                          .read(appSettingsProvider.notifier)
                          .setChatLockPin(pin);
                      saved = true;
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (_) {
                      if (ctx.mounted) {
                        setDialogState(() => saving = false);
                        showAppSnackBar(
                          context,
                          'Could not save PIN. Check connection and retry.',
                          isError: true,
                        );
                      }
                    }
                  },
            child: Text(saving ? 'Saving...' : 'Save PIN'),
          ),
        ],
      ),
    ),
  );
  return saved;
}
