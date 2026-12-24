import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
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

  Future<void> refresh({String? query}) async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get(
          '/contacts',
          query: query != null && query.isNotEmpty ? {'q': query} : null,
        );
    _applyServerList(json['contacts'] as List<dynamic>? ?? []);
  }

  /// Requests OS Contacts permission, reads saved numbers from the device,
  /// and syncs with `POST /api/contacts/sync` to separate:
  /// - Registered users ("On Candy" -> direct chat, call, group add)
  /// - Unregistered numbers ("Invite to Candy" -> dummy SMS invite)
  Future<({int registered, int invite})> syncPhoneContacts(
    BuildContext context,
  ) async {
    final granted = await PermissionService.requestContacts(context);
    if (!granted) return (registered: 0, invite: 0);

    final deviceContacts = await fc.FlutterContacts.getContacts(
      withProperties: true,
    );

    final payload = <Map<String, String>>[];
    final localFallback = <Contact>[];

    for (final dc in deviceContacts) {
      if (dc.phones.isEmpty) continue;
      final phone = dc.phones.first.number.replaceAll(RegExp(r'[^\d+]'), '');
      if (phone.length < 7) continue;
      final name = dc.displayName.trim().isEmpty ? phone : dc.displayName.trim();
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
    }

    if (ref.read(authTokenProvider) != null && payload.isNotEmpty) {
      final res = await ref.read(apiClientProvider).post(
        '/contacts/sync',
        body: {'contacts': payload},
      );
      _applyServerList(res['contacts'] as List<dynamic>? ?? []);
      // Immediately refresh chats & statuses so saved phonebook names and
      // mutual WhatsApp status visibility update everywhere right away.
      await Future.wait([
        ref.read(chatsProvider.notifier).refresh().catchError((_) {}),
        ref.read(statusProvider.notifier).refresh().catchError((_) {}),
      ]);
      return (
        registered: (res['registeredCount'] as num?)?.toInt() ?? 0,
        invite: (res['inviteCount'] as num?)?.toInt() ?? 0,
      );
    }

    state = localFallback;
    return (registered: 0, invite: localFallback.length);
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
        final granted = await PermissionService.requestContacts(context);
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
      return Contact(
        id: id,
        name: m['name'] as String? ?? 'Contact',
        avatarPath: (m['avatarUrl'] ?? target?['avatarUrl'] ?? '') as String,
        targetUserId: target?['id'] as String?,
        isRegistered: isReg,
        status: status,
        phone: m['phone'] as String? ?? '',
        about: (target?['bio'] ?? m['about'] ?? '') as String,
        lastSeen: isReg ? status.label : 'Invite to Candy',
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
