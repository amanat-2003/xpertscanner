class ScanMessage {
  final String id;
  final String chatId;
  final String role; // 'user' or 'assistant'
  final String content;
  final DateTime createdAt;
  
  // UI only fields
  final bool isLoading;

  const ScanMessage({
    required this.id,
    required this.chatId,
    required this.role,
    required this.content,
    required this.createdAt,
    this.isLoading = false,
  });

  factory ScanMessage.fromJson(Map<String, dynamic> json) {
    return ScanMessage(
      id: json['id'] as String,
      chatId: json['chat_id'] as String,
      role: json['role'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'id': id,
      'chat_id': chatId,
      'role': role,
      'content': content,
    };
  }

  ScanMessage copyWith({
    String? content,
    bool? isLoading,
  }) {
    return ScanMessage(
      id: id,
      chatId: chatId,
      role: role,
      content: content ?? this.content,
      createdAt: createdAt,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
