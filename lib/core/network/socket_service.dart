import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../features/calls/services/call_manager.dart';
import '../../features/chats/providers/chats_provider.dart';
import '../../features/chats/providers/typing_provider.dart';
import '../../features/contacts/providers/contacts_provider.dart';
import '../../features/notifications/providers/notifications_provider.dart';
import 'api_client.dart';

/// Derives the Socket.IO server origin from `ApiConfig.baseUrl`
/// (e.g. `http://10.0.2.2:4000/api` -> `http://10.0.2.2:4000`).
String socketBaseUrl() {
  final uri = Uri.parse(ApiConfig.baseUrl);
  final port = uri.hasPort ? ':${uri.port}' : '';
  return '${uri.scheme}://${uri.host}$port';
}

/// Manages a single authenticated Socket.IO connection for real-time:
/// - OS & in-app notifications (`notification:new`)
/// - Chat list refreshes (`message:new`)
/// - Online/offline presence (`presence:update`)
/// - Cross-device profile updates (`profile:updated`)
class SocketService {
  SocketService(this._ref);

  final Ref _ref;
  io.Socket? _socket;
  String? _lastConnectError;

  bool get isConnected => _socket?.connected ?? false;
  String? get lastConnectError => _lastConnectError;

  void connect() {
    final token = _ref.read(authTokenProvider);
    if (token == null || token.isEmpty) {
      disconnect();
      return;
    }

    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
    }

    _lastConnectError = null;
    final socket = io.io(
      socketBaseUrl(),
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .setTimeout(15000)
          .enableForceNew()
          .enableAutoConnect()
          .enableReconnection()
          .build(),
    );

    socket.onConnect((_) {
      _lastConnectError = null;
      debugPrint('[Socket] connected to ${socketBaseUrl()}');
    });
    socket.onConnectError((err) {
      _lastConnectError = err?.toString();
      debugPrint('[Socket] connect_error: $err');
    });
    socket.onError((err) {
      _lastConnectError = err?.toString();
      debugPrint('[Socket] error: $err');
    });
    socket.onDisconnect((reason) {
      debugPrint('[Socket] disconnected: $reason');
    });

    socket.on('notification:new', (data) {
      if (data is Map) {
        _ref
            .read(notificationsProvider.notifier)
            .handleIncomingSocket(Map<String, dynamic>.from(data));
      }
    });

    socket.on('message:new', (data) {
      if (data is Map) {
        _ref
            .read(chatsProvider.notifier)
            .handleSocketMessageNew(Map<String, dynamic>.from(data));
      } else {
        _ref.read(chatsProvider.notifier).refresh().catchError((_) {});
      }
    });

    socket.on('message:updated', (data) {
      if (data is Map) {
        _ref
            .read(chatsProvider.notifier)
            .handleSocketMessageUpdated(Map<String, dynamic>.from(data));
      }
    });

    socket.on('message:deleted', (data) {
      if (data is Map) {
        _ref
            .read(chatsProvider.notifier)
            .handleSocketMessageDeleted(Map<String, dynamic>.from(data));
      }
    });

    socket.on('message:reactions', (data) {
      if (data is Map) {
        _ref
            .read(chatsProvider.notifier)
            .handleSocketMessageReactions(Map<String, dynamic>.from(data));
      }
    });

    socket.on('typing:update', (data) {
      if (data is Map) {
        final m = Map<String, dynamic>.from(data);
        final threadId = m['threadId'] as String?;
        final userId = m['userId'] as String?;
        final isTyping = m['isTyping'] as bool? ?? false;
        if (threadId != null && userId != null) {
          _ref.read(typingUsersProvider.notifier).handleTypingUpdate(
                threadId: threadId,
                userId: userId,
                isTyping: isTyping,
              );
        }
      }
    });

    socket.on('presence:update', (data) {
      if (data is Map) {
        _ref
            .read(chatsProvider.notifier)
            .handlePresenceUpdate(Map<String, dynamic>.from(data));
      } else {
        _ref.read(chatsProvider.notifier).refresh().catchError((_) {});
      }
      _ref.read(contactsProvider.notifier).refresh().catchError((_) {});
    });

    socket.on('profile:updated', (_) {
      _ref.read(contactsProvider.notifier).refresh().catchError((_) {});
      _ref.read(chatsProvider.notifier).refresh().catchError((_) {});
    });

    // Real-time WebRTC call signaling events
    socket.on('call:incoming', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleIncomingCall(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:resolved', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleResolved(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:ringing', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRinging(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:accept', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleAccepted(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:offer', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleOffer(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:answer', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleAnswer(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:ice', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleIce(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:toggle-video', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRemoteVideoToggle(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:media-state', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRemoteMediaState(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:hold', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRemoteHold(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:dismiss', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleDismiss(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:reject', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRejected(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:busy', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleBusy(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:unavailable', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleUnavailable(Map<String, dynamic>.from(data));
      }
    });
    socket.on('call:end', (data) {
      if (data is Map) {
        _ref
            .read(callManagerProvider.notifier)
            .handleRemoteEnd(Map<String, dynamic>.from(data));
      }
    });

    _socket = socket;
  }

  /// Ensures Socket.IO is connected before sending critical signaling events
  /// such as `call:invite` or `call:accept`. Returns `false` if timed out.
  Future<bool> ensureConnected({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (_socket?.connected ?? false) return true;
    if (_socket == null) {
      connect();
    } else {
      _socket!.connect();
    }
    final socket = _socket;
    if (socket == null) {
      _lastConnectError = 'Not signed in';
      return false;
    }

    final completer = Completer<bool>();
    Timer? timer;
    void onConnect(dynamic _) {
      if (!completer.isCompleted) {
        timer?.cancel();
        completer.complete(true);
      }
    }

    socket.once('connect', onConnect);
    timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        socket.off('connect', onConnect);
        completer.complete(socket.connected);
      }
    });
    return completer.future;
  }

  void emit(String event, Map<String, dynamic> data) {
    _socket?.emit(event, data);
  }

  void joinThread(String threadId) {
    _socket?.emit('thread:join', threadId);
  }

  void leaveThread(String threadId) {
    _socket?.emit('thread:leave', threadId);
  }

  void startTyping(String threadId) {
    _socket?.emit('typing:start', threadId);
  }

  void stopTyping(String threadId) {
    _socket?.emit('typing:stop', threadId);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}

final socketServiceProvider = Provider<SocketService>((ref) {
  final service = SocketService(ref);
  ref.onDispose(service.disconnect);
  return service;
});
