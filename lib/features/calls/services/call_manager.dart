import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../chats/models/chat_message.dart';
import '../../chats/providers/chats_provider.dart';
import '../models/call_record.dart';
import '../models/call_state.dart';
import '../providers/calls_provider.dart';
import '../utils/call_log_codec.dart';
import 'call_audio_service.dart';
import 'call_ringtone_service.dart';
import 'webrtc_service.dart';

export '../models/call_state.dart';

/// Centralized CallController orchestrating:
/// - [WebRtcService] (media tracks, STUN/TURN, ICE restart recovery)
/// - [CallAudioService] (earpiece, speaker, Bluetooth, wired headset)
/// - [CallRingtoneService] (ringtone & calling tone playback)
/// - Socket.IO signaling (atomic accept/reject/end, media-state, hold/resume,
///   multi-device dismissal) and OS notifications.
class CallManager extends Notifier<CallState> {
  final WebRtcService _webrtc = WebRtcService();
  final CallAudioService _audio = CallAudioService();
  final CallRingtoneService _ringtone = CallRingtoneService();

  RTCVideoRenderer get localRenderer => _webrtc.localRenderer;
  RTCVideoRenderer get remoteRenderer => _webrtc.remoteRenderer;

  Timer? _durationTimer;
  Timer? _timeoutTimer;
  Timer? _reconnectTimer;
  void Function(String route)? onNavigate;

  static const int ongoingNotificationId = 999111;

  @override
  CallState build() {
    ref.onDispose(() {
      _cancelTimers();
      _ringtone.stop();
      _webrtc.dispose();
    });
    return const CallState();
  }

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

  Future<void> _attachPeerConnection(String targetUserId, String callId) async {
    if (ref.read(authTokenProvider) != null) {
      await _webrtc.refreshIceServers(ref.read(apiClientProvider));
    }
    await _webrtc.initPeerConnection(
      onIceCandidate: (candidate) {
        ref.read(socketServiceProvider).emit('call:ice', {
          'to': targetUserId,
          'callId': callId,
          'candidate': candidate.toMap(),
        });
      },
      onRemoteStream: (_) {
        state = state.copyWith(
          remoteStreamReady: true,
          remoteVideoEnabled: state.isVideo,
        );
      },
      onConnectionState: (connState) {
        if (connState ==
            RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          if (state.isReconnecting) {
            state = state.copyWith(isReconnecting: false);
          }
          _markConnected();
        } else if (connState ==
                RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
            connState == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          if (state.phase == CallPhase.connected) {
            _attemptIceRecovery(targetUserId, callId);
          }
        }
      },
    );
  }

