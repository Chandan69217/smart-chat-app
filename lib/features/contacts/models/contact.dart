import '../../../core/utils/app_formatters.dart';

class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.avatarPath,
    required this.status,
    this.targetUserId,
    this.isRegistered = false,
    this.phone = '',
    this.about = 'Hey there! I am using Candy Messenger.',
    this.lastSeen = 'Offline',
    this.isPinned = false,
  });

  final String id;
  final String name;
  final String avatarPath;
  final PresenceStatus status;
  final String? targetUserId;

  /// True when this saved phone number has a registered Candy Messenger account.
  /// False entries show an "Invite" button instead of direct chat/group add.
  final bool isRegistered;
  final String phone;
  final String about;
  final String lastSeen;
  final bool isPinned;

  String get firstName => name.split(' ').first;
  String get sectionLetter => name.isEmpty ? '#' : name[0].toUpperCase();
}
