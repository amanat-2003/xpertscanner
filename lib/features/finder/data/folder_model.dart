/// Mirrors public.folders. Display name doubles as the on-disk directory.
class Folder {
  const Folder({
    required this.folderId,
    required this.userId,
    required this.displayName,
    required this.createdAt,
  });

  final String folderId;
  final String userId;
  final String displayName;
  final DateTime createdAt;

  factory Folder.fromJson(Map<String, dynamic> json) {
    return Folder(
      folderId: json['folder_id'] as String,
      userId: json['user_id'] as String,
      displayName: json['display_name'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