  /// Attempts ICE restart renegotiation before hanging up when Wi-Fi/mobile
  /// data switches mid-call.
  Future<void> _attemptIceRecovery(String peer, String callId) async {
    if (state.isReconnecting) return;
    state = state.copyWith(isReconnecting: true);
    try {
      final offer = await _webrtc.createOffer(
        isVideo: state.isVideo,
        iceRestart: true,
      );
      if (offer != null) {
        ref.read(socketServiceProvider).emit('call:offer', {
          'to': peer,
          'callId': callId,
          'isVideo': state.isVideo,
          'sdp': offer.toMap(),
        });
      }
    } catch (_) {}
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 12), () {
      if (state.isReconnecting && state.phase == CallPhase.connected) {
        endCall(reason: 'Connection lost');
      }
    });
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
    final route = isVideo ? CallAudioRoute.speaker : CallAudioRoute.earpiece;
    state = CallState(
      phase: CallPhase.outgoingCalling,
      callId: callId,
      peerId: targetId,
      peerName: name,
      peerAvatar: avatarPath,
      isVideo: isVideo,
      isIncoming: false,
      speaker: isVideo,
      audioRoute: route,
      videoEnabled: isVideo,
      frontCamera: true,
    );

    final ready = await _webrtc.openLocalMedia(isVideo: isVideo);
    state = state.copyWith(localStreamReady: ready);
    await _audio.setRoute(route);

    final socket = ref.read(socketServiceProvider);
    final connected = await socket.ensureConnected();
    if (!connected) {
      final detail = socket.lastConnectError;
      _finishCall(
        reason: detail != null && detail.contains('token')
            ? 'Session expired. Please sign in again.'
            : 'Unable to reach call server. Check your internet connection.',
      );
      return;
    }

    socket.emit('call:invite', {
      'to': targetId,
      'callId': callId,
      'isVideo': isVideo,
    });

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

    final route = isVideo ? CallAudioRoute.speaker : CallAudioRoute.earpiece;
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
      audioRoute: route,
      videoEnabled: isVideo,
      remoteVideoEnabled: isVideo,
      frontCamera: true,
    );

    ref.read(socketServiceProvider).emit('call:ringing', {
      'to': from,
      'callId': callId,
    });

    _startRingAlert(isIncoming: true);
    _startTimeoutTimer(callId, isIncoming: true);

    NotificationService.instance.showIncomingCallFullScreen(
      id: callId.hashCode & 0x7fffffff,
      callerName: callerName,
      isVideo: isVideo,
      payload: '/incoming-call',
    );

    onNavigate?.call('/incoming-call');
  }

  Future<void> acceptIncomingCall() async {
    final callId = state.callId;
    final peer = state.peerUserId ?? state.peerId;
    if (callId == null || peer == null) return;

    _ringtone.stop();
    _timeoutTimer?.cancel();
    NotificationService.instance.cancel(callId.hashCode & 0x7fffffff);

    state = state.copyWith(phase: CallPhase.connecting, clearStatus: true);
    onNavigate?.call('/call/$peer?video=${state.isVideo}');

    final socket = ref.read(socketServiceProvider);
    final connected = await socket.ensureConnected();
    if (!connected) {
      final detail = socket.lastConnectError;
      _finishCall(
        reason: detail != null && detail.contains('token')
            ? 'Session expired. Please sign in again.'
            : 'Unable to reach call server. Check your internet connection.',
      );
      return;
    }

    final ready = await _webrtc.openLocalMedia(isVideo: state.isVideo);
    state = state.copyWith(localStreamReady: ready);
    await _audio.setRoute(state.audioRoute);
    await _attachPeerConnection(peer, callId);

    socket.emit('call:accept', {
      'to': peer,
      'callId': callId,
    });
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
    _finishCall(direction: CallDirection.missed, reason: 'Call declined');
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
    _ringtone.stop();
    _timeoutTimer?.cancel();
    if (state.callId != null) {
      NotificationService.instance.cancel(state.callId.hashCode & 0x7fffffff);
    }

    final peer = state.peerUserId ?? (data['from'] as String?) ?? state.peerId;
    if (peer == null || state.callId == null) return;

    final acceptedAtRaw = data['acceptedAt'] as String?;
    final acceptedAt =
        acceptedAtRaw != null ? DateTime.tryParse(acceptedAtRaw) : null;

    state = state.copyWith(
      peerUserId: peer,
      phase: CallPhase.connecting,
      connectedAt: acceptedAt,
      clearStatus: true,
    );

    await _attachPeerConnection(peer, state.callId!);
    final offer = await _webrtc.createOffer(isVideo: state.isVideo);
    if (offer == null) return;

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

    if (!_webrtc.hasPeerConnection) {
      await _attachPeerConnection(from, callId);
    }
    final answer = await _webrtc.handleRemoteOffer(sdpMap);
    if (answer == null) return;

    ref.read(socketServiceProvider).emit('call:answer', {
      'to': from,
      'callId': callId,
      'sdp': answer.toMap(),
    });
    _markConnected();
  }

  Future<void> handleAnswer(Map<String, dynamic> data) async {
    final sdpMap = data['sdp'] as Map?;
    if (!_webrtc.hasPeerConnection || sdpMap == null) return;
    await _webrtc.handleRemoteAnswer(sdpMap);
    _markConnected();
  }

  Future<void> handleIce(Map<String, dynamic> data) async {
    final candMap = data['candidate'] as Map?;
    if (candMap == null) return;
    await _webrtc.addIceCandidate(candMap);
  }

  void handleRemoteVideoToggle(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    state = state.copyWith(
      remoteVideoEnabled: data['enabled'] as bool? ?? false,
    );
  }

  void handleRemoteMediaState(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    state = state.copyWith(
      remoteMuted: data.containsKey('audioMuted')
          ? (data['audioMuted'] as bool? ?? false)
          : null,
      remoteVideoEnabled: data.containsKey('videoEnabled')
          ? (data['videoEnabled'] as bool? ?? false)
          : null,
    );
  }

  void handleRemoteHold(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    state = state.copyWith(remoteOnHold: data['isOnHold'] as bool? ?? false);
  }

  void handleDismiss(Map<String, dynamic> data) {
    if (data['callId'] != state.callId) return;
    _finishCall(reason: 'Handled on another device');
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
    _webrtc.setAudioEnabled(!next && !state.isOnHold);
    state = state.copyWith(muted: next);
    _emitMediaState(audioMuted: next);
  }

  void toggleHold() {
    final next = !state.isOnHold;
    _webrtc.setAudioEnabled(!next && !state.muted);
    state = state.copyWith(isOnHold: next);
    final callId = state.callId;
    if (callId != null) {
      ref.read(socketServiceProvider).emit(
        next ? 'call:hold' : 'call:resume',
        {'callId': callId, 'isOnHold': next},
      );
    }
  }

  Future<void> setAudioRoute(CallAudioRoute route) async {
    await _audio.setRoute(route);
    state = state.copyWith(
      audioRoute: route,
      speaker: route == CallAudioRoute.speaker,
    );
  }

  Future<void> toggleSpeaker() => setAudioRoute(
        state.speaker ? CallAudioRoute.earpiece : CallAudioRoute.speaker,
      );

  Future<void> toggleVideo() async {
    final next = !state.videoEnabled;
    final ok = await _webrtc.setVideoEnabled(
      next,
      frontCamera: state.frontCamera,
    );
    if (next && ok) {
      state = state.copyWith(localStreamReady: true);
    }
    state = state.copyWith(videoEnabled: next);
    _emitMediaState(videoEnabled: next);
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
    final switched = await _webrtc.switchCamera();
    if (switched) {
      state = state.copyWith(frontCamera: !state.frontCamera);
    }
  }

  void _emitMediaState({bool? audioMuted, bool? videoEnabled}) {
    final callId = state.callId;
    if (callId == null) return;
    ref.read(socketServiceProvider).emit('call:media-state', {
      'callId': callId,
      'audioMuted': ?audioMuted,
      'videoEnabled': ?videoEnabled,
    });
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
    _ringtone.stop();
    _timeoutTimer?.cancel();
    if (state.callId != null) {
      NotificationService.instance.cancel(state.callId.hashCode & 0x7fffffff);
    }
    final startTs = state.connectedAt ?? DateTime.now();
    state = state.copyWith(
      phase: CallPhase.connected,
      connectedAt: startTs,
      durationSeconds: DateTime.now().difference(startTs).inSeconds.clamp(0, 86400),
      isReconnecting: false,
      clearStatus: true,
    );
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.phase == CallPhase.connected && state.connectedAt != null) {
        final secs = DateTime.now()
            .difference(state.connectedAt!)
            .inSeconds
            .clamp(0, 86400);
        state = state.copyWith(durationSeconds: secs);
        if (state.isMinimized) {
          _updateOngoingNotification();
        }
      }
    });
  }

  void _startRingAlert({bool isIncoming = false}) {
    _ringtone.start(
      isIncoming: isIncoming,
      shouldContinue: () => isIncoming
          ? state.phase == CallPhase.incomingRinging
          : (state.phase == CallPhase.outgoingCalling ||
              state.phase == CallPhase.outgoingRinging),
    );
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

  void _cancelTimers() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _finishCall({CallDirection? direction, String reason = 'Call ended'}) {
    final wasActive = state.isActive;
    final dur =
        state.phase == CallPhase.connected ? state.formattedDuration : null;
    final peerId = state.peerUserId ?? state.peerId ?? '';
    final peerName = state.peerName.isNotEmpty ? state.peerName : 'Candy User';
    final peerAvatar = state.peerAvatar;
    final isVideo = state.isVideo;
    final defaultDir = state.isIncoming
        ? (dur != null ? CallDirection.incoming : CallDirection.missed)
        : CallDirection.outgoing;

    _ringtone.stop();
    _cancelTimers();
    NotificationService.instance.cancel(ongoingNotificationId);
    NotificationService.instance.setCallLockScreen(false);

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
      // Only the caller writes the single shared call history record and
      // in-chat call log bubble so neither user sees duplicate outgoing +
      // incoming entries. Each viewer's CallLogBubble derives its own
      // perspective from `message.isOutgoing`.
      if (!state.isIncoming) {
        final recordDir = dur != null ? CallDirection.outgoing : CallDirection.missed;
        ref.read(callsProvider.notifier).logCall(
              contactId: peerId,
              contactName: peerName,
              avatarPath: peerAvatar,
              isVideo: isVideo,
              direction: recordDir,
              durationLabel: dur,
            );

        final threads = ref.read(chatsProvider);
        final match = threads.where(
          (t) =>
              !t.isGroup &&
              (t.peerUserId == peerId ||
                  t.id == state.peerId ||
                  t.id == peerId ||
                  t.name.toLowerCase() == peerName.toLowerCase()),
        );
        if (match.isNotEmpty) {
          final encoded = CallLogCodec.encode(
            isVideo: isVideo,
            direction: recordDir,
            durationLabel: dur,
            statusLabel: reason,
          );
          ref.read(chatsProvider.notifier).sendRichMessage(
                match.first.id,
                ChatMessage(
                  id: 'call_${state.callId ?? DateTime.now().microsecondsSinceEpoch}',
                  text: encoded,
                  timeLabel: formatTimeOfDay(DateTime.now()),
                  isOutgoing: true,
                  type: MessageType.text,
                  deliveryStatus: MessageDeliveryStatus.sending,
                ),
              );
        }
      }
    }

    _webrtc.cleanup();
    state = state.copyWith(
      phase: CallPhase.ended,
      isReconnecting: false,
      statusMessage: reason,
    );

    final isErrorReason =
        reason != 'Call ended' && reason != 'Call declined';
    Future.delayed(
      Duration(milliseconds: isErrorReason ? 2200 : 900),
      () {
        if (state.phase == CallPhase.ended) {
          state = const CallState();
        }
      },
    );
  }
}

final callManagerProvider = NotifierProvider<CallManager, CallState>(
  CallManager.new,
);
