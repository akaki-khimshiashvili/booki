// lib/features/ai_chat/data/chat_repository.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'chat_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatRepository {
  final _client = SupabaseConfig.client;

  Future<List<ChatConversationSummary>> fetchConversations() async {
    try {
      final data = await _client
          .from('chat_conversations')
          .select('id, title, updated_at')
          .order('updated_at', ascending: false);
      return (data as List)
          .map(
            (row) =>
                ChatConversationSummary.fromJson(row as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<List<StoredChatMessage>> fetchMessages(String conversationId) async {
    try {
      final data = await _client
          .from('chat_messages')
          .select('role, content')
          .eq('conversation_id', conversationId)
          .order('created_at');
      return (data as List)
          .map((row) => StoredChatMessage.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<void> deleteConversation(String conversationId) async {
    try {
      await _client
          .from('chat_conversations')
          .delete()
          .eq('id', conversationId);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<({String conversationId, String reply, List<RecommendedVenue> venues})>
  sendMessage({
    required String message,
    String? conversationId,
    required String languageCode,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'ai-chat',
        body: {
          'message': message,
          'languageCode': languageCode,
          if (conversationId != null) 'conversationId': conversationId,
        },
      );

      if (response.status != 200) {
        throw AppFailure('Failed to get a response. Please try again.');
      }

      final data = response.data as Map<String, dynamic>;
      final venuesJson = data['recommendedVenues'] as List<dynamic>? ?? [];

      return (
        conversationId: data['conversationId'] as String,
        reply: data['reply'] as String,
        venues: venuesJson
            .map((v) => RecommendedVenue.fromJson(v as Map<String, dynamic>))
            .toList(),
      );
    } catch (e) {
      throw AppFailure('Failed to reach Booki AI. Please try again.');
    }
  }
}
