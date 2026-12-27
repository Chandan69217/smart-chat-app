import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/network/upload_service.dart';
import '../../../../core/utils/app_formatters.dart';

/// Playable voice note bubble supporting local recordings, public URLs, and
/// authenticated `/api/uploads/:id` audio files (downloaded into local cache).
class VoiceNotePlayer extends ConsumerStatefulWidget {
  const VoiceNotePlayer({
    super.key,
    required this.durationSeconds,
    required this.isOutgoing,
    this.audioPath,
  });

  final int durationSeconds;
  final bool isOutgoing;
  final String? audioPath;

  @override
  ConsumerState<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends ConsumerState<VoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  bool _playing = false;
  bool _loading = false;
  double _progress = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static const _bars = [
    0.35, 0.7, 0.5, 0.9, 0.6, 0.4, 0.85, 0.95, 0.55, 0.75, 0.45, 0.8,
    0.65, 0.35, 0.7, 0.9, 0.5, 0.4,
  ];

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.durationSeconds);
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() => _playing = s == PlayerState.playing);
      if (s == PlayerState.completed) {
        setState(() {
          _progress = 0;
          _position = Duration.zero;
        });
      }
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (!mounted || d.inMilliseconds <= 0) return;
      setState(() => _duration = d);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (!mounted) return;
      final totalMs = _duration.inMilliseconds;
      setState(() {
        _position = p;
        _progress = totalMs > 0 ? (p.inMilliseconds / totalMs).clamp(0, 1) : 0;
      });
    });
  }

  Future<void> _toggle() async {
    final path = widget.audioPath?.trim() ?? '';
    if (path.isEmpty) {
      showAppSnackBar(
        context,
        'Audio file is unavailable for this voice note.',
        isError: true,
      );
      return;
    }

    try {
      if (_playing) {
        await _player.pause();
        return;
      }

      final uploader = ref.read(uploadServiceProvider);
      if (uploader.isProtectedUploadUrl(path)) {
        setState(() => _loading = true);
        final cached = await uploader.downloadToCache(path);
        if (!mounted) return;
        setState(() => _loading = false);
        if (cached == null) {
          showAppSnackBar(
            context,
            'Could not download voice note.',
            isError: true,
          );
          return;
        }
        await _player.play(DeviceFileSource(cached.path));
      } else if (path.startsWith('http://') || path.startsWith('https://')) {
        await _player.play(UrlSource(path));
      } else if (!kIsWeb && File(path).existsSync()) {
        await _player.play(DeviceFileSource(path));
      } else {
        if (mounted) {
          showAppSnackBar(
            context,
            'Voice recording file not found on this device.',
            isError: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppSnackBar(
          context,
          'Could not play voice note: $e',
          isError: true,
        );
      }
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = widget.isOutgoing ? palette.onOutgoingBubble : palette.primary;
    final muted = fg.withValues(alpha: 0.35);
    final shownSecs = _playing ? _position.inSeconds : widget.durationSeconds;
    final mins = shownSecs ~/ 60;
    final secs = (shownSecs % 60).toString().padLeft(2, '0');

    return SizedBox(
      width: 210,
      child: Row(
        children: [
          InkWell(
            onTap: _loading ? null : _toggle,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.all(9),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    )
                  : Icon(
                      _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: fg,
                      size: 22,
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 24,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(_bars.length, (i) {
                      final active = i / _bars.length <= _progress;
                      return Container(
                        width: 3,
                        height: 6 + (_bars[i] * 16),
                        decoration: BoxDecoration(
                          color: active ? fg : muted,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$mins:$secs',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
