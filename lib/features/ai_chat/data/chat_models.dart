// lib/features/ai_chat/data/chat_models.dart
class ChatConversationSummary {
  final String id;
  final String title;
  final DateTime updatedAt;

  ChatConversationSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
  });

  factory ChatConversationSummary.fromJson(Map<String, dynamic> json) {
    return ChatConversationSummary(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'New chat',
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class StoredChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;

  StoredChatMessage({required this.role, required this.content});

  factory StoredChatMessage.fromJson(Map<String, dynamic> json) {
    return StoredChatMessage(
      role: json['role'] as String,
      content: json['content'] as String,
    );
  }

  bool get isUser => role == 'user';
}
