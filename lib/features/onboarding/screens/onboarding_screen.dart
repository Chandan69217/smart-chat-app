import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../providers/onboarding_provider.dart';
import '../widgets/candy_ambient_background.dart';
import '../widgets/expressions_slide.dart';
import '../widgets/notifications_slide.dart';
import '../widgets/personalize_slide.dart';
import '../widgets/privacy_slide.dart';
import '../widgets/welcome_slide.dart';

/// 5-slide onboarding PageView matching all Stitch onboarding screens:
/// Welcome -> Instant Expressions -> Privacy & Security -> Personalize -> Notifications.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _requestingNotification = false;
  static const int _pageCount = 5;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_pageIndex < _pageCount - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishToLogin();
    }
  }

  void _finishToLogin() {
    ref.read(onboardingCompletedProvider.notifier).complete();
    context.go('/login');
  }

  void _skipToChats() {
    ref.read(onboardingCompletedProvider.notifier).complete();
    context.go('/chats');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Subtle top skip action (matches Stitch Instant Expressions header)
              SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_pageIndex > 0)
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: palette.onSurfaceVariant,
                          ),
                          onPressed: () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          ),
                        )
                      else
                        const SizedBox(width: 48),
                      TextButton(
                        onPressed: _skipToChats,
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            color: palette.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) => setState(() => _pageIndex = index),
                  children: [
                    WelcomeSlide(
                      onGetStarted: _nextPage,
                      onSignIn: _finishToLogin,
                    ),
                    ExpressionsSlide(onNext: _nextPage),
                    PrivacySlide(onNext: _nextPage),
                    PersonalizeSlide(onNext: _nextPage),
                    NotificationsSlide(
                      isRequesting: _requestingNotification,
                      onAllow: () async {
                        setState(() => _requestingNotification = true);
                        try {
                          final granted =
                              await PermissionService.requestNotifications(
                            context,
                          );
                          if (!mounted) return;
                          if (granted) {
                            showAppSnackBar(
                              context,
                              'Notifications permission granted! ✨',
                            );
                          }
                          _finishToLogin();
                        } finally {
                          if (mounted) {
                            setState(() => _requestingNotification = false);
                          }
                        }
                      },
                      onMaybeLater: _finishToLogin,
                    ),
                  ],
                ),
              ),
              // Progress indicator dots
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_pageCount, (index) {
                    final active = index == _pageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? palette.primary : palette.outlineVariant,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: active
                            ? [
                                BoxShadow(
                                  color: palette.primary.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
