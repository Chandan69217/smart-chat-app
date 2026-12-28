import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../authentication/providers/auth_provider.dart';
import '../widgets/shared_media_grid.dart';

/// Redesigned Candy Profile screen used both as the 4th bottom-nav tab
/// (`asTab: true`) and as the pushed `/settings/profile` editor.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, this.asTab = false});

  final bool asTab;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _phoneController;
  final ImagePicker _picker = ImagePicker();
  String _avatarPath = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameController = TextEditingController(text: user.name);
    _bioController = TextEditingController(text: user.bio);
    _phoneController = TextEditingController(text: user.phone);
    _avatarPath = user.avatarPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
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

  Future<void> _saveChanges() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showAppSnackBar(context, 'Display name cannot be empty', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(currentUserProvider.notifier).updateProfile(
            name: name,
            bio: _bioController.text,
            avatarPath: _avatarPath.isNotEmpty ? _avatarPath : null,
          );
      if (!mounted) return;
      showAppSnackBar(context, 'Profile updated across Candy!');
      if (!widget.asTab && context.canPop()) context.pop();
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not update profile. Check your connection and retry.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final user = ref.watch(currentUserProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    ref.listen(currentUserProvider, (prev, next) {
      if (!mounted) return;
      if (_nameController.text.isEmpty && next.name.isNotEmpty) {
        _nameController.text = next.name;
      }
      if (_bioController.text.isEmpty && next.bio.isNotEmpty) {
        _bioController.text = next.bio;
      }
      if (_phoneController.text.isEmpty && next.phone.isNotEmpty) {
        _phoneController.text = next.phone;
      }
      if (_avatarPath.isEmpty && next.avatarPath.isNotEmpty) {
        setState(() => _avatarPath = next.avatarPath);
      }
    });

    final displayName = user.name.isNotEmpty ? user.name : 'Candy User';
    final displayInitial = displayName[0].toUpperCase();

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + AppDimensions.topBarHeight + 14,
              16,
              widget.asTab
                  ? AppDimensions.bottomNavHeight +
                      MediaQuery.paddingOf(context).bottom +
                      30
                  : 32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              // Gradient hero identity card
              Container(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                decoration: BoxDecoration(
                  gradient: palette.accentBlendGradient,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primaryShadow.withValues(alpha: 0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _pickPhoto,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AppAvatar(
                            assetPath: _avatarPath,
                            initials: displayInitial,
                            size: 108,
                            status: user.status,
                            borderColor: Colors.white,
                            borderWidth: 3.5,
                            showGlow: false,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 2,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: palette.surfaceContainerLowest,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: palette.primary,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: palette.primary,
                                size: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (user.phone.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              user.phone,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (user.bio.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        user.bio,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.asTab) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _QuickProfileAction(
                        icon: Icons.qr_code_rounded,
                        label: 'My QR',
                        onTap: () => context.push('/settings/qr'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickProfileAction(
                        icon: Icons.perm_media_outlined,
                        label: 'Shared',
                        onTap: () => context.push('/shared-content'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickProfileAction(
                        icon: Icons.settings_outlined,
                        label: 'Settings',
                        onTap: () => context.push('/settings'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              // Editable details card
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 8),
                child: Text(
                  'PROFILE DETAILS',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: palette.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: palette.primaryFixed,
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primaryShadow.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppTextField(
                      controller: _nameController,
                      label: 'Display Name',
                      hintText: 'Your name',
                      fillColor: palette.surfaceContainerLow,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _bioController,
                      label: 'About / Bio',
                      hintText: 'Tell people about yourself...',
                      maxLines: 3,
                      pill: false,
                      fillColor: palette.surfaceContainerLow,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _phoneController,
                      label: 'Phone Number (verified)',
                      hintText: '+919876543210',
                      readOnly: true,
                      fillColor: palette.surfaceContainerLow,
                      suffixIcon: Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Phone number changes require OTP verification.',
                        style: context.textTheme.labelSmall?.copyWith(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      label: 'Save Changes',
                      trailingIcon: Icons.check_rounded,
                      isLoading: _saving,
                      onPressed: _saving ? null : _saveChanges,
                    ),
                  ],
                ),
              ),
              if (widget.asTab) ...[
                const SizedBox(height: 22),
                SharedMediaGrid(
                  onViewAll: () => context.push('/shared-content'),
                ),
              ],
            ],
          ),
          // Frosted Glass TopAppBar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.88,
              color: palette.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(
                  color: palette.primary.withValues(alpha: 0.12),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: topInset),
                child: SizedBox(
                  height: AppDimensions.topBarHeight,
                  child: Row(
                    children: [
                      if (!widget.asTab)
                        IconButton(
                          tooltip: 'Back',
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () {
                            if (context.canPop()) context.pop();
                          },
                        )
                      else
                        const SizedBox(width: 16),
                      Text(
                        widget.asTab ? 'Profile' : 'Edit Profile',
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: palette.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      if (widget.asTab)
                        IconButton(
                          tooltip: 'Settings',
                          icon: Icon(
                            Icons.settings_outlined,
                            color: palette.primary,
                          ),
                          onPressed: () => context.push('/settings'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickProfileAction extends StatelessWidget {
  const _QuickProfileAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.primaryFixed),
          ),
          child: Column(
            children: [
              Icon(icon, color: palette.primary, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: context.textTheme.labelSmall?.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
