enum CallPhase {
  idle,
  outgoingCalling,
  outgoingRinging,
  incomingRinging,
  connecting,
  connected,
  ended,
}

enum CallAudioRoute {
  earpiece('Earpiece'),
  speaker('Speaker'),
  bluetooth('Bluetooth'),
  wired('Wired headset');

  const CallAudioRoute(this.label);
  final String label;
}

class CallState {
  const CallState({
    this.phase = CallPhase.idle,
    this.callId,
    this.peerId,
    this.peerUserId,
    this.peerName = '',
    this.peerAvatar = '',
    this.isVideo = false,
    this.isIncoming = false,
    this.muted = false,
    this.remoteMuted = false,
    this.speaker = false,
    this.audioRoute = CallAudioRoute.earpiece,
    this.videoEnabled = false,
    this.remoteVideoEnabled = false,
    this.frontCamera = true,
    this.isOnHold = false,
    this.remoteOnHold = false,
    this.isReconnecting = false,
    this.durationSeconds = 0,
    this.connectedAt,
    this.statusMessage,
    this.localStreamReady = false,
    this.remoteStreamReady = false,
    this.isMinimized = false,
  });

  final CallPhase phase;
  final String? callId;
  final String? peerId;
  final String? peerUserId;
  final String peerName;
  final String peerAvatar;
  final bool isVideo;
  final bool isIncoming;
  final bool muted;
  final bool remoteMuted;
  final bool speaker;
  final CallAudioRoute audioRoute;
  final bool videoEnabled;
  final bool remoteVideoEnabled;
  final bool frontCamera;
  final bool isOnHold;
  final bool remoteOnHold;
  final bool isReconnecting;
  final int durationSeconds;
  final DateTime? connectedAt;
  final String? statusMessage;
  final bool localStreamReady;
  final bool remoteStreamReady;
  final bool isMinimized;

  bool get isActive => phase != CallPhase.idle && phase != CallPhase.ended;

  String get formattedDuration {
    final m = (durationSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (durationSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get displayStatus {
    if (statusMessage != null && statusMessage!.isNotEmpty) {
      return statusMessage!;
    }
    if (isReconnecting && phase == CallPhase.connected) {
      return 'Reconnecting...';
    }
    if (isOnHold && phase == CallPhase.connected) {
      return 'On hold';
    }
    if (remoteOnHold && phase == CallPhase.connected) {
      return '$peerName put call on hold';
    }
    return switch (phase) {
      CallPhase.outgoingCalling => 'Calling...',
      CallPhase.outgoingRinging => 'Ringing...',
      CallPhase.incomingRinging =>
        isVideo ? 'Incoming video call...' : 'Incoming voice call...',
      CallPhase.connecting => 'Connecting...',
      CallPhase.connected => formattedDuration,
      CallPhase.ended => 'Call ended',
      CallPhase.idle => '',
    };
  }

  CallState copyWith({
    CallPhase? phase,
    String? callId,
    String? peerId,
    String? peerUserId,
    String? peerName,
    String? peerAvatar,
    bool? isVideo,
    bool? isIncoming,
    bool? muted,
    bool? remoteMuted,
    bool? speaker,
    CallAudioRoute? audioRoute,
    bool? videoEnabled,
    bool? remoteVideoEnabled,
    bool? frontCamera,
    bool? isOnHold,
    bool? remoteOnHold,
    bool? isReconnecting,
    int? durationSeconds,
    DateTime? connectedAt,
    String? statusMessage,
    bool clearStatus = false,
    bool? localStreamReady,
    bool? remoteStreamReady,
    bool? isMinimized,
  }) {
    return CallState(
      phase: phase ?? this.phase,
      callId: callId ?? this.callId,
      peerId: peerId ?? this.peerId,
      peerUserId: peerUserId ?? this.peerUserId,
      peerName: peerName ?? this.peerName,
      peerAvatar: peerAvatar ?? this.peerAvatar,
      isVideo: isVideo ?? this.isVideo,
      isIncoming: isIncoming ?? this.isIncoming,
      muted: muted ?? this.muted,
      remoteMuted: remoteMuted ?? this.remoteMuted,
      speaker: speaker ?? this.speaker,
      audioRoute: audioRoute ?? this.audioRoute,
      videoEnabled: videoEnabled ?? this.videoEnabled,
      remoteVideoEnabled: remoteVideoEnabled ?? this.remoteVideoEnabled,
      frontCamera: frontCamera ?? this.frontCamera,
      isOnHold: isOnHold ?? this.isOnHold,
      remoteOnHold: remoteOnHold ?? this.remoteOnHold,
      isReconnecting: isReconnecting ?? this.isReconnecting,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      connectedAt: connectedAt ?? this.connectedAt,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
      localStreamReady: localStreamReady ?? this.localStreamReady,
      remoteStreamReady: remoteStreamReady ?? this.remoteStreamReady,
      isMinimized: isMinimized ?? this.isMinimized,
    );
  }
}
