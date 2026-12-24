import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;

import '../../../core/network/socket_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../chats/models/chat_message.dart';
import '../../chats/providers/chats_provider.dart';
import '../models/call_record.dart';
import '../providers/calls_provider.dart';
import '../utils/call_log_codec.dart';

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

  bool get isActive =>
      phase != CallPhase.idle && phase != CallPhase.ended;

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

/// Complete WebRTC Audio & Video Call Manager driven over Socket.IO signaling:
/// ringing, accept/decline, mute, speakerphone, video on/off, flip camera,
/// live media renderers, missed-call timeout, and call history logging.
class CallManager extends Notifier<CallState> {
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _renderersReady = false;
  bool _remoteDescSet = false;

  Timer? _durationTimer;
  Timer? _ringTimer;
  Timer? _timeoutTimer;
  void Function(String route)? onNavigate;

  static const int ongoingNotificationId = 999111;

  /// Shows/updates the ongoing call bar in the OS notification shade while
  /// the call is minimized; clears it when returning to full screen.
  void setMinimized(bool minimized) {
    if (!state.isActive) return;
    state = state.copyWith(isMinimized: minimized);
    if (minimized) {
      _updateOngoingNotification();
    } else {
      NotificationService.instance.cancel(ongoingNotificationId);
    }
  }

  void _updateOngoingNotification() {
    if (!state.isActive || !state.isMinimized) {
      NotificationService.instance.cancel(ongoingNotificationId);
      return;
    }
    final peer = state.peerUserId ?? state.peerId ?? '';
    final route = '/call/$peer?video=${state.isVideo}';
    final label = state.isVideo ? 'Ongoing video call' : 'Ongoing voice call';
    final name = state.peerName.isNotEmpty ? state.peerName : 'Candy User';
    NotificationService.instance.show(
      id: ongoingNotificationId,
      title: label,
      body: '$name · ${state.displayStatus}',
      channelId: NotificationService.callsChannelId,
      payload: route,
      playSound: false,
      vibrate: false,
      isOngoingCall: true,
    );
  }

  static const _rtcConfig = <String, dynamic>{
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
  };

  @override
  CallState build() {
    ref.onDispose(() {
      _cleanupMedia();
      if (_renderersReady) {
        localRenderer.dispose();
        remoteRenderer.dispose();
      }
    });
    return const CallState();
  }

  Future<void> _ensureRenderers() async {
    if (_renderersReady) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersReady = true;
  }

