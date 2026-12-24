import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_storage.dart';
import 'candy_accent.dart';

/// Selected Candy accent color persisted across app restarts.
class CandyAccentNotifier extends Notifier<CandyAccent> {
  @override
  CandyAccent build() => ref.read(appStorageProvider).candyAccent;

  void setAccent(CandyAccent accent) {
    state = accent;
    ref.read(appStorageProvider).setCandyAccent(accent);
  }
}

final candyAccentProvider = NotifierProvider<CandyAccentNotifier, CandyAccent>(
  CandyAccentNotifier.new,
);

/// ThemeMode controller defaulting to [ThemeMode.system] and persisted locally.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(appStorageProvider).themeMode;

  void setMode(ThemeMode mode) {
    state = mode;
    ref.read(appStorageProvider).setThemeMode(mode);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
