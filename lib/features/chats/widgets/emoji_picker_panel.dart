import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';

/// 3-tab Emoji, Stickers & GIFs picker wired directly into the chat composer.
class EmojiPickerPanel extends StatefulWidget {
  const EmojiPickerPanel({
    super.key,
    required this.onEmojiSelected,
    required this.onStickerSelected,
    required this.onGifSelected,
    required this.onBackspace,
  });

  final ValueChanged<String> onEmojiSelected;
  final void Function(String emoji, String label) onStickerSelected;
  final void Function(String emoji, String label) onGifSelected;
  final VoidCallback onBackspace;

  @override
  State<EmojiPickerPanel> createState() => _EmojiPickerPanelState();
}

class _EmojiPickerPanelState extends State<EmojiPickerPanel> {
  int _tab = 0;

  static const _emojis = [
    '😀', '😁', '😂', '🤣', '😊', '😍', '🥰', '😘',
    '😎', '🤩', '🥳', '😇', '🤔', '😮', '😢', '😭',
    '❤️', '🩷', '💖', '💜', '💙', '✨', '🔥', '🚀',
    '👍', '👏', '🙌', '🙏', '✌️', '🫶', '🎉', '☕',
  ];

  static const _stickers = [
    ('🥰', 'Love You'),
    ('🎉', 'Party Time'),
    ('🚀', 'Let’s Go!'),
    ('😎', 'Too Cool'),
    ('🫶', 'Big Hug'),
    ('✨', 'Sparkle'),
    ('😂', 'LOL!'),
    ('☕', 'Coffee?'),
  ];

  static const _gifs = [
    ('💃', 'Dance'),
    ('🤯', 'Mind Blown'),
    ('👏', 'Bravo'),
    ('❤️‍🔥', 'On Fire'),
    ('🥳', 'Celebrate'),
    ('👋', 'Say Hi'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      height: 248,
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        border: Border(
          top: BorderSide(
            color: palette.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                for (final item in const [
                  (0, Icons.mood_rounded, 'Emoji'),
                  (1, Icons.sticky_note_2_outlined, 'Stickers'),
                  (2, Icons.gif_box_outlined, 'GIF'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => setState(() => _tab = item.$1),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _tab == item.$1
                              ? palette.primaryFixed
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.$2,
                              size: 18,
                              color: _tab == item.$1
                                  ? palette.primary
                                  : palette.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item.$3,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _tab == item.$1
                                    ? palette.primary
                                    : palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                if (_tab == 0)
                  IconButton(
                    icon: Icon(
                      Icons.backspace_outlined,
                      size: 20,
                      color: palette.onSurfaceVariant,
                    ),
                    onPressed: widget.onBackspace,
                  ),
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              0 => GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: _emojis.length,
                  itemBuilder: (context, index) {
                    final emoji = _emojis[index];
                    return InkWell(
                      onTap: () => widget.onEmojiSelected(emoji),
                      borderRadius: BorderRadius.circular(10),
                      child: Center(
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    );
                  },
                ),
              1 => GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.95,
                  ),
                  itemCount: _stickers.length,
                  itemBuilder: (context, index) {
                    final item = _stickers[index];
                    return InkWell(
                      onTap: () => widget.onStickerSelected(item.$1, item.$2),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: palette.primaryFixed.withValues(alpha: 0.8),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(item.$1, style: const TextStyle(fontSize: 32)),
                            const SizedBox(height: 2),
                            Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              _ => GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.45,
                  ),
                  itemCount: _gifs.length,
                  itemBuilder: (context, index) {
                    final item = _gifs[index];
                    return InkWell(
                      onTap: () => widget.onGifSelected(item.$1, item.$2),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: palette.accentBlendGradient,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(item.$1, style: const TextStyle(fontSize: 28)),
                            Text(
                              'GIF · ${item.$2}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            },
          ),
        ],
      ),
    );
  }
}
