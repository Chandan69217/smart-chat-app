import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/call_state.dart';

/// Handles audio output routing (earpiece, speaker, Bluetooth, wired headset)
/// separately from WebRTC peer connections and UI state.
class CallAudioService {
  Future<void> setRoute(CallAudioRoute route) async {
    try {
      switch (route) {
        case CallAudioRoute.speaker:
          await Helper.setSpeakerphoneOn(true);
        case CallAudioRoute.earpiece:
          await Helper.setSpeakerphoneOn(false);
        case CallAudioRoute.bluetooth:
        case CallAudioRoute.wired:
          await Helper.setSpeakerphoneOn(false);
          final devices = await navigator.mediaDevices.enumerateDevices();
          final outputs =
              devices.where((d) => d.kind == 'audiooutput').toList();
          final keyword = route == CallAudioRoute.bluetooth
              ? 'bluetooth'
              : 'wired';
          final match = outputs.where(
            (d) => d.label.toLowerCase().contains(keyword),
          );
          if (match.isNotEmpty) {
            await Helper.selectAudioOutput(match.first.deviceId);
          }
      }
    } catch (_) {
      // Gracefully ignore unsupported OS audio-route switches (e.g. emulator).
    }
  }

  Future<void> setSpeakerphone(bool on) =>
      setRoute(on ? CallAudioRoute.speaker : CallAudioRoute.earpiece);
}
