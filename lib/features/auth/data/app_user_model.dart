/// Mirrors public.users in Supabase. Pure value type.
class AppUser {
  const AppUser({
    required this.userId,
    this.username,
    this.fullName,
    this.email,
    this.avatarUrl,
  });

  final String userId;
  final String? username;
  final String? fullName;
  final String? email;
  final String? avatarUrl;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      userId: json['user_id'] as String,
      username: json['username'] as String?,
      fullName: json['full_name'] as String?,
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        if (username != null) 'username': username,
        if (fullName != null) 'full_name': fullName,
        if (email != null) 'email': email,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      };

  AppUser copyWith({
    String? username,
    String? fullName,
    String? email,
    String? avatarUrl,
  }) {
    return AppUser(
      userId: userId,
      username: username ?? this.username,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
