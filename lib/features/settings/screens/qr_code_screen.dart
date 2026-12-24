import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../authentication/providers/auth_provider.dart';

/// Shareable Candy QR Code profile card matching WhatsApp QR Code screen.
class QrCodeScreen extends ConsumerWidget {
  const QrCodeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final user = ref.watch(currentUserProvider);
    final profileLink =
        'https://candy.app/u/${user.name.toLowerCase().replaceAll(' ', '.')}';

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('My QR Code')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 340),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: palette.primaryFixed, width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primaryShadow.withValues(alpha: 0.16),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    AppAvatar(
                      assetPath: user.avatarPath,
                      size: 72,
                      borderColor: palette.primary,
                      borderWidth: 3,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user.name,
                      style: context.textTheme.headlineMedium?.copyWith(
                        color: palette.onSurface,
                      ),
                    ),
                    Text(
                      'Candy Contact',
                      style: context.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 22),
                    // Crisp stylized QR preview matrix
                    Container(
                      width: 196,
                      height: 196,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: palette.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: CustomPaint(
                        painter: _StylizedQrPainter(color: palette.primary),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Your friends can scan this code to add you on Candy instantly.',
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: AppButton(
                  label: 'Copy Profile Link',
                  leadingIcon: Icons.link_rounded,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: profileLink));
                    showAppSnackBar(context, 'Profile link copied!');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StylizedQrPainter extends CustomPainter {
  _StylizedQrPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const grid = 11;
    final cell = size.width / grid;
    final r = Radius.circular(cell * 0.24);

    void drawFinder(int ox, int oy) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(ox * cell, oy * cell, cell * 3, cell * 3),
          r,
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (ox + 0.6) * cell,
            (oy + 0.6) * cell,
            cell * 1.8,
            cell * 1.8,
          ),
          r,
        ),
        Paint()..color = Colors.white,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (ox + 1.0) * cell,
            (oy + 1.0) * cell,
            cell * 1.0,
            cell * 1.0,
          ),
          r,
        ),
        paint,
      );
    }

    drawFinder(0, 0);
    drawFinder(8, 0);
    drawFinder(0, 8);

    const pattern = [
      (4, 0), (6, 0), (4, 1), (5, 2), (6, 2),
      (0, 4), (2, 4), (4, 4), (5, 4), (7, 4), (9, 4), (10, 4),
      (1, 5), (3, 5), (5, 5), (6, 5), (8, 5),
      (0, 6), (2, 6), (4, 6), (6, 6), (8, 6), (10, 6),
      (4, 7), (5, 7), (7, 7), (9, 7),
      (4, 8), (6, 8), (8, 8), (10, 8),
      (5, 9), (7, 9), (9, 9),
      (4, 10), (6, 10), (8, 10), (10, 10),
    ];
    for (final p in pattern) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            p.$1 * cell + 1,
            p.$2 * cell + 1,
            cell - 2,
            cell - 2,
          ),
          r,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StylizedQrPainter oldDelegate) =>
      oldDelegate.color != color;
}
