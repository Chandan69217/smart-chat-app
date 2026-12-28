import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/splash/screens/splash_screen.dart';
import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/setup_profile_screen.dart';
import '../../features/authentication/screens/verify_otp_screen.dart';
import '../../features/calls/screens/call_screen.dart';
import '../../features/calls/screens/calls_screen.dart';
import '../../features/calls/screens/incoming_call_screen.dart';
import '../../features/chats/screens/broadcast_screen.dart';
import '../../features/chats/screens/chat_detail_screen.dart';
import '../../features/chats/screens/chats_screen.dart';
import '../../features/chats/screens/starred_messages_screen.dart';
import '../../features/contacts/screens/contact_profile_screen.dart';
import '../../features/contacts/screens/contacts_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/settings/screens/edit_profile_screen.dart';
import '../../features/settings/screens/feedback_components_screen.dart';
import '../../features/settings/screens/legal_screen.dart';
import '../../features/settings/screens/linked_devices_screen.dart';
import '../../features/settings/screens/notifications_settings_screen.dart';
import '../../features/settings/screens/privacy_settings_screen.dart';
import '../../features/settings/screens/qr_code_screen.dart';
import '../../features/settings/screens/security_settings_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/settings/screens/storage_settings_screen.dart';
import '../../features/settings/screens/wallpaper_settings_screen.dart';
import '../../features/shared/screens/shared_content_screen.dart';
import '../../features/status/screens/status_screen.dart';
import '../../features/status/screens/status_viewer_screen.dart';
import '../../shared/widgets/app_bottom_nav.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/verify-otp',
        builder: (context, state) => const VerifyOtpScreen(),
      ),
      GoRoute(
        path: '/setup-profile',
        builder: (context, state) => const SetupProfileScreen(),
      ),
      GoRoute(
        path: '/feedback',
        builder: (context, state) => const FeedbackComponentsScreen(),
      ),
      // 4-tab main messenger shell (Chats · Status · Calls · Profile)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MessengerShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chats',
                builder: (context, state) => const ChatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/status',
                builder: (context, state) => const StatusScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calls',
                builder: (context, state) => const CallsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) =>
                    const EditProfileScreen(asTab: true),
              ),
            ],
          ),
        ],
      ),
      // Focused routes (global bottom nav suppressed)
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/chats/:chatId',
        builder: (context, state) {
          final chatId = state.pathParameters['chatId'] ?? 'julianne-moore';
          return ChatDetailScreen(chatId: chatId);
        },
      ),
      GoRoute(
        path: '/contacts',
        builder: (context, state) => const ContactsScreen(),
      ),
      GoRoute(
        path: '/contacts/:contactId',
        builder: (context, state) {
          final contactId = state.pathParameters['contactId'] ?? 'sarah-chen';
          return ContactProfileScreen(contactId: contactId);
        },
      ),
      GoRoute(
        path: '/call/:contactId',
        builder: (context, state) {
          final contactId = state.pathParameters['contactId'] ?? 'sarah-chen';
          final isVideo = state.uri.queryParameters['video'] == 'true';
          return CallScreen(contactId: contactId, isVideo: isVideo);
        },
      ),
      GoRoute(
        path: '/incoming-call',
        builder: (context, state) => const IncomingCallScreen(),
      ),
      GoRoute(
        path: '/status/:contactId',
        builder: (context, state) {
          final contactId = state.pathParameters['contactId'] ?? 'sarah-chen';
          return StatusViewerScreen(contactId: contactId);
        },
      ),
      GoRoute(
        path: '/settings/profile',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (context, state) => const PrivacySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/notifications',
        builder: (context, state) => const NotificationsSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/storage',
        builder: (context, state) => const StorageSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/security',
        builder: (context, state) => const SecuritySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/linked-devices',
        builder: (context, state) => const LinkedDevicesScreen(),
      ),
      GoRoute(
        path: '/settings/qr',
        builder: (context, state) => const QrCodeScreen(),
      ),
      GoRoute(
        path: '/settings/wallpaper',
        builder: (context, state) => const WallpaperSettingsScreen(),
      ),
      GoRoute(
        path: '/starred',
        builder: (context, state) => const StarredMessagesScreen(),
      ),
      GoRoute(
        path: '/broadcast',
        builder: (context, state) => const BroadcastScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) =>
            const LegalScreen(initialTab: LegalTab.terms),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) =>
            const LegalScreen(initialTab: LegalTab.privacy),
      ),
      GoRoute(
        path: '/shared-content',
        builder: (context, state) => const SharedContentScreen(),
      ),
      GoRoute(
        path: '/shared-content/:chatId',
        builder: (context, state) => SharedContentScreen(
          threadId: state.pathParameters['chatId'],
        ),
      ),
    ],
  );
});

class _MessengerShell extends StatelessWidget {
  const _MessengerShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
