enum CallPhase {
  idle,
  outgoingCalling,
  outgoingRinging,
  incomingRinging,
  connecting,
  connected,
  ended,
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
    this.speaker = false,
    this.videoEnabled = false,
    this.remoteVideoEnabled = false,
    this.frontCamera = true,
    this.durationSeconds = 0,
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
  final bool speaker;
  final bool videoEnabled;
  final bool remoteVideoEnabled;
  final bool frontCamera;
  final int durationSeconds;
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
    bool? speaker,
    bool? videoEnabled,
    bool? remoteVideoEnabled,
    bool? frontCamera,
    int? durationSeconds,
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
      speaker: speaker ?? this.speaker,
      videoEnabled: videoEnabled ?? this.videoEnabled,
      remoteVideoEnabled: remoteVideoEnabled ?? this.remoteVideoEnabled,
      frontCamera: frontCamera ?? this.frontCamera,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
      localStreamReady: localStreamReady ?? this.localStreamReady,
      remoteStreamReady: remoteStreamReady ?? this.remoteStreamReady,
      isMinimized: isMinimized ?? this.isMinimized,
    );
  }
}
