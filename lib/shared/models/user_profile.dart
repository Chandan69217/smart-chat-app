import '../../core/constants/app_assets.dart';
import '../../core/utils/app_formatters.dart';

class UserProfile {
  const UserProfile({
    this.id,
    required this.name,
    required this.bio,
    required this.phone,
    this.avatarPath = AppAssets.alexanderThorne,
    this.status = PresenceStatus.online,
  });

  final String? id;
  final String name;
  final String bio;
  final String phone;
  final String avatarPath;
  final PresenceStatus status;

  /// True when the user has already customized their profile beyond the default.
  bool get hasCustomName =>
      name.trim().isNotEmpty && name.trim() != 'Candy User';

  UserProfile copyWith({
    String? id,
    String? name,
    String? bio,
    String? phone,
    String? avatarPath,
    PresenceStatus? status,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      bio: bio ?? this.bio,
      phone: phone ?? this.phone,
      avatarPath: avatarPath ?? this.avatarPath,
      status: status ?? this.status,
    );
  }
}
