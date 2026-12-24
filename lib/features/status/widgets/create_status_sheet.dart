import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../authentication/providers/auth_provider.dart';
import '../providers/status_provider.dart';

/// Bottom sheet to publish a Text Status (with gradient swatches) or Photo Status.
Future<void> showCreateStatusSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _CreateStatusSheetBody(),
  );
}

class _CreateStatusSheetBody extends ConsumerStatefulWidget {
  const _CreateStatusSheetBody();

  @override
  ConsumerState<_CreateStatusSheetBody> createState() =>
      _CreateStatusSheetBodyState();
}

class _CreateStatusSheetBodyState
    extends ConsumerState<_CreateStatusSheetBody> {
  final TextEditingController _textController = TextEditingController();
  int _gradientIndex = 0;
  bool _photoMode = false;
  int _photoIndex = 0;

  static const _gradients = [
    [Color(0xFFE040A0), Color(0xFF7C52AA)],
    [Color(0xFF0096CC), Color(0xFF5B63D3)],
    [Color(0xFFFF7A59), Color(0xFFE040A0)],
    [Color(0xFF16A34A), Color(0xFF0096CC)],
  ];

  static const _photos = [
    AppAssets.mediaWorkspace,
    AppAssets.mediaArchitecture,
    AppAssets.mediaPlant,
    AppAssets.uiMockupPreview,
  ];

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _publish() {
    final user = ref.read(currentUserProvider);
    if (_photoMode) {
      ref.read(statusProvider.notifier).addMyStatus(
            myName: user.name,
            myAvatar: user.avatarPath,
            imageAsset: _photos[_photoIndex],
            caption: _textController.text.trim(),
          );
    } else {
      final text = _textController.text.trim();
      if (text.isEmpty) return;
      ref.read(statusProvider.notifier).addMyStatus(
            myName: user.name,
            myAvatar: user.avatarPath,
            text: text,
            backgroundColors: _gradients[_gradientIndex],
          );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                'Post Status Update',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Text')),
                  ButtonSegment(value: true, label: Text('Photo')),
                ],
                selected: {_photoMode},
                onSelectionChanged: (s) =>
                    setState(() => _photoMode = s.first),
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_photoMode) ...[
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final selected = index == _photoIndex;
                  return GestureDetector(
                    onTap: () => setState(() => _photoIndex = index),
                    child: Container(
                      width: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              selected ? palette.primary : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.asset(_photos[index], fit: BoxFit.cover),
                      ),
                    ),
                  );
                },
              ),
            ),
          ] else ...[
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: _gradients[_gradientIndex],
                ),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Text(
                _textController.text.isEmpty
                    ? 'Preview your status...'
                    : _textController.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_gradients.length, (i) {
                final selected = i == _gradientIndex;
                return GestureDetector(
                  onTap: () => setState(() => _gradientIndex = i),
                  child: Container(
                    width: 30,
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: _gradients[i]),
                      border: Border.all(
                        color: selected ? palette.onSurface : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 14),
          AppTextField(
            controller: _textController,
            hintText: _photoMode
                ? 'Add a caption...'
                : 'Type what is on your mind...',
            fillColor: palette.surfaceContainerLow,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Post Status (24h)',
            trailingIcon: Icons.send_rounded,
            onPressed: _publish,
          ),
        ],
      ),
    );
  }
}
