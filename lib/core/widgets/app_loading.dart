import 'package:flutter/material.dart';

import '../extensions/context_extensions.dart';

/// Candy-styled loading indicator.
class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.message, this.size = 32});

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: palette.primary,
              backgroundColor: palette.primaryFixed.withValues(alpha: 0.5),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              style: context.textTheme.bodySmall?.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
