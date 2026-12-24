import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../features/calls/services/call_manager.dart';
import '../../features/chats/providers/chats_provider.dart';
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

  bool get isConnected => _socket?.connected ?? false;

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

    final socket = io.io(
      socketBaseUrl(),
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .enableAutoConnect()
          .enableReconnection()
          .build(),
    );

    socket.on('notification:new', (data) {
      if (data is Map) {
        _ref
            .read(notificationsProvider.notifier)
            .handleIncomingSocket(Map<String, dynamic>.from(data));
      }
    });

    socket.on('message:new', (_) {
      _ref.read(chatsProvider.notifier).refresh().catchError((_) {});
    });

    socket.on('presence:update', (_) {
      _ref.read(contactsProvider.notifier).refresh().catchError((_) {});
      _ref.read(chatsProvider.notifier).refresh().catchError((_) {});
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

  void emit(String event, Map<String, dynamic> data) {
    _socket?.emit(event, data);
  }

  void joinThread(String threadId) {
    _socket?.emit('thread:join', threadId);
  }

  void leaveThread(String threadId) {
    _socket?.emit('thread:leave', threadId);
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
