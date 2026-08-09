class ScanChat {
  final String id;
  final String scanId;
  final String userId;
  final DateTime createdAt;

  const ScanChat({
    required this.id,
    required this.scanId,
    required this.userId,
    required this.createdAt,
  });

  factory ScanChat.fromJson(Map<String, dynamic> json) {
    return ScanChat(
      id: json['id'] as String,
      scanId: json['scan_id'] as String,
      userId: json['user_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'id': id,
      'scan_id': scanId,
      'user_id': userId,
    };
  }
}
