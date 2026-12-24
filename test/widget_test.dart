import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_chat/app/app.dart';
import 'package:smart_chat/app/theme/candy_accent.dart';
import 'package:smart_chat/app/theme/theme_provider.dart';
import 'package:smart_chat/core/services/app_storage.dart';
import 'package:smart_chat/core/utils/phone_validator.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PhoneValidator (India +91 RegEx)', () {
    test('accepts valid 10-digit Indian mobile numbers', () {
      expect(PhoneValidator.isValid('+91', '9876543210'), isTrue);
      expect(PhoneValidator.isValid('+91', '6123456789'), isTrue);
      expect(PhoneValidator.isValid('+91', '7000000000'), isTrue);
      expect(PhoneValidator.isValid('+91', '8999999999'), isTrue);
    });

    test('rejects invalid Indian mobile numbers', () {
      expect(PhoneValidator.isValid('+91', '5876543210'), isFalse);
      expect(PhoneValidator.isValid('+91', '98765'), isFalse);
      expect(PhoneValidator.isValid('+91', '98765432101'), isFalse);
      expect(PhoneValidator.isValid('+91', 'abcdefghij'), isFalse);
    });
  });

  testWidgets('Splash screen routes fresh users to Candy onboarding',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SmartChatApp(),
      ),
    );
    expect(find.text('Connect with Joy'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Candy'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(container.read(candyAccentProvider), CandyAccent.neonPink);
  });

  testWidgets('Splash screen skips directly to Chats for persisted login',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_completed': true,
      'auth_token': 'demo-jwt-token',
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SmartChatApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Candy Chats'), findsOneWidget);
  });
}
