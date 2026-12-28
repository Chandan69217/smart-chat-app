import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/network/api_client.dart';

/// Owns WebRTC peer connections, media tracks (with AEC/NS/AGC audio
/// processing), ICE server resolution (STUN + optional Coturn TURN from
/// backend), ICE restart recovery, and local/remote video renderers.
class WebRtcService {
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _renderersReady = false;
  bool _remoteDescSet = false;
  List<Map<String, dynamic>> _cachedIceServers = _defaultIceServers;

  static const List<Map<String, dynamic>> _defaultIceServers = [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  bool get hasPeerConnection => _pc != null;

  Future<void> ensureRenderers() async {
    if (_renderersReady) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersReady = true;
  }

  /// Fetches STUN/TURN configuration from `/api/calls/ice-servers` with a short
  /// timeout so call setup never stalls on slow/cold-start HTTP responses.
  Future<void> refreshIceServers(ApiClient api) async {
    try {
      final res = await api
          .get('/calls/ice-servers')
          .timeout(const Duration(seconds: 3));
      final raw = res['iceServers'];
      if (raw is List && raw.isNotEmpty) {
        _cachedIceServers = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (e) {
      debugPrint('[WebRTC] ICE server fetch fallback to STUN: $e');
      _cachedIceServers = _defaultIceServers;
    }
  }

  Future<bool> openLocalMedia({required bool isVideo}) async {
    await ensureRenderers();
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': isVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 640},
                'height': {'ideal': 480},
                'frameRate': {'ideal': 30, 'max': 30},
              }
            : false,
      });
      _localStream = stream;
      localRenderer.srcObject = stream;
      return true;
    } catch (e) {
      debugPrint('[WebRTC] openLocalMedia failed: $e');
      return false;
    }
  }

  Future<void> initPeerConnection({
    required void Function(RTCIceCandidate candidate) onIceCandidate,
    required void Function(MediaStream stream) onRemoteStream,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    await ensureRenderers();
    final pc = await createPeerConnection({'iceServers': _cachedIceServers});
    _remoteDescSet = false;
    _pendingCandidates.clear();

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onIceCandidate = (c) {
      if (c.candidate != null) onIceCandidate(c);
    };
    pc.onTrack = (event) async {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
        onRemoteStream(event.streams.first);
      } else {
        final fallbackStream =
            remoteRenderer.srcObject ?? await createLocalMediaStream('remote');
        await fallbackStream.addTrack(event.track);
        remoteRenderer.srcObject = fallbackStream;
        onRemoteStream(fallbackStream);
      }
    };
    pc.onConnectionState = onConnectionState;
    _pc = pc;
  }

  Future<RTCSessionDescription?> createOffer({
    required bool isVideo,
    bool iceRestart = false,
  }) async {
    final pc = _pc;
    if (pc == null) return null;
    final offer = await pc.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': isVideo,
      if (iceRestart) 'iceRestart': true,
    });
    await pc.setLocalDescription(offer);
    return offer;
  }

  Future<RTCSessionDescription?> handleRemoteOffer(
    Map<dynamic, dynamic> sdpMap,
  ) async {
    final pc = _pc;
    if (pc == null) return null;
    final desc = RTCSessionDescription(
      sdpMap['sdp'] as String?,
      sdpMap['type'] as String?,
    );
    await pc.setRemoteDescription(desc);
    _remoteDescSet = true;
    await _flushCandidates();

    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);
    return answer;
  }

  Future<void> handleRemoteAnswer(Map<dynamic, dynamic> sdpMap) async {
    final pc = _pc;
    if (pc == null) return;
    final desc = RTCSessionDescription(
      sdpMap['sdp'] as String?,
      sdpMap['type'] as String?,
    );
    await pc.setRemoteDescription(desc);
    _remoteDescSet = true;
    await _flushCandidates();
  }

  Future<void> addIceCandidate(Map<dynamic, dynamic> candMap) async {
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
    final pc = _pc;
    if (pc == null) return;
    for (final c in _pendingCandidates) {
      await pc.addCandidate(c);
    }
    _pendingCandidates.clear();
  }

  void setAudioEnabled(bool enabled) {
    final tracks = _localStream?.getAudioTracks() ?? const [];
    for (final t in tracks) {
      t.enabled = enabled;
    }
  }

  Future<bool> setVideoEnabled(bool enabled, {required bool frontCamera}) async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isNotEmpty) {
      for (final t in tracks) {
        t.enabled = enabled;
      }
      return true;
    }
    if (!enabled) return false;

    try {
      final camStream = await navigator.mediaDevices.getUserMedia({
        'video': {'facingMode': frontCamera ? 'user' : 'environment'},
      });
      final vTracks = camStream.getVideoTracks();
      if (vTracks.isNotEmpty) {
        final track = vTracks.first;
        _localStream?.addTrack(track);
        await _pc?.addTrack(track, _localStream!);
        localRenderer.srcObject = _localStream;
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isEmpty) return false;
    try {
      await Helper.switchCamera(tracks.first);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Idempotent cleanup of streams, peer connection, and queued ICE candidates.
  void cleanup() {
    _localStream?.getTracks().forEach((t) {
      try {
        t.stop();
      } catch (_) {}
    });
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

  void dispose() {
    cleanup();
    if (_renderersReady) {
      localRenderer.dispose();
      remoteRenderer.dispose();
    }
  }
}
