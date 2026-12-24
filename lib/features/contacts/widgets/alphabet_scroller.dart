import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';

/// Floating right-edge alphabet quick-jump scroller from Stitch Contacts screen.
class AlphabetScroller extends StatelessWidget {
  const AlphabetScroller({
    super.key,
    required this.activeLetter,
    required this.onLetterSelected,
  });

  final String activeLetter;
  final ValueChanged<String> onLetterSelected;

  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ..._letters.map((letter) {
          final isActive = letter == activeLetter;
          return GestureDetector(
            onTap: () => onLetterSelected(letter),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 20,
              height: 20,
              margin: const EdgeInsets.symmetric(vertical: 1.5),
              decoration: BoxDecoration(
                color: isActive ? palette.primaryFixed : Colors.transparent,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isActive
                      ? palette.primary
                      : palette.onSurfaceVariant.withValues(alpha: 0.78),
                ),
              ),
            ),
          );
        }),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            '...',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: palette.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }
}
