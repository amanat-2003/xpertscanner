/// Represents a row in the public.users table.
class UserModel {
  final String id;
  final String userId;
  final String email;
  final String? username;
  final String? avatarUrl;
  final String authProvider;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserModel({
    required this.id,
    required this.userId,
    required this.email,
    this.username,
    this.avatarUrl,
    required this.authProvider,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      email: json['email'] as String,
      username: json['username'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      authProvider: json['auth_provider'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'email': email,
      'username': username,
      'avatar_url': avatarUrl,
      'auth_provider': authProvider,
    };
  }

  UserModel copyWith({String? username, String? avatarUrl}) {
    return UserModel(
      id: id,
      userId: userId,
      email: email,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      authProvider: authProvider,
      createdAt: createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
  }
}
