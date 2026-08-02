// lib/features/ai_chat/data/chat_models.dart
import '../../../core/config/supabase_config.dart';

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
  final List<String> recommendedVenueIds;

  StoredChatMessage({
    required this.role,
    required this.content,
    this.recommendedVenueIds = const [],
  });

  factory StoredChatMessage.fromJson(Map<String, dynamic> json) {
    return StoredChatMessage(
      role: json['role'] as String,
      content: json['content'] as String,
      recommendedVenueIds:
          (json['recommended_venue_ids'] as List<dynamic>?)
              ?.cast<String>() ??
          const [],
    );
  }

  bool get isUser => role == 'user';
}

class RecommendedVenue {
  final String id;
  final String title;
  final String? coverImagePath;
  final double? latitude;
  final double? longitude;

  RecommendedVenue({
    required this.id,
    required this.title,
    this.coverImagePath,
    this.latitude,
    this.longitude,
  });

  factory RecommendedVenue.fromJson(Map<String, dynamic> json) {
    return RecommendedVenue(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      coverImagePath: json['coverImagePath'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  String? get coverImageUrl {
    if (coverImagePath == null) return null;
    return SupabaseConfig.client.storage
        .from('venue-media')
        .getPublicUrl(coverImagePath!);
  }
}
