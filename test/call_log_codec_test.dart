import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat/features/calls/models/call_record.dart';
import 'package:smart_chat/features/calls/utils/call_log_codec.dart';

void main() {
  group('CallLogEntry.forViewer', () {
    test('answered call shows Outgoing for caller and Incoming for receiver', () {
      final raw = CallLogCodec.encode(
        isVideo: true,
        direction: CallDirection.outgoing,
        durationLabel: '02:14',
      );
      final parsed = CallLogCodec.tryDecode(raw)!;

      final callerView = parsed.forViewer(isOutgoing: true);
      expect(callerView.direction, CallDirection.outgoing);
      expect(callerView.title, 'Outgoing video call');
      expect(callerView.subtitle, '02:14');

      final receiverView = parsed.forViewer(isOutgoing: false);
      expect(receiverView.direction, CallDirection.incoming);
      expect(receiverView.title, 'Incoming video call');
      expect(receiverView.subtitle, '02:14');
    });

    test('missed call shows Outgoing for caller and Missed for receiver', () {
      final raw = CallLogCodec.encode(
        isVideo: false,
        direction: CallDirection.missed,
        statusLabel: 'No answer',
      );
      final parsed = CallLogCodec.tryDecode(raw)!;

      final callerView = parsed.forViewer(isOutgoing: true);
      expect(callerView.direction, CallDirection.outgoing);
      expect(callerView.title, 'Outgoing voice call');
      expect(callerView.subtitle, 'No answer');

      final receiverView = parsed.forViewer(isOutgoing: false);
      expect(receiverView.direction, CallDirection.missed);
      expect(receiverView.title, 'Missed voice call');
      expect(receiverView.isMissed, true);
    });
  });
}
