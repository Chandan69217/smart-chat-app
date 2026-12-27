import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../onboarding/widgets/candy_ambient_background.dart';
import '../providers/auth_provider.dart';

/// Matches the Stitch "Verify OTP" screen with dynamic light/dark Candy theming
/// and responsive 6-digit pill boxes.
class VerifyOtpScreen extends ConsumerStatefulWidget {
  const VerifyOtpScreen({super.key});

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  static const int _length = 6;
  final List<TextEditingController> _controllers =
      List.generate(_length, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List.generate(_length, (_) => FocusNode());

  Timer? _timer;
  int _secondsLeft = 59;
  bool _verifying = false;

  Future<void> _verifyOtp() async {
    final code = _controllers.map((c) => c.text).join();
    if (code.length != _length) {
      showAppSnackBar(context, 'Enter all 6 digits', isError: true);
      return;
    }
    final phone = ref.read(currentUserProvider).phone;
    setState(() => _verifying = true);
    try {
      await ref.read(authApiProvider).verifyOtp(phone, code);
      if (!mounted) return;
      context.push('/setup-profile');
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not verify OTP. Check your connection and retry.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 59);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String _maskedPhone(String raw, String countryCode) {
    final cleaned = raw.replaceAll(RegExp(r'[^\d+]'), '');
    final codeDigits = countryCode.replaceAll(RegExp(r'\D'), '');
    final allDigits = cleaned.replaceAll(RegExp(r'\D'), '');

    String subscriber = allDigits;
    if (cleaned.startsWith(countryCode) &&
        allDigits.length > codeDigits.length) {
      subscriber = allDigits.substring(codeDigits.length);
    }

    if (subscriber.isEmpty) return 'your phone number';
    if (subscriber.length <= 4) {
      return '$countryCode ${'*' * subscriber.length}';
    }
    if (subscriber.length <= 6) {
      final tail = subscriber.substring(subscriber.length - 2);
      final stars = '*' * (subscriber.length - 2);
      return '$countryCode $stars$tail';
    }
    final head = subscriber.substring(0, 2);
    final tail = subscriber.substring(subscriber.length - 3);
    final stars = '*' * (subscriber.length - 5);
    return '$countryCode $head$stars$tail';
  }

  void _onChanged(int index, String value) {
    if (value.isNotEmpty && index < _length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final phone = ref.watch(currentUserProvider).phone;
    final countryCode = ref.watch(countryCodeProvider);

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, top: 8),
                  child: Material(
                    color: palette.surfaceContainerLow,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => context.pop(),
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: palette.primary,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 30,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLowest
                              .withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(
                            color:
                                palette.outlineVariant.withValues(alpha: 0.4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: palette.secondary.withValues(alpha: 0.14),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: palette.primaryFixed,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.phonelink_lock_rounded,
                                color: palette.primary,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Verify your number',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineLarge
                                  ?.copyWith(
                                    color: palette.onSurface,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "We've sent a 6-digit code to",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: palette.onSurfaceVariant),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _maskedPhone(phone, countryCode),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: palette.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 28),
                            Row(
                              children: List.generate(_length, (index) {
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: index < _length - 1 ? 6 : 0,
                                    ),
                                    child: Container(
                                      height: 54,
                                      decoration: BoxDecoration(
                                        color: palette.surfaceContainerLow,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        boxShadow: [
                                          BoxShadow(
                                            color: palette.secondary
                                                .withValues(alpha: 0.1),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      alignment: Alignment.center,
                                      child: TextField(
                                        controller: _controllers[index],
                                        focusNode: _focusNodes[index],
                                        textAlign: TextAlign.center,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(1),
                                        ],
                                        onChanged: (val) =>
                                            _onChanged(index, val),
                                        style: TextStyle(
                                          color: palette.onSurface,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                        ),
                                        decoration: InputDecoration(
                                          filled: false,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            borderSide: BorderSide(
                                              color: palette.outlineVariant
                                                  .withValues(alpha: 0.75),
                                              width: 1.2,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            borderSide: BorderSide(
                                              color: palette.outlineVariant
                                                  .withValues(alpha: 0.75),
                                              width: 1.2,
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            borderSide: BorderSide(
                                              color: palette.primary,
                                              width: 2,
                                            ),
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 28),
                            AppButton(
                              label: 'Verify & Continue',
                              trailingIcon: Icons.arrow_forward_rounded,
                              isLoading: _verifying,
                              onPressed: _verifying ? null : _verifyOtp,
                            ),
                            const SizedBox(height: 22),
                            Text(
                              "Didn't receive the code?",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: palette.onSurfaceVariant),
                            ),
                            const SizedBox(height: 6),
                            if (_secondsLeft > 0)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 16,
                                    color: palette.tertiary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Resend in ${formatCountdown(_secondsLeft)}',
                                    style: TextStyle(
                                      color: palette.tertiary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              )
                            else
                              TextButton(
                                onPressed: () {
                                  showAppSnackBar(
                                    context,
                                    'A new verification code has been sent.',
                                  );
                                  _startTimer();
                                },
                                child: Text(
                                  'Resend Code',
                                  style: TextStyle(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w700,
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
            ],
          ),
        ),
      ),
    );
  }
}
