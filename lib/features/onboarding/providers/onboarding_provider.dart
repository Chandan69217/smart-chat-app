import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_storage.dart';

/// Persists onboarding completion so once finished it never shows again.
class OnboardingCompletedNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(appStorageProvider).onboardingCompleted;

  void complete() {
    state = true;
    ref.read(appStorageProvider).setOnboardingCompleted(true);
  }
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingCompletedNotifier, bool>(
  OnboardingCompletedNotifier.new,
);
