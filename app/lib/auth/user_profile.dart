/// Public profile data returned by the RongYin account API.
///
/// Authentication secrets, email addresses, access tokens, and authorization
/// roles deliberately do not belong in this model. Those values are handled
/// by dedicated services and must never be exposed as public profile fields.
class RongYinUserProfile {
  RongYinUserProfile({
    required this.userId,
    required this.username,
    required this.displayName,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.avatarUrl,
    this.bio = '',
  })  : createdAtUtc = createdAt.toUtc(),
        updatedAtUtc = updatedAt.toUtc() {
    _validate();
  }

  final String userId;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String bio;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  void _validate() {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(userId)) {
      throw const FormatException('用户 ID 格式无效。');
    }
    if (!RegExp(r'^[A-Za-z0-9_]{3,24}$').hasMatch(username)) {
      throw const FormatException('用户名须为 3 至 24 位字母、数字或下划线。');
    }
    final normalizedName = displayName.trim();
    if (normalizedName.isEmpty || normalizedName.runes.length > 32) {
      throw const FormatException('显示名称不能为空，且最多 32 个字符。');
    }
    if (bio.runes.length > 160) {
      throw const FormatException('个人简介最多 160 个字符。');
    }
    final avatar = avatarUrl;
    if (avatar != null && avatar.isNotEmpty) {
      final uri = Uri.tryParse(avatar);
      if (uri == null ||
          uri.scheme != 'https' ||
          !uri.hasAuthority ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException('头像地址必须是有效的 HTTPS 地址。');
      }
    }
    if (updatedAtUtc.isBefore(createdAtUtc)) {
      throw const FormatException('资料更新时间不能早于账号创建时间。');
    }
  }

  Map<String, Object?> toJson() => {
        'user_id': userId,
        'username': username,
        'display_name': displayName.trim(),
        'avatar_url': avatarUrl,
        'bio': bio,
        'created_at': createdAtUtc.toIso8601String(),
        'updated_at': updatedAtUtc.toIso8601String(),
      };

  factory RongYinUserProfile.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.tryParse(json['created_at'] as String? ?? '');
    final updatedAt = DateTime.tryParse(json['updated_at'] as String? ?? '');
    if (createdAt == null || updatedAt == null) {
      throw const FormatException('账号资料缺少有效的时间字段。');
    }
    return RongYinUserProfile(
      userId: json['user_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String? ?? '',
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
