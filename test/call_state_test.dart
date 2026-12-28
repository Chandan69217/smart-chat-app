import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat/features/calls/models/call_state.dart';

void main() {
  group('CallState', () {
    test('displays correct status for calling, ringing, reconnecting, and hold', () {
      expect(
        const CallState(phase: CallPhase.outgoingCalling).displayStatus,
        'Calling...',
      );
      expect(
        const CallState(phase: CallPhase.outgoingRinging).displayStatus,
        'Ringing...',
      );
      expect(
        const CallState(
          phase: CallPhase.connected,
          durationSeconds: 75,
        ).displayStatus,
        '01:15',
      );
      expect(
        const CallState(
          phase: CallPhase.connected,
          isReconnecting: true,
        ).displayStatus,
        'Reconnecting...',
      );
      expect(
        const CallState(
          phase: CallPhase.connected,
          isOnHold: true,
        ).displayStatus,
        'On hold',
      );
      expect(
        const CallState(
          phase: CallPhase.connected,
          peerName: 'Rahul',
          remoteOnHold: true,
        ).displayStatus,
        'Rahul put call on hold',
      );
    });

    test('copyWith preserves and updates remoteMuted, audioRoute, and hold', () {
      final base = const CallState(phase: CallPhase.connected);
      final updated = base.copyWith(
        remoteMuted: true,
        isOnHold: true,
        audioRoute: CallAudioRoute.bluetooth,
      );
      expect(updated.remoteMuted, true);
      expect(updated.isOnHold, true);
      expect(updated.audioRoute, CallAudioRoute.bluetooth);
      expect(updated.phase, CallPhase.connected);
    });
  });
}
