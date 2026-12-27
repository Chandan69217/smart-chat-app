import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/phone_validator.dart';
import '../../../core/widgets/app_button.dart';
import '../../onboarding/widgets/candy_ambient_background.dart';
import '../providers/auth_provider.dart';
import '../widgets/country_code_picker_sheet.dart';

/// Matches the Stitch "Login (Refined UI)" screen with:
/// - Default country code **India (+91)**
/// - Strict RegEx phone number validation (digits only + live inline feedback)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final FocusNode _phoneFocus = FocusNode();
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  bool _hasFocus = false;
  bool _loading = false;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()..onTap = () => context.push('/terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push('/privacy');
    _phoneFocus.addListener(() {
      if (mounted) setState(() => _hasFocus = _phoneFocus.hasFocus);
    });
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _phoneController.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final code = ref.read(countryCodeProvider);
    final raw = _phoneController.text.trim();
    setState(() => _touched = true);

    final error = PhoneValidator.errorMessage(code, raw);
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }

    final phone = '$code$raw';
    setState(() => _loading = true);
    try {
      final devOtp = await ref.read(authApiProvider).requestOtp(phone);
      if (!mounted) return;
      if (devOtp != null) {
        showAppSnackBar(context, 'Dev OTP: $devOtp');
      }
      context.push('/verify-otp');
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } on TimeoutException {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Server took too long to respond (waking up). Please retry.',
        isError: true,
      );
    } on SocketException catch (e) {
      if (!mounted) return;
      debugPrint('Login SocketException: $e');
      showAppSnackBar(
        context,
        'No internet connection or server unreachable. Check your network.',
        isError: true,
      );
    } on HandshakeException catch (e) {
      if (!mounted) return;
      debugPrint('Login HandshakeException: $e');
      showAppSnackBar(
        context,
        'Secure connection (TLS) failed. Check device date/time and network.',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      debugPrint('Login unexpected error: $e');
      showAppSnackBar(
        context,
        'Could not reach server. Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final countryCode = ref.watch(countryCodeProvider);
    final raw = _phoneController.text;
    final isValid = PhoneValidator.isValid(countryCode, raw);
    final validationError = _touched && !isValid
        ? PhoneValidator.errorMessage(countryCode, raw)
        : null;
    final maxLen = PhoneValidator.maxLengthForCode(countryCode);

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: palette.primaryGradient,
                        boxShadow: [
                          BoxShadow(
                            color: palette.primary.withValues(alpha: 0.28),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.bubble_chart_rounded,
                        size: 40,
                        color: palette.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Candy',
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 44,
                            letterSpacing: -1.2,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Welcome back! Let's get started.",
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: palette.onSurfaceVariant
                                .withValues(alpha: 0.85),
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 36),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLowest
                            .withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: palette.outlineVariant.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: palette.primary.withValues(alpha: 0.18),
                            blurRadius: 32,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding:
                                const EdgeInsets.only(left: 12, bottom: 10),
                            child: Text(
                              'PHONE NUMBER',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: palette.secondary,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                  ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: palette.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: validationError != null
                                    ? palette.error
                                    : _hasFocus
                                        ? palette.primary
                                            .withValues(alpha: 0.55)
                                        : palette.outlineVariant
                                            .withValues(alpha: 0.45),
                                width:
                                    (_hasFocus || validationError != null)
                                        ? 1.8
                                        : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                InkWell(
                                  onTap: () async {
                                    final picked = await showCountryCodePicker(
                                      context,
                                      countryCode,
                                    );
                                    if (picked != null && mounted) {
                                      ref
                                          .read(countryCodeProvider.notifier)
                                          .setCode(picked);
                                      if (picked == '+91' &&
                                          _phoneController.text.length > 10) {
                                        _phoneController.text = _phoneController
                                            .text
                                            .substring(0, 10);
                                      }
                                      setState(() {});
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    height: 52,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceContainerLowest,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          countryCode == '+91' ? '🇮🇳' : '🌍',
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          countryCode,
                                          style: TextStyle(
                                            color: palette.onSurface,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: palette.onSurfaceVariant,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Container(
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: palette.surfaceContainerLowest,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    alignment: Alignment.center,
                                    child: TextField(
                                      controller: _phoneController,
                                      focusNode: _phoneFocus,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(
                                          maxLen,
                                        ),
                                      ],
                                      onChanged: (_) => setState(() {
                                        _touched = true;
                                      }),
                                      style: TextStyle(
                                        color: palette.onSurface,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 17,
                                        letterSpacing: 0.6,
                                      ),
                                      decoration: InputDecoration(
                                        filled: false,
                                        hintText: countryCode == '+91'
                                            ? '9876543210'
                                            : '0000000000',
                                        hintStyle: TextStyle(
                                          color: palette.outlineVariant,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        suffixIcon: isValid
                                            ? Icon(
                                                Icons.check_circle_rounded,
                                                color: palette.online,
                                                size: 20,
                                              )
                                            : null,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (validationError != null) ...[
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 14,
                                    color: palette.error,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      validationError,
                                      style: TextStyle(
                                        color: palette.error,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          AppButton(
                            label: 'Send OTP',
                            trailingIcon: Icons.arrow_forward_rounded,
                            isLoading: _loading,
                            onPressed:
                                (_loading || !isValid) ? null : _sendOtp,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: palette.onSurfaceVariant
                                    .withValues(alpha: 0.7),
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.1,
                                height: 1.4,
                              ),
                          children: [
                            const TextSpan(
                              text: 'By continuing, you agree to our ',
                            ),
                            TextSpan(
                              text: 'Terms of Service',
                              recognizer: _termsTap,
                              style: TextStyle(
                                decoration: TextDecoration.underline,
                                color: palette.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const TextSpan(text: ' & '),
                            TextSpan(
                              text: 'Privacy Policy',
                              recognizer: _privacyTap,
                              style: TextStyle(
                                decoration: TextDecoration.underline,
                                color: palette.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
