import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

/// Handles audible ringtone & calling-pulse playback plus haptic feedback for
/// incoming and outgoing audio/video calls.
class CallRingtoneService {
  Timer? _ringTimer;

  void start({
    required bool isIncoming,
    required bool Function() shouldContinue,
  }) {
    stop();

    if (isIncoming) {
      try {
        FlutterRingtonePlayer().playRingtone(
          looping: true,
          volume: 1.0,
          asAlarm: false,
        );
      } catch (_) {}
      HapticFeedback.heavyImpact();
      _ringTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (shouldContinue()) {
          HapticFeedback.heavyImpact();
        } else {
          stop();
        }
      });
      return;
    }

    void playPulse() {
      try {
        FlutterRingtonePlayer().play(
          android: AndroidSounds.notification,
          ios: IosSounds.bell,
          looping: false,
          volume: 0.75,
          asAlarm: false,
        );
      } catch (_) {}
      HapticFeedback.lightImpact();
    }

    playPulse();
    _ringTimer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (shouldContinue()) {
        playPulse();
      } else {
        stop();
      }
    });
  }

  void stop() {
    _ringTimer?.cancel();
    _ringTimer = null;
    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}
  }
}
