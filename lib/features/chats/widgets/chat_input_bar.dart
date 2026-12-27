import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../models/chat_message.dart';
import 'emoji_picker_panel.dart';

/// Full WhatsApp-style composer with:
/// - Quoted reply preview bar
/// - Attachment button (`+`)
/// - Interactive Emoji picker toggle
/// - Auto-growing message input
/// - Mic button for live Voice Note recording with timer
/// - Send button (active when typing or recording)
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    super.key,
    required this.onSendText,
    required this.onSendVoiceNote,
    required this.onSendSticker,
    required this.onSendGif,
    required this.onAttachTap,
    this.onTypingChanged,
    this.replyTo,
    this.onCancelReply,
    this.editingMessage,
    this.onCancelEdit,
  });

  final ValueChanged<String> onSendText;
  final void Function(int seconds, String? filePath) onSendVoiceNote;
  final void Function(String emoji, String label) onSendSticker;
  final void Function(String emoji, String label) onSendGif;
  final VoidCallback onAttachTap;
  final ValueChanged<bool>? onTypingChanged;
  final ReplyPreview? replyTo;
  final VoidCallback? onCancelReply;
  final ChatMessage? editingMessage;
  final VoidCallback? onCancelEdit;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final AudioRecorder _recorder = AudioRecorder();
  bool _hasText = false;
  bool _showEmoji = false;
  bool _recording = false;
  int _recordSeconds = 0;
  String? _recordingPath;
  Timer? _recordTimer;
  Timer? _typingIdleTimer;
  bool _isTypingEmitted = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final nonEmpty = _controller.text.trim().isNotEmpty;
      if (nonEmpty != _hasText) {
        setState(() => _hasText = nonEmpty);
      }
      if (nonEmpty) {
        if (!_isTypingEmitted) {
          _isTypingEmitted = true;
          widget.onTypingChanged?.call(true);
        }
        _typingIdleTimer?.cancel();
        _typingIdleTimer = Timer(const Duration(milliseconds: 2200), () {
          if (_isTypingEmitted) {
            _isTypingEmitted = false;
            widget.onTypingChanged?.call(false);
          }
        });
      } else if (_isTypingEmitted) {
        _typingIdleTimer?.cancel();
        _isTypingEmitted = false;
        widget.onTypingChanged?.call(false);
      }
    });
    _focusNode.addListener(() {
      if (_focusNode.hasFocus && _showEmoji) {
        setState(() => _showEmoji = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ChatInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editingMessage != null &&
        widget.editingMessage?.id != oldWidget.editingMessage?.id) {
      _controller.text = widget.editingMessage!.text;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
      _focusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _typingIdleTimer?.cancel();
    if (_isTypingEmitted) {
      widget.onTypingChanged?.call(false);
    }
    _recordTimer?.cancel();
    _recorder.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _handleSend() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _typingIdleTimer?.cancel();
    if (_isTypingEmitted) {
      _isTypingEmitted = false;
      widget.onTypingChanged?.call(false);
    }
    widget.onSendText(text);
    _controller.clear();
  }

  Future<void> _startRecording() async {
    final granted = await PermissionService.requestMicrophone(context);
    if (!granted || !mounted) return;

    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm || !mounted) return;

      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: path,
      );

      if (!mounted) {
        await _recorder.cancel();
        return;
      }

      setState(() {
        _recording = true;
        _recordingPath = path;
        _recordSeconds = 0;
        _showEmoji = false;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Could not start microphone recording: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    final oldPath = _recordingPath;
    setState(() {
      _recording = false;
      _recordingPath = null;
      _recordSeconds = 0;
    });
    try {
      await _recorder.cancel();
      if (oldPath != null) {
        final f = File(oldPath);
        if (f.existsSync()) await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _finishRecording() async {
    final secs = _recordSeconds < 1 ? 1 : _recordSeconds;
    _recordTimer?.cancel();
    final fallbackPath = _recordingPath;
    setState(() {
      _recording = false;
      _recordingPath = null;
      _recordSeconds = 0;
    });
    try {
      final path = await _recorder.stop() ?? fallbackPath;
      if (path != null && path.isNotEmpty) {
        widget.onSendVoiceNote(secs, path);
      } else if (mounted) {
        showAppSnackBar(
          context,
          'Recording was empty. Please try again.',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Could not save voice message: $e',
          isError: true,
        );
      }
    }
  }

  void _insertEmoji(String emoji) {
    final text = _controller.text;
    final sel = _controller.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, emoji);
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _backspaceEmoji() {
    final text = _controller.text;
    if (text.isEmpty) return;
    final chars = text.characters;
    _controller.text = chars.take(chars.length - 1).toString();
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final timerMins = _recordSeconds ~/ 60;
    final timerSecs = (_recordSeconds % 60).toString().padLeft(2, '0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassSurface(
          opacity: 0.9,
          color: palette.surfaceContainerLowest,
          border: Border(
            top: BorderSide(
              color: palette.primary.withValues(alpha: 0.14),
              width: 0.8,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              10,
              8,
              10,
              8 + (_showEmoji ? 0 : bottomInset),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.replyTo != null || widget.editingMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.primaryFixed.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                      border: Border(
                        left: BorderSide(color: palette.primary, width: 3.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.editingMessage != null
                                    ? 'Editing message'
                                    : widget.replyTo!.senderName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: palette.primary,
                                ),
                              ),
                              Text(
                                widget.editingMessage?.text ??
                                    widget.replyTo!.snippet,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(4),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.onSurfaceVariant,
                          ),
                          onPressed: widget.editingMessage != null
                              ? widget.onCancelEdit
                              : widget.onCancelReply,
                        ),
                      ],
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_recording) ...[
                      IconButton(
                        onPressed: _cancelRecording,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: palette.error,
                          size: 24,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: palette.errorContainer.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusFull,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.fiber_manual_record_rounded,
                                color: palette.error,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Recording  $timerMins:$timerSecs',
                                style: TextStyle(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      IconButton(
                        onPressed: widget.onAttachTap,
                        icon: Icon(
                          Icons.add_circle_outline_rounded,
                          color: palette.primary,
                          size: 26,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 44,
                            maxHeight: 120,
                          ),
                          padding: const EdgeInsets.only(left: 14, right: 6),
                          decoration: BoxDecoration(
                            color: palette.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusFull,
                            ),
                            border: Border.all(
                              color: palette.primary.withValues(alpha: 0.25),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  focusNode: _focusNode,
                                  minLines: 1,
                                  maxLines: 4,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _handleSend(),
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    color: palette.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    filled: false,
                                    hintText: 'Type a message...',
                                    hintStyle:
                                        context.textTheme.bodyMedium?.copyWith(
                                      color: palette.onSurfaceVariant
                                          .withValues(alpha: 0.6),
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding:
                                        const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  if (!_showEmoji) {
                                    _focusNode.unfocus();
                                  }
                                  setState(() => _showEmoji = !_showEmoji);
                                },
                                constraints: const BoxConstraints(),
                                padding:
                                    const EdgeInsets.only(bottom: 10, left: 4),
                                icon: Icon(
                                  _showEmoji
                                      ? Icons.keyboard_rounded
                                      : Icons.sentiment_satisfied_rounded,
                                  color: palette.primary,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: palette.primaryGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: palette.primaryShadow,
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: IconButton(
                        onPressed: _recording
                            ? _finishRecording
                            : _hasText
                                ? _handleSend
                                : _startRecording,
                        icon: Icon(
                          _recording || _hasText
                              ? Icons.send_rounded
                              : Icons.mic_rounded,
                          color: palette.onPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_showEmoji)
          Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: EmojiPickerPanel(
              onEmojiSelected: _insertEmoji,
              onStickerSelected: widget.onSendSticker,
              onGifSelected: widget.onSendGif,
              onBackspace: _backspaceEmoji,
            ),
          ),
      ],
    );
  }
}