  Future<void> _openLocalMedia(bool isVideo) async {
    await _ensureRenderers();
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': isVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 640},
                'height': {'ideal': 480},
              }
            : false,
      });
      _localStream = stream;
      localRenderer.srcObject = stream;
      state = state.copyWith(localStreamReady: true);
    } catch (_) {
      // Emulator / device without camera or denied permission fallback.
      state = state.copyWith(localStreamReady: false);
    }
  }

  Future<void> _createPeerConnection(String targetUserId, String callId) async {
    await _ensureRenderers();
    final pc = await createPeerConnection(_rtcConfig);
    _remoteDescSet = false;
    _pendingCandidates.clear();

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      ref.read(socketServiceProvider).emit('call:ice', {
        'to': targetUserId,
        'callId': callId,
        'candidate': candidate.toMap(),
      });
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
        state = state.copyWith(
          remoteStreamReady: true,
          remoteVideoEnabled: state.isVideo,
        );
      }
    };

    pc.onConnectionState = (connState) {
      if (connState == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _markConnected();
      } else if (connState ==
              RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          connState ==
              RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        if (state.phase == CallPhase.connected) {
          endCall(reason: 'Connection lost');
        }
      }
    };

    _pc = pc;
  }

  // ------------------------- Outgoing Call -------------------------

  Future<void> startCall({
    required String targetId,
    required String name,
    required String avatarPath,
    required bool isVideo,
  }) async {
    if (state.isActive) return;

    final callId = DateTime.now().microsecondsSinceEpoch.toString();
    state = CallState(
      phase: CallPhase.outgoingCalling,
      callId: callId,
      peerId: targetId,
      peerName: name,
      peerAvatar: avatarPath,
      isVideo: isVideo,
      isIncoming: false,
      speaker: isVideo,
      videoEnabled: isVideo,
      frontCamera: true,
    );

    await _openLocalMedia(isVideo);
    try {
      await Helper.setSpeakerphoneOn(isVideo);
    } catch (_) {}

    ref.read(socketServiceProvider).emit('call:invite', {
      'to': targetId,
      'callId': callId,
      'isVideo': isVideo,
    });

    // Play real audible calling ringtone/pulse immediately for both audio & video calls.
    _startRingAlert(isIncoming: false);
    _startTimeoutTimer(callId, isIncoming: false);
  }

  // ------------------------- Incoming Call -------------------------

  void handleIncomingCall(Map<String, dynamic> data) {
    final callId = data['callId'] as String? ?? '';
    final from = data['from'] as String? ?? '';
    final callerName = data['callerName'] as String? ?? 'Candy User';
    final callerAvatar = data['callerAvatar'] as String? ?? '';
    final isVideo = data['isVideo'] as bool? ?? false;

    if (state.isActive) {
      ref.read(socketServiceProvider).emit('call:busy', {
        'to': from,
        'callId': callId,
      });
      return;
    }

    state = CallState(
      phase: CallPhase.incomingRinging,
      callId: callId,
      peerId: from,
      peerUserId: from,
      peerName: callerName,
      peerAvatar: callerAvatar,
      isVideo: isVideo,
      isIncoming: true,
      speaker: isVideo,
      videoEnabled: isVideo,
      remoteVideoEnabled: isVideo,
      frontCamera: true,
    );

    // Notify caller that our device is actively ringing.
    ref.read(socketServiceProvider).emit('call:ringing', {
      'to': from,
      'callId': callId,
    });

    _startRingAlert(isIncoming: true);
    _startTimeoutTimer(callId, isIncoming: true);

    NotificationService.instance.show(
      id: callId.hashCode & 0x7fffffff,
      title: isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
      body: '$callerName is calling...',
      channelId: NotificationService.callsChannelId,
      payload: '/incoming-call',
      playSound: true,
      vibrate: true,
    );

    onNavigate?.call('/incoming-call');
  }

  Future<void> acceptIncomingCall() async {
    final callId = state.callId;
    final peer = state.peerUserId ?? state.peerId;
    if (callId == null || peer == null) return;

    _stopRingAlert();
    _timeoutTimer?.cancel();
    NotificationService.instance.cancel(callId.hashCode & 0x7fffffff);

    state = state.copyWith(phase: CallPhase.connecting, clearStatus: true);

    await _openLocalMedia(state.isVideo);
    try {
      await Helper.setSpeakerphoneOn(state.isVideo);
    } catch (_) {}

    await _createPeerConnection(peer, callId);

    ref.read(socketServiceProvider).emit('call:accept', {
      'to': peer,
      'callId': callId,
    });

    onNavigate?.call('/call/$peer?video=${state.isVideo}');
  }

  void rejectIncomingCall() {
    final callId = state.callId;
    final peer = state.peerUserId ?? state.peerId;
    if (callId != null && peer != null) {
      ref.read(socketServiceProvider).emit('call:reject', {
        'to': peer,
        'callId': callId,
      });
    }
    _finishCall(
      direction: CallDirection.missed,
      reason: 'Call declined',
    );
  }

  // ------------------------- Signaling Handlers -------------------------

  void handleResolved(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    final targetUserId = data['targetUserId'] as String?;
    if (targetUserId != null && targetUserId.isNotEmpty) {
      state = state.copyWith(peerUserId: targetUserId);
    }
  }

  void handleRinging(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    if (state.phase == CallPhase.outgoingCalling) {
      state = state.copyWith(
        phase: CallPhase.outgoingRinging,
        clearStatus: true,
      );
      _startRingAlert(isIncoming: false);
    }
  }

  Future<void> handleAccepted(Map<String, dynamic> data) async {
    if (data['callId'] != state.callId) return;
    _stopRingAlert();
    _timeoutTimer?.cancel();
    if (state.callId != null) {
      NotificationService.instance.cancel(state.callId.hashCode & 0x7fffffff);
    }

    final peer = state.peerUserId ?? (data['from'] as String?) ?? state.peerId;
    if (peer == null || state.callId == null) return;

    state = state.copyWith(
      peerUserId: peer,
      phase: CallPhase.connecting,
      clearStatus: true,
    );

    await _createPeerConnection(peer, state.callId!);
    final offer = await _pc!.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': state.isVideo,
    });
    await _pc!.setLocalDescription(offer);

    ref.read(socketServiceProvider).emit('call:offer', {
      'to': peer,
      'callId': state.callId,
      'isVideo': state.isVideo,
      'sdp': offer.toMap(),
    });
  }

  Future<void> handleOffer(Map<String, dynamic> data) async {
    final from = data['from'] as String?;
    final callId = (data['callId'] as String?) ?? state.callId;
    final sdpMap = data['sdp'] as Map?;
    if (from == null || callId == null || sdpMap == null) return;

    if (_pc == null) {
      await _createPeerConnection(from, callId);
    }
    final desc = RTCSessionDescription(
      sdpMap['sdp'] as String?,
      sdpMap['type'] as String?,
    );
    await _pc!.setRemoteDescription(desc);
    _remoteDescSet = true;
    await _flushCandidates();

    final answer = await _pc!.createAnswer();
    await _pc!.setLocalDescription(answer);

    ref.read(socketServiceProvider).emit('call:answer', {
      'to': from,
      'callId': callId,
      'sdp': answer.toMap(),
    });
    _markConnected();
  }

  Future<void> handleAnswer(Map<String, dynamic> data) async {
    final sdpMap = data['sdp'] as Map?;
    if (_pc == null || sdpMap == null) return;
    final desc = RTCSessionDescription(
      sdpMap['sdp'] as String?,
      sdpMap['type'] as String?,
    );
    await _pc!.setRemoteDescription(desc);
    _remoteDescSet = true;
    await _flushCandidates();
    _markConnected();
  }

  Future<void> handleIce(Map<String, dynamic> data) async {
    final candMap = data['candidate'] as Map?;
    if (candMap == null) return;
    final candidate = RTCIceCandidate(
      candMap['candidate'] as String?,
      candMap['sdpMid'] as String?,
      (candMap['sdpMLineIndex'] as num?)?.toInt(),
    );
    if (_pc != null && _remoteDescSet) {
      await _pc!.addCandidate(candidate);
    } else {
      _pendingCandidates.add(candidate);
    }
  }

  Future<void> _flushCandidates() async {
    if (_pc == null) return;
    for (final c in _pendingCandidates) {
      await _pc!.addCandidate(c);
    }
    _pendingCandidates.clear();
  }

  void handleRemoteVideoToggle(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    state = state.copyWith(
      remoteVideoEnabled: data['enabled'] as bool? ?? false,
    );
  }

  void handleRejected(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    _finishCall(reason: 'Call declined');
  }

  void handleBusy(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    _finishCall(reason: 'User is busy on another call');
  }

  void handleUnavailable(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    _finishCall(reason: data['reason'] as String? ?? 'User is offline');
  }

  void handleRemoteEnd(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    _finishCall(reason: 'Call ended');
  }

  // ------------------------- In-Call Controls -------------------------

  void toggleMute() {
    final next = !state.muted;
    final audioTracks = _localStream?.getAudioTracks() ?? [];
    for (final t in audioTracks) {
      t.enabled = !next;
    }
    state = state.copyWith(muted: next);
  }

  Future<void> toggleSpeaker() async {
    final next = !state.speaker;
    try {
      await Helper.setSpeakerphoneOn(next);
    } catch (_) {}
    state = state.copyWith(speaker: next);
  }

  Future<void> toggleVideo() async {
    final next = !state.videoEnabled;
    final videoTracks = _localStream?.getVideoTracks() ?? [];
    if (videoTracks.isNotEmpty) {
      for (final t in videoTracks) {
        t.enabled = next;
      }
    } else if (next) {
      // Attempt to enable camera dynamically when upgrading audio -> video.
      try {
        final camStream = await navigator.mediaDevices.getUserMedia({
          'video': {'facingMode': state.frontCamera ? 'user' : 'environment'},
        });
        final vTracks = camStream.getVideoTracks();
        if (vTracks.isNotEmpty) {
          final track = vTracks.first;
          _localStream?.addTrack(track);
          await _pc?.addTrack(track, _localStream!);
          localRenderer.srcObject = _localStream;
          state = state.copyWith(localStreamReady: true);
        }
      } catch (_) {}
    }

    state = state.copyWith(videoEnabled: next);

    final peer = state.peerUserId ?? state.peerId;
    if (peer != null && state.callId != null) {
      ref.read(socketServiceProvider).emit('call:toggle-video', {
        'to': peer,
        'callId': state.callId,
        'enabled': next,
      });
    }
  }

  Future<void> flipCamera() async {
    final videoTracks = _localStream?.getVideoTracks() ?? [];
    if (videoTracks.isEmpty) return;
    try {
      await Helper.switchCamera(videoTracks.first);
      state = state.copyWith(frontCamera: !state.frontCamera);
    } catch (_) {}
  }

  void endCall({String reason = 'Call ended'}) {
    final peer = state.peerUserId ?? state.peerId;
    final callId = state.callId;
    if (peer != null && callId != null) {
      final wasUnanswered =
          !state.isIncoming && state.phase != CallPhase.connected;
      ref.read(socketServiceProvider).emit('call:end', {
        'to': peer,
        'callId': callId,
        'missed': wasUnanswered,
        'isVideo': state.isVideo,
      });
    }
    _finishCall(reason: reason);
  }

  // ------------------------- Internal Lifecycle -------------------------

  void _markConnected() {
    if (state.phase == CallPhase.connected) return;
    _stopRingAlert();
    _timeoutTimer?.cancel();
    if (state.callId != null) {
      NotificationService.instance.cancel(state.callId.hashCode & 0x7fffffff);
    }
    state = state.copyWith(
      phase: CallPhase.connected,
      durationSeconds: 0,
      clearStatus: true,
    );
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.phase == CallPhase.connected) {
        state = state.copyWith(durationSeconds: state.durationSeconds + 1);
        if (state.isMinimized) {
          _updateOngoingNotification();
        }
      }
    });
  }

  void _startRingAlert({bool isIncoming = false}) {
    _ringTimer?.cancel();
    _ringTimer = null;
    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}

    if (isIncoming) {
      // Real looping phone ringtone for incoming audio & video calls.
      try {
        FlutterRingtonePlayer().playRingtone(
          looping: true,
          volume: 1.0,
          asAlarm: false,
        );
      } catch (_) {}
      HapticFeedback.heavyImpact();
      _ringTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (state.phase == CallPhase.incomingRinging) {
          HapticFeedback.heavyImpact();
        } else {
          _stopRingAlert();
        }
      });
      return;
    }

    // Real audible repeating calling tone for outgoing audio & video calls
    // (SystemSound.alert is silent on most Android devices).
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
      if (state.phase == CallPhase.outgoingCalling ||
          state.phase == CallPhase.outgoingRinging) {
        playPulse();
      } else {
        _stopRingAlert();
      }
    });
  }

  void _stopRingAlert() {
    _ringTimer?.cancel();
    _ringTimer = null;
    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}
  }

  void _startTimeoutTimer(String callId, {required bool isIncoming}) {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(const Duration(seconds: 35), () {
      if (state.callId == callId &&
          state.phase != CallPhase.connected &&
          state.phase != CallPhase.connecting) {
        final peer = state.peerUserId ?? state.peerId;
        if (peer != null) {
          ref.read(socketServiceProvider).emit('call:end', {
            'to': peer,
            'callId': callId,
            'missed': !isIncoming,
            'isVideo': state.isVideo,
          });
        }
        _finishCall(
          direction: isIncoming ? CallDirection.missed : CallDirection.outgoing,
          reason: isIncoming ? 'Missed call' : 'No answer',
        );
      }
    });
  }

  void _finishCall({CallDirection? direction, String reason = 'Call ended'}) {
    final wasActive = state.isActive;
    final dur =
        state.phase == CallPhase.connected ? state.formattedDuration : null;
    final peerId = state.peerUserId ?? state.peerId ?? '';
    final peerName = state.peerName.isNotEmpty ? state.peerName : 'Candy User';
    final peerAvatar = state.peerAvatar;
    final isVideo = state.isVideo;
    final defaultDir =
        state.isIncoming ? (dur != null ? CallDirection.incoming : CallDirection.missed) : CallDirection.outgoing;

    _stopRingAlert();
    _timeoutTimer?.cancel();
    _durationTimer?.cancel();
    _durationTimer = null;
    NotificationService.instance.cancel(ongoingNotificationId);

    if (wasActive && peerId.isNotEmpty) {
      final finalDir = direction ?? defaultDir;
      if (state.callId != null) {
        NotificationService.instance.cancel(state.callId.hashCode & 0x7fffffff);
      }
      if (finalDir == CallDirection.missed) {
        NotificationService.instance.show(
          id: ('missed_${state.callId ?? peerId}').hashCode & 0x7fffffff,
          title: isVideo ? 'Missed Video Call' : 'Missed Voice Call',
          body: 'Missed ${isVideo ? "video " : ""}call from $peerName',
          channelId: NotificationService.missedCallsChannelId,
          payload: '/calls',
          playSound: true,
          vibrate: true,
        );
      }
      ref.read(callsProvider.notifier).logCall(
            contactId: peerId,
            contactName: peerName,
            avatarPath: peerAvatar,
            isVideo: isVideo,
            direction: finalDir,
            durationLabel: dur,
          );

      // Also drop a WhatsApp-style call log bubble inside the 1-on-1 chat thread.
      final threads = ref.read(chatsProvider);
      final match = threads.where(
        (t) =>
            !t.isGroup &&
            (t.id == state.peerId ||
                t.id == peerId ||
                t.name.toLowerCase() == peerName.toLowerCase()),
      );
      if (match.isNotEmpty) {
        final threadId = match.first.id;
        final encoded = CallLogCodec.encode(
          isVideo: isVideo,
          direction: finalDir,
          durationLabel: dur,
          statusLabel: reason,
        );
        ref.read(chatsProvider.notifier).sendRichMessage(
              threadId,
              ChatMessage(
                id: 'call_${DateTime.now().microsecondsSinceEpoch}',
                text: encoded,
                timeLabel: formatTimeOfDay(DateTime.now()),
                isOutgoing: !state.isIncoming,
                type: MessageType.text,
                deliveryStatus: MessageDeliveryStatus.delivered,
              ),
            );
      }
    }

    _cleanupMedia();
    state = state.copyWith(phase: CallPhase.ended, statusMessage: reason);

    // Reset back to idle shortly so UI can display the end reason cleanly.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (state.phase == CallPhase.ended) {
        state = const CallState();
      }
    });
  }

  void _cleanupMedia() {
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _localStream = null;
    _pc?.close();
    _pc = null;
    _remoteDescSet = false;
    _pendingCandidates.clear();
    if (_renderersReady) {
      localRenderer.srcObject = null;
      remoteRenderer.srcObject = null;
    }
  }
}

final callManagerProvider = NotifierProvider<CallManager, CallState>(
  CallManager.new,
);
