import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../chats/providers/chats_provider.dart';
import '../../status/providers/status_provider.dart';
import '../models/contact.dart';

/// Live contacts backed by `/api/contacts/**` and native phonebook sync
/// via `flutter_contacts` + `PermissionService`.
class ContactsNotifier extends Notifier<List<Contact>> {
  @override
  List<Contact> build() => const [];

  void clearLocal() => state = const [];

  Future<void> loadFromCache() async {
    final cached = await ref.read(offlineCacheProvider).readList('contacts');
    if (cached != null && cached.isNotEmpty && state.isEmpty) {
      _applyServerList(cached);
    }
  }

  Future<void> refresh({String? query}) async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get(
          '/contacts',
          query: query != null && query.isNotEmpty ? {'q': query} : null,
        );
    final raw = json['contacts'] as List<dynamic>? ?? [];
    if (query == null || query.isEmpty) {
      ref.read(offlineCacheProvider).writeJson('contacts', raw);
    }
    _applyServerList(raw);
  }

  static String? _normalizeSyncPhone(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.startsWith('00')) {
      cleaned = '+${cleaned.substring(2)}';
    }
    // Strip leading zeros on local numbers (e.g. 09876543210 -> 9876543210).
    if (!cleaned.startsWith('+') && cleaned.startsWith('0')) {
      cleaned = cleaned.replaceFirst(RegExp(r'^0+'), '');
    }
    final digits = cleaned.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7 || digits.length > 15) return null;
    if (cleaned.startsWith('+91')) {
      return RegExp(r'^\+91[6-9]\d{9}$').hasMatch(cleaned) ? cleaned : null;
    }
    // For bare 10-digit Indian mobile numbers without +91, keep canonical +91 format.
    if (!cleaned.startsWith('+') &&
        digits.length == 10 &&
        RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      return '+91$digits';
    }
    return RegExp(r'^\+?[1-9]\d{6,14}$').hasMatch(cleaned) ? cleaned : null;
  }

  /// Requests OS Contacts permission (both `permission_handler` and
  /// `flutter_contacts` so Android OEMs stay in sync), reads saved numbers,
  /// deduplicates/validates them, and syncs with `POST /api/contacts/sync`.
  Future<({int registered, int invite, bool permissionDenied})>
      syncPhoneContacts(BuildContext context) async {
    final granted = await PermissionService.requestContacts(context);
    if (!granted) {
      return (registered: 0, invite: 0, permissionDenied: true);
    }

    // Explicitly align flutter_contacts' own permission state (Android 13+/OEMs).
    final pluginGranted =
        await fc.FlutterContacts.requestPermission(readonly: true);
    if (!pluginGranted) {
      return (registered: 0, invite: 0, permissionDenied: true);
    }

    final deviceContacts = await fc.FlutterContacts.getContacts(
      withProperties: true,
    );

    final seenPhones = <String>{};
    final payload = <Map<String, String>>[];
    final localFallback = <Contact>[];

    for (final dc in deviceContacts) {
      if (dc.phones.isEmpty) continue;
      for (final p in dc.phones) {
        final phone = _normalizeSyncPhone(p.number);
        if (phone == null || !seenPhones.add(phone)) continue;
        final name =
            dc.displayName.trim().isEmpty ? phone : dc.displayName.trim();
        payload.add({'name': name, 'phone': phone});
        localFallback.add(
          Contact(
            id: phone,
            name: name,
            avatarPath: '',
            phone: phone,
            status: PresenceStatus.offline,
            isRegistered: false,
            about: 'Not on Candy yet',
          ),
        );
        if (payload.length >= 2000) break;
      }
      if (payload.length >= 2000) break;
    }

    if (ref.read(authTokenProvider) != null && payload.isNotEmpty) {
      final res = await ref.read(apiClientProvider).post(
        '/contacts/sync',
        body: {'contacts': payload},
      );
      final syncedRaw = res['contacts'] as List<dynamic>? ?? [];
      ref.read(offlineCacheProvider).writeJson('contacts', syncedRaw);
      _applyServerList(syncedRaw);
      // Immediately refresh chats & statuses so saved phonebook names and
      // mutual WhatsApp status visibility update everywhere right away.
      await Future.wait([
        ref.read(chatsProvider.notifier).refresh().catchError((_) {}),
        ref.read(statusProvider.notifier).refresh().catchError((_) {}),
      ]);
      return (
        registered: (res['registeredCount'] as num?)?.toInt() ?? 0,
        invite: (res['inviteCount'] as num?)?.toInt() ?? 0,
        permissionDenied: false,
      );
    }

    state = localFallback;
    return (
      registered: 0,
      invite: localFallback.length,
      permissionDenied: false,
    );
  }

  Future<void> inviteContact(String phone) async {
    if (ref.read(authTokenProvider) == null) return;
    await ref.read(apiClientProvider).post(
      '/contacts/invite',
      body: {'phone': phone},
    );
  }

  /// Saves a contact to the device's native phonebook (`READ_CONTACTS` /
  /// `WRITE_CONTACTS`). Returns `true` when written successfully.
  Future<bool> saveToPhoneContacts({
    BuildContext? context,
    required String name,
    required String phone,
    String about = '',
  }) async {
    try {
      if (context != null && context.mounted) {
        final granted = await PermissionService.requestContacts(
          context,
          writeAccess: true,
        );
        if (!granted) return false;
      }
      final pluginGranted =
          await fc.FlutterContacts.requestPermission(readonly: false);
      if (!pluginGranted) return false;

      final parts = name
          .trim()
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .toList();
      final firstName = parts.isEmpty ? name.trim() : parts.first;
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
      final normalizedPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');

      final deviceContact = fc.Contact()
        ..name = fc.Name(first: firstName, last: lastName)
        ..phones = [fc.Phone(normalizedPhone, label: fc.PhoneLabel.mobile)]
        ..notes = [
          if (about.trim().isNotEmpty) fc.Note(about.trim()),
        ];

      await deviceContact.insert();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Adds a new contact to the Candy backend (and optionally saves it straight
  /// into the user's native phone contacts app).
  Future<({bool savedToPhone, bool savedToServer})> addContact({
    BuildContext? context,
    required String name,
    required String phone,
    String about = 'Hey there! I am using Candy Messenger.',
    bool saveToDevice = true,
  }) async {
    final trimmedName = name.trim();
    final cleanedPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (trimmedName.isEmpty || cleanedPhone.isEmpty) {
      return (savedToPhone: false, savedToServer: false);
    }

    var savedToPhone = false;
    if (saveToDevice) {
      savedToPhone = await saveToPhoneContacts(
        context: context,
        name: trimmedName,
        phone: cleanedPhone,
        about: about,
      );
    }

    var savedToServer = false;
    if (ref.read(authTokenProvider) != null) {
      await ref.read(apiClientProvider).post('/contacts', body: {
        'name': trimmedName,
        'phone': cleanedPhone,
        'about': about.trim().isEmpty
            ? 'Hey there! I am using Candy Messenger.'
            : about.trim(),
      });
      await refresh();
      await Future.wait([
        ref.read(chatsProvider.notifier).refresh().catchError((_) {}),
        ref.read(statusProvider.notifier).refresh().catchError((_) {}),
      ]);
      savedToServer = true;
    } else {
      final id =
          trimmedName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
      state = [
        ...state.where((c) => c.phone != cleanedPhone),
        Contact(
          id: id,
          name: trimmedName,
          avatarPath: '',
          status: PresenceStatus.offline,
          phone: cleanedPhone,
          about: about.trim().isEmpty
              ? 'Hey there! I am using Candy Messenger.'
              : about.trim(),
          isRegistered: false,
        ),
      ];
    }

    return (savedToPhone: savedToPhone, savedToServer: savedToServer);
  }

  void _applyServerList(List<dynamic> raw) {
    final blocked = <String>{};
    final parsed = raw.map((e) {
      final m = e as Map<String, dynamic>;
      final target = m['targetUser'] as Map<String, dynamic>?;
      final id = m['id'] as String;
      final isReg = (m['isRegistered'] as bool?) ?? (target != null);
      if (m['isBlocked'] as bool? ?? false) blocked.add(id);
      final status = _parseStatus(target?['status'] as String?);
      final lastSeenRaw = target?['lastSeenAt'] as String?;
      final lastSeenAt =
          lastSeenRaw != null ? DateTime.tryParse(lastSeenRaw)?.toLocal() : null;
      final presenceHidden = target?['presenceHidden'] as bool? ?? false;
      return Contact(
        id: id,
        name: m['name'] as String? ?? 'Contact',
        avatarPath: (m['avatarUrl'] ?? target?['avatarUrl'] ?? '') as String,
        targetUserId: target?['id'] as String?,
        isRegistered: isReg,
        status: status,
        phone: m['phone'] as String? ?? '',
        about: (target?['bio'] ?? m['about'] ?? '') as String,
        lastSeen: isReg
            ? formatLastSeen(
                status,
                lastSeenAt,
                presenceHidden: presenceHidden,
              )
            : 'Invite to Candy',
        isPinned: m['isPinned'] as bool? ?? false,
      );
    }).toList();

    state = parsed;
    ref.read(blockedContactsProvider.notifier).setAll(blocked);
  }

  PresenceStatus _parseStatus(String? raw) => switch (raw) {
        'ONLINE' => PresenceStatus.online,
        'AWAY' => PresenceStatus.away,
        'BUSY' => PresenceStatus.busy,
        _ => PresenceStatus.offline,
      };
}

final contactsProvider = NotifierProvider<ContactsNotifier, List<Contact>>(
  ContactsNotifier.new,
);

/// Global set of blocked contact IDs synced with `/api/contacts/:id/block`.
class BlockedContactsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void setAll(Set<String> ids) => state = ids;

  bool isBlocked(String id) => state.contains(id);

  void toggleBlock(String id) {
    final next = Set<String>.from(state);
    final nowBlocked = next.add(id);
    if (!nowBlocked) next.remove(id);
    state = next;

    if (ref.read(authTokenProvider) != null) {
      final api = ref.read(apiClientProvider);
      if (nowBlocked) {
        api.post('/contacts/$id/block').catchError((_) => <String, dynamic>{});
      } else {
        api
            .delete('/contacts/$id/block')
            .catchError((_) => <String, dynamic>{});
      }
    }
  }

  void unblock(String id) {
    final next = Set<String>.from(state)..remove(id);
    state = next;
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .delete('/contacts/$id/block')
          .catchError((_) => <String, dynamic>{});
    }
  }
}

final blockedContactsProvider =
    NotifierProvider<BlockedContactsNotifier, Set<String>>(
  BlockedContactsNotifier.new,
);

class ContactSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String value) => state = value;
}

final contactSearchProvider = NotifierProvider<ContactSearchNotifier, String>(
  ContactSearchNotifier.new,
);

class ActiveLetterNotifier extends Notifier<String> {
  @override
  String build() => 'A';

  void setLetter(String letter) => state = letter;
}

final activeLetterProvider = NotifierProvider<ActiveLetterNotifier, String>(
  ActiveLetterNotifier.new,
);
