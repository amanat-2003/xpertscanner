/// Represents a row in the folders Supabase table.
class FolderModel {
  final String id;
  final String folderName;
  final String userId;
  final DateTime createdAt;

  const FolderModel({
    required this.id,
    required this.folderName,
    required this.userId,
    required this.createdAt,
  });

  factory FolderModel.fromJson(Map<String, dynamic> json) {
    return FolderModel(
      id: json['id'] as String,
      folderName: json['folder_name'] as String,
      userId: json['user_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
    );
  }

  FolderModel copyWith({String? folderName}) {
    return FolderModel(
      id: id,
      folderName: folderName ?? this.folderName,
      userId: userId,
      createdAt: createdAt,
    );
  }
}
