import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../authentication/providers/auth_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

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
    final phone = _phoneController.text.trim();
    if (name.isEmpty) {
      showAppSnackBar(context, 'Display name cannot be empty', isError: true);
      return;
    }
    if (phone.isNotEmpty && phone.replaceAll(RegExp(r'\D'), '').length < 7) {
      showAppSnackBar(context, 'Enter a valid phone number', isError: true);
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
      context.pop();
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not update profile. Check phone number & connection.',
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

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Edit Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AppAvatar(
                    assetPath: _avatarPath,
                    initials: user.name.isNotEmpty ? user.name[0] : '?',
                    size: 112,
                    status: user.status,
                    borderColor: palette.primary,
                    borderWidth: 3,
                    showGlow: true,
                  ),
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: palette.accentBlendGradient,
                        border: Border.all(
                          color: palette.surfaceContainerLowest,
                          width: 2.5,
                        ),
                      ),
                      child: Icon(
                        Icons.camera_alt_rounded,
                        color: palette.onPrimary,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _pickPhoto,
              child: Text(
                'Change Photo',
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _nameController,
            label: 'Display Name',
            hintText: 'Your name',
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _bioController,
            label: 'About / Bio',
            hintText: 'Tell people about yourself...',
            maxLines: 3,
            pill: false,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _phoneController,
            label: 'Phone Number (verified)',
            hintText: '+919876543210',
            readOnly: true,
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              'Phone number changes require OTP verification and cannot be edited directly here.',
              style: context.textTheme.labelSmall?.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 28),
          AppButton(
            label: 'Save Changes',
            trailingIcon: Icons.check_rounded,
            isLoading: _saving,
            onPressed: _saving ? null : _saveChanges,
          ),
        ],
      ),
    );
  }
}
