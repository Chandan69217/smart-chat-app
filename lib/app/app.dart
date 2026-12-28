import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/socket_service.dart';
import '../core/services/notification_service.dart';
import '../features/authentication/providers/auth_provider.dart';
import '../features/calls/services/call_manager.dart';
import '../features/chats/providers/chats_provider.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';

class SmartChatApp extends ConsumerStatefulWidget {
  const SmartChatApp({super.key});

  @override
  ConsumerState<SmartChatApp> createState() => _SmartChatAppState();
}

class _SmartChatAppState extends ConsumerState<SmartChatApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.init(
        onSelectRoute: (route) {
          if (route != null && route.isNotEmpty) {
            ref.read(appRouterProvider).push(route);
          }
        },
        onSelectAction: (actionId, payload) {
          if (actionId == 'mark_read' &&
              payload != null &&
              payload.startsWith('/chats/')) {
            final threadId = payload.replaceFirst('/chats/', '');
            if (threadId.isNotEmpty) {
              ref.read(chatsProvider.notifier).markAsRead(threadId);
            }
          } else if (actionId == 'open_calls') {
            ref.read(appRouterProvider).push('/calls');
          } else if (actionId == 'accept_call') {
            ref.read(callManagerProvider.notifier).acceptIncomingCall();
          } else if (actionId == 'decline_call') {
            ref.read(callManagerProvider.notifier).rejectIncomingCall();
          } else if (actionId == 'end_call') {
            ref.read(callManagerProvider.notifier).endCall();
          } else if (actionId == 'return_call' &&
              payload != null &&
              payload.isNotEmpty) {
            ref.read(callManagerProvider.notifier).setMinimized(false);
            ref.read(appRouterProvider).push(payload);
          } else if (payload != null && payload.isNotEmpty) {
            if (payload.startsWith('/call/')) {
              ref.read(callManagerProvider.notifier).setMinimized(false);
            }
            ref.read(appRouterProvider).push(payload);
          }
        },
      );
      ref.read(callManagerProvider.notifier).onNavigate = (route) {
        ref.read(appRouterProvider).push(route);
      };
      if (ref.read(authTokenProvider) != null) {
        ref.read(authApiProvider).hydrateFromCache().then((_) {
          ref.read(socketServiceProvider).connect();
          ref.read(authApiProvider).hydrateFromServer();
          ref.read(authApiProvider).updatePresence('ONLINE');
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (ref.read(authTokenProvider) == null) return;
    // WhatsApp-style presence: ONLINE only while app is actively open/resumed;
    // OFFLINE immediately when sent to background, minimized, or closed.
    final isForeground = state == AppLifecycleState.resumed;
    final status = isForeground ? 'ONLINE' : 'OFFLINE';
    final socket = ref.read(socketServiceProvider);
    if (isForeground && !socket.isConnected) {
      socket.connect();
    }
    socket.emit('presence:set', {'status': status});
    ref.read(authApiProvider).updatePresence(status);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final accent = ref.watch(candyAccentProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Candy Messenger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent),
      darkTheme: AppTheme.dark(accent),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final call = ref.watch(callManagerProvider);
        final showBanner = call.isActive && call.isMinimized;
        final safeChild = child ?? const SizedBox.shrink();
        final mq = MediaQuery.of(context);
        final topPad = mq.padding.top;
        const bannerContentHeight = 40.0;
        final totalBannerHeight = topPad + bannerContentHeight;

        final peer = call.peerUserId ?? call.peerId ?? '';
        final returnRoute = '/call/$peer?video=${call.isVideo}';
        final displayName =
            call.peerName.isNotEmpty ? call.peerName : 'Candy User';

        // Always keep `safeChild` at the SAME slot in the Stack so toggling the
        // call banner NEVER reparents Navigator or its Overlay.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Positioned.fill(
                child: MediaQuery(
                  data: showBanner
                      ? mq.copyWith(
                          padding: mq.padding.copyWith(top: totalBannerHeight),
                        )
                      : mq,
                  child: safeChild,
                ),
              ),
              if (showBanner)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: totalBannerHeight,
                  child: Material(
                    color: const Color(0xFF16A34A),
                    elevation: 4,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        ref
                            .read(callManagerProvider.notifier)
                            .setMinimized(false);
                        ref.read(appRouterProvider).push(returnRoute);
                      },
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, topPad, 8, 0),
                        child: Row(
                          children: [
                            Icon(
                              call.isVideo
                                  ? Icons.videocam_rounded
                                  : Icons.call_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tap to return to call · $displayName (${call.displayStatus})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            // Avoid IconButton(tooltip: ...) here because this
                            // widget sits above Navigator's Overlay.
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => ref
                                  .read(callManagerProvider.notifier)
                                  .endCall(),
                              child: Container(
                                width: 32,
                                height: 32,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE53E3E),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.call_end_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
