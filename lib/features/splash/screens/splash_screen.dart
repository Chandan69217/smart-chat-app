import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/app_storage.dart';
import '../../onboarding/widgets/candy_ambient_background.dart';

/// Animated Candy Splash Screen that adapts to System Light/Dark mode
/// and the user's selected CandyAccent color, then routes cleanly to
/// Onboarding (first launch), Login (signed out), or Chats (signed in).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _pulseAnim;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _scaleAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
    );
    _pulseAnim = Tween<double>(begin: 0.92, end: 1.12).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.forward();

    _navTimer = Timer(const Duration(milliseconds: 1850), _navigateNext);
  }

  void _navigateNext() {
    if (!mounted) return;
    final storage = ref.read(appStorageProvider);
    if (!storage.onboardingCompleted) {
      context.go('/onboarding');
    } else if (storage.authToken == null || storage.authToken!.isEmpty) {
      context.go('/login');
    } else {
      context.go('/chats');
    }
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(flex: 3),
                // Animated pulsing halo + glossy Candy brand orb
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: _pulseAnim.value * 1.25,
                          child: Container(
                            width: 132,
                            height: 132,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                        Transform.scale(
                          scale: _pulseAnim.value,
                          child: Container(
                            width: 118,
                            height: 118,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.primary.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                        Transform.scale(
                          scale: _scaleAnim.value,
                          child: child,
                        ),
                      ],
                    );
                  },
                  child: Container(
                    width: 102,
                    height: 102,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: palette.accentBlendGradient,
                      border: Border.all(
                        color: palette.surfaceContainerLowest
                            .withValues(alpha: 0.7),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette.primary.withValues(alpha: 0.35),
                          blurRadius: 32,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.bubble_chart_rounded,
                      size: 52,
                      color: palette.onPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                FadeTransition(
                  opacity: _fadeAnim,
                  child: Column(
                    children: [
                      Text(
                        'Candy',
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(
                              color: palette.onSurface,
                              fontWeight: FontWeight.w800,
                              fontSize: 44,
                              letterSpacing: -1.4,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Connect with Joy',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: palette.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 3),
                FadeTransition(
                  opacity: _fadeAnim,
                  child: Column(
                    children: [
                      SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: palette.primary,
                          backgroundColor:
                              palette.primaryFixed.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            size: 13,
                            color: palette.onSurfaceVariant
                                .withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Encrypted in transit · HTTPS/TLS',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: palette.onSurfaceVariant
                                      .withValues(alpha: 0.75),
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
