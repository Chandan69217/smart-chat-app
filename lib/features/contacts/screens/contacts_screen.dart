import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/phone_validator.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../authentication/widgets/country_code_picker_sheet.dart';
import '../../chats/providers/chats_provider.dart';
import '../models/contact.dart';
import '../providers/contacts_provider.dart';
import '../widgets/contact_list_tile.dart';
import '../widgets/pinned_contacts_row.dart';

/// Directory separating saved phonebook contacts into:
/// - **On Candy**: direct chat, audio/video call, group add, profile
/// - **Invite to Candy**: one-tap dummy SMS invite
class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _syncing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _syncDeviceContacts() async {
    setState(() => _syncing = true);
    try {
      final result =
          await ref.read(contactsProvider.notifier).syncPhoneContacts(context);
      if (!mounted) return;
      if (result.permissionDenied) {
        showAppSnackBar(
          context,
          'Contacts permission is required to sync your phonebook.',
          isError: true,
        );
        return;
      }
      showAppSnackBar(
        context,
        'Synced! ${result.registered} on Candy · ${result.invite} to invite',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not sync contacts. Please check permissions and retry.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _sendInvite(Contact contact) async {
    try {
      await ref.read(contactsProvider.notifier).inviteContact(contact.phone);
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Invite SMS sent to ${contact.name} (dummy SMS)',
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not send invite right now.',
        isError: true,
      );
    }
  }

  void _showAddContactSheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final aboutCtrl = TextEditingController();
    final palette = context.palette;
    var countryCode = '+91'; // Default to India
    var saveToPhone = true;
    var saving = false;
    var phoneTouched = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final rawDigits = phoneCtrl.text.trim();
          final maxLen = PhoneValidator.maxLengthForCode(countryCode);
          final isPhoneValid = PhoneValidator.isValid(countryCode, rawDigits);
          final phoneError = phoneTouched && !isPhoneValid
              ? PhoneValidator.errorMessage(countryCode, rawDigits)
              : null;
          final flag = kCountryCodes
              .firstWhere(
                (c) => c.dialCode == countryCode,
                orElse: () => kCountryCodes.first,
              )
              .flag;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Text(
                    'New Contact',
                    style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: nameCtrl,
                  label: 'Full Name',
                  hintText: 'e.g., Maya Lin',
                  fillColor: palette.surfaceContainerLow,
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 6),
                  child: Text(
                    'Phone Number',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          color: palette.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: phoneError != null
                          ? palette.error
                          : palette.outlineVariant.withValues(alpha: 0.55),
                      width: phoneError != null ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: saving
                            ? null
                            : () async {
                                final picked = await showCountryCodePicker(
                                  ctx,
                                  countryCode,
                                );
                                if (picked == null) return;
                                setSheetState(() {
                                  countryCode = picked;
                                  final newMax =
                                      PhoneValidator.maxLengthForCode(picked);
                                  if (phoneCtrl.text.length > newMax) {
                                    phoneCtrl.text =
                                        phoneCtrl.text.substring(0, newMax);
                                  }
                                });
                              },
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: palette.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(flag, style: const TextStyle(fontSize: 16)),
                              const SizedBox(width: 5),
                              Text(
                                countryCode,
                                style: TextStyle(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: palette.onSurfaceVariant,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(maxLen),
                          ],
                          onChanged: (_) =>
                              setSheetState(() => phoneTouched = true),
                          style: TextStyle(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: 0.4,
                          ),
                          decoration: InputDecoration(
                            filled: false,
                            hintText: countryCode == '+91'
                                ? '9876543210'
                                : 'Phone number',
                            hintStyle: TextStyle(
                              color: palette.outlineVariant,
                              fontWeight: FontWeight.w500,
                            ),
                            suffixIcon: isPhoneValid
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: palette.online,
                                    size: 18,
                                  )
                                : null,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (phoneError != null) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      phoneError,
                      style: TextStyle(
                        color: palette.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                AppTextField(
                  controller: aboutCtrl,
                  label: 'About / Bio',
                  hintText: 'Hey there! I am using Candy.',
                  fillColor: palette.surfaceContainerLow,
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Save to phone contacts'),
                  subtitle: const Text(
                    'Also stores this contact in your device address book',
                  ),
                  value: saveToPhone,
                  activeTrackColor: palette.primary,
                  onChanged: saving
                      ? null
                      : (val) => setSheetState(() => saveToPhone = val),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Save Contact',
                  isLoading: saving,
                  onPressed: saving
                      ? null
                      : () async {
                          final name = nameCtrl.text.trim();
                          final digits = phoneCtrl.text.trim();
                          setSheetState(() => phoneTouched = true);
                          if (name.isEmpty) {
                            showAppSnackBar(
                              context,
                              'Enter a contact name',
                              isError: true,
                            );
                            return;
                          }
                          final err =
                              PhoneValidator.errorMessage(countryCode, digits);
                          if (err != null) {
                            showAppSnackBar(context, err, isError: true);
                            return;
                          }
                          final fullPhone = '$countryCode$digits';
                          setSheetState(() => saving = true);
                          try {
                            final result = await ref
                                .read(contactsProvider.notifier)
                                .addContact(
                                  context: context,
                                  name: name,
                                  phone: fullPhone,
                                  about: aboutCtrl.text,
                                  saveToDevice: saveToPhone,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (!mounted) return;
                            final msg = switch (
                                (result.savedToPhone, saveToPhone)) {
                              (true, true) =>
                                'Saved $name ($fullPhone) to phone contacts & Candy',
                              (false, true) =>
                                'Saved $name to Candy (phonebook permission unavailable)',
                              _ => 'Added $name ($fullPhone) to Candy Contacts',
                            };
                            showAppSnackBar(context, msg);
                          } catch (_) {
                            setSheetState(() => saving = false);
                            if (mounted) {
                              showAppSnackBar(
                                context,
                                'Could not save contact. Check phone number & connection.',
                                isError: true,
                              );
                            }
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final allContacts = ref.watch(contactsProvider);
    final query = ref.watch(contactSearchProvider).trim().toLowerCase();
    final topInset = MediaQuery.paddingOf(context).top;

    final matches = allContacts
        .where(
          (c) =>
              query.isEmpty ||
              c.name.toLowerCase().contains(query) ||
              c.phone.toLowerCase().contains(query),
        )
        .toList();

    final pinned = matches.where((c) => c.isPinned && c.isRegistered).toList();
    final onCandy = matches.where((c) => c.isRegistered).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final toInvite = matches.where((c) => !c.isRegistered).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return Scaffold(
      backgroundColor: palette.background,
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddContactSheet,
        tooltip: 'Add contact',
        child: const Icon(Icons.person_add_rounded, size: 22),
      ),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: topInset + AppDimensions.topBarHeight + 8,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.marginMain,
                    6,
                    AppDimensions.marginMain,
                    12,
                  ),
                  child: AppSearchBar(
                    controller: _searchController,
                    hintText: 'Search contacts or phone',
                    onChanged: (value) =>
                        ref.read(contactSearchProvider.notifier).update(value),
                  ),
                ),
              ),
              // Sync phone contacts banner
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Material(
                    color: palette.primaryFixed.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _syncing ? null : _syncDeviceContacts,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.sync_rounded,
                              color: palette.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _syncing
                                    ? 'Syncing saved phone contacts...'
                                    : 'Sync phone contacts to find friends on Candy',
                                style: context.textTheme.labelMedium?.copyWith(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_syncing)
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.primary,
                                ),
                              )
                            else
                              Icon(
                                Icons.chevron_right_rounded,
                                color: palette.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (query.isEmpty && pinned.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: PinnedContactsRow(
                      contacts: pinned,
                      onContactTap: (c) => context.push('/contacts/${c.id}'),
                      onAddTap: _showAddContactSheet,
                    ),
                  ),
                ),
              // ON CANDY section (direct chat / call / profile)
              if (onCandy.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Container(
                    color: palette.surfaceContainerLow,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.marginMain,
                      vertical: 6,
                    ),
                    child: Text(
                      'CONTACTS ON CANDY (${onCandy.length})',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: palette.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: onCandy.length,
                  itemBuilder: (context, index) {
                    final contact = onCandy[index];
                    return ContactListTile(
                      contact: contact,
                      onTap: () {
                        final t = ref
                            .read(chatsProvider.notifier)
                            .ensureThreadForContact(
                              id: contact.id,
                              name: contact.name,
                              avatarPath: contact.avatarPath,
                              status: contact.status,
                            );
                        context.push('/chats/${t.id}');
                      },
                    );
                  },
                ),
              ],
              // INVITE TO CANDY section (unregistered saved numbers)
              if (toInvite.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Container(
                    color: palette.surfaceContainerLow,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.marginMain,
                      vertical: 6,
                    ),
                    child: Text(
                      'INVITE TO CANDY (${toInvite.length})',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: palette.secondary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: toInvite.length,
                  itemBuilder: (context, index) {
                    final contact = toInvite[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.marginMain,
                        vertical: 4,
                      ),
                      leading: AppAvatar(
                        assetPath: contact.avatarPath,
                        initials: contact.name[0],
                        size: 46,
                      ),
                      title: Text(
                        contact.name,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        contact.phone,
                        style: context.textTheme.labelSmall,
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => _sendInvite(contact),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.secondaryContainer,
                          foregroundColor: palette.secondary,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Invite',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (onCandy.isEmpty && toInvite.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No contacts synced yet. Tap "Sync phone contacts" above or add a contact manually.',
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 116)),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.85,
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
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: palette.primary,
                          ),
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/chats');
                            }
                          },
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Contacts',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Sync phone contacts',
                          icon: Icon(
                            Icons.sync_rounded,
                            color: palette.primary,
                          ),
                          onPressed: _syncing ? null : _syncDeviceContacts,
                        ),
                        IconButton(
                          tooltip: 'Add contact',
                          icon: Icon(
                            Icons.person_add_outlined,
                            color: palette.primary,
                          ),
                          onPressed: _showAddContactSheet,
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
    );
  }
}
