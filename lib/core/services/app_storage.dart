import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/candy_accent.dart';

/// Durable local storage backed by SharedPreferences.
/// Keeps onboarding completion, login JWT, user profile, accent & theme mode
/// across app restarts so onboarding and login are never repeated unnecessarily.
class AppStorage {
  AppStorage(this._prefs);

  final SharedPreferences _prefs;

  static const _kOnboardingCompleted = 'onboarding_completed';
  static const _kAuthToken = 'auth_token';
  static const _kUserJson = 'user_profile_json';
  static const _kCandyAccent = 'candy_accent';
  static const _kThemeMode = 'theme_mode';

  bool get onboardingCompleted => _prefs.getBool(_kOnboardingCompleted) ?? false;
  Future<void> setOnboardingCompleted(bool value) =>
      _prefs.setBool(_kOnboardingCompleted, value);

  String? get authToken => _prefs.getString(_kAuthToken);
  Future<void> setAuthToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _prefs.remove(_kAuthToken);
    } else {
      await _prefs.setString(_kAuthToken, token);
    }
  }

  Map<String, dynamic>? get userJson {
    final raw = _prefs.getString(_kUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> setUserJson(Map<String, dynamic>? user) async {
    if (user == null) {
      await _prefs.remove(_kUserJson);
    } else {
      await _prefs.setString(_kUserJson, jsonEncode(user));
    }
  }

  CandyAccent get candyAccent {
    final raw = _prefs.getString(_kCandyAccent);
    for (final a in CandyAccent.values) {
      if (a.name == raw) return a;
    }
    return CandyAccent.neonPink;
  }

  Future<void> setCandyAccent(CandyAccent accent) =>
      _prefs.setString(_kCandyAccent, accent.name);

  ThemeMode get themeMode {
    final raw = _prefs.getString(_kThemeMode);
    for (final m in ThemeMode.values) {
      if (m.name == raw) return m;
    }
    return ThemeMode.system;
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_kThemeMode, mode.name);
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  );
});

final appStorageProvider = Provider<AppStorage>(
  (ref) => AppStorage(ref.read(sharedPreferencesProvider)),
);
