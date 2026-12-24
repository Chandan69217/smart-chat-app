import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../onboarding/widgets/candy_ambient_background.dart';
import '../providers/auth_provider.dart';

/// Matches the Stitch "Setup Profile" ("Complete your profile") screen.
/// Pre-fills existing user data on login and saves any updates to the backend
/// and across all app state.
class SetupProfileScreen extends ConsumerStatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  ConsumerState<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends ConsumerState<SetupProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  final ImagePicker _picker = ImagePicker();
  String _avatarPath = '';
  bool _saving = false;
  bool _isExistingUser = false;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()..onTap = () => context.push('/terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push('/privacy');
    final user = ref.read(currentUserProvider);
    _isExistingUser = user.hasCustomName;
    _nameController = TextEditingController(
      text: user.hasCustomName ? user.name : '',
    );
    _bioController = TextEditingController(text: user.bio);
    _avatarPath = user.avatarPath;
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final granted = await PermissionService.requestPhotos(context);
    if (!granted || !mounted) return;
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 720,
    );
    if (picked == null || !mounted) return;
    setState(() => _avatarPath = picked.path);
  }

  Future<void> _finish() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showAppSnackBar(context, 'Please enter your display name', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(currentUserProvider.notifier).updateProfile(
            name: name,
            bio: _bioController.text,
            avatarPath: _avatarPath.isNotEmpty ? _avatarPath : null,
          );
      if (mounted) {
        showAppSnackBar(
          context,
          _isExistingUser ? 'Profile updated!' : 'Welcome to Candy, $name!',
        );
        context.go('/chats');
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Could not save profile. Check your connection and retry.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    // Sync fields if server profile finishes hydrating after initial mount.
    ref.listen(currentUserProvider, (prev, next) {
      if (!mounted) return;
      if (_nameController.text.isEmpty && next.hasCustomName) {
        _nameController.text = next.name;
        setState(() => _isExistingUser = true);
      }
      if (_bioController.text.isEmpty && next.bio.isNotEmpty) {
        _bioController.text = next.bio;
      }
      if (_avatarPath.isEmpty && next.avatarPath.isNotEmpty) {
        setState(() => _avatarPath = next.avatarPath);
      }
    });

    final hasPhoto = _avatarPath.isNotEmpty;

    return Scaffold(
      body: CandyAmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 30,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLowest
                            .withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: palette.outlineVariant.withValues(alpha: 0.4),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: palette.primary.withValues(alpha: 0.14),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            _isExistingUser
                                ? 'Confirm your profile'
                                : 'Complete your profile',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isExistingUser
                                ? 'Welcome back! Update anything or continue.'
                                : 'Let people know who you are!',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: palette.onSurfaceVariant),
                          ),
                          const SizedBox(height: 26),
                          GestureDetector(
                            onTap: _pickAvatar,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AppAvatar(
                                  assetPath: hasPhoto
                                      ? _avatarPath
                                      : AppAssets.setupAvatarPlaceholder,
                                  size: 140,
                                  borderColor: palette.surfaceContainerLowest,
                                  borderWidth: 4,
                                  showGlow: true,
                                  grayscale: !hasPhoto,
                                ),
                                Positioned(
                                  right: 4,
                                  bottom: 4,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: palette.accentBlendGradient,
                                      border: Border.all(
                                        color: palette.surfaceContainerLowest,
                                        width: 3.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: palette.primary
                                              .withValues(alpha: 0.35),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      hasPhoto
                                          ? Icons.edit_rounded
                                          : Icons.add_rounded,
                                      color: palette.onPrimary,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            hasPhoto ? 'CHANGE PHOTO' : 'ADD PHOTO',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: palette.primary,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                ),
                          ),
                          const SizedBox(height: 26),
                          AppTextField(
                            controller: _nameController,
                            label: 'Display Name',
                            hintText: 'How should we call you?',
                            pill: true,
                            fillColor: palette.surfaceContainerLow,
                          ),
                          const SizedBox(height: 18),
                          AppTextField(
                            controller: _bioController,
                            label: 'Bio',
                            hintText: 'Tell us a bit about yourself...',
                            maxLines: 3,
                            pill: false,
                            fillColor: palette.surfaceContainerLow,
                          ),
                          const SizedBox(height: 26),
                          AppButton(
                            label: _isExistingUser ? 'Save & Continue' : 'Finish',
                            trailingIcon: Icons.arrow_forward_rounded,
                            gradient: palette.accentBlendGradient,
                            isLoading: _saving,
                            onPressed: _saving ? null : _finish,
                          ),
                          const SizedBox(height: 16),
                          RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: palette.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.1,
                                  ),
                              children: [
                                const TextSpan(
                                  text: 'By clicking continue, you agree to our ',
                                ),
                                TextSpan(
                                  text: 'Terms of Service',
                                  recognizer: _termsTap,
                                  style: TextStyle(
                                    color: palette.tertiary,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  recognizer: _privacyTap,
                                  style: TextStyle(
                                    color: palette.tertiary,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 82,
                            decoration: BoxDecoration(
                              color: palette.secondary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(32),
                            ),
                            child: Icon(
                              Icons.celebration_rounded,
                              size: 36,
                              color: palette.secondary.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Container(
                            height: 82,
                            decoration: BoxDecoration(
                              color: palette.tertiary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(32),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              size: 36,
                              color: palette.tertiary.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ],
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
