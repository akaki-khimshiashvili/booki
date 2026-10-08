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
          .select('role, content, recommended_venue_ids, had_suggested_seat')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
      return (data as List)
          .map((row) => StoredChatMessage.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Every bookable table at a venue as (seat types, capacity), so the
  /// booking form only offers seating the venue really has for the party.
  Future<List<BookableSeatShape>> fetchVenueSeatShapes(String venueId) async {
    try {
      final data = await _client
          .from('seats')
          .select('seat_type, capacity_min, capacity_max')
          .eq('venue_id', venueId)
          .eq('is_bookable', true);
      return [
        for (final row in (data as List).cast<Map<String, dynamic>>())
          BookableSeatShape(
            types: {
              ...(row['seat_type'] as List? ?? const []).whereType<String>(),
            },
            capacityMin: (row['capacity_min'] as num?)?.toInt() ?? 1,
            capacityMax: (row['capacity_max'] as num?)?.toInt() ?? 99,
          ),
      ];
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Records the diner's "How is Booki AI doing?" answer for a conversation
  /// ('bad' | 'fine' | 'great'). One rating per conversation — voting again
  /// replaces it.
  Future<void> rateConversation({
    required String conversationId,
    required String rating,
    required int userMessageCount,
  }) async {
    try {
      await _client.from('ai_chat_ratings').upsert({
        'conversation_id': conversationId,
        'rating': rating,
        'user_message_count': userMessageCount,
      }, onConflict: 'conversation_id');
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Whether this conversation was already rated, so reopening it from
  /// history never asks twice.
  Future<bool> hasRatedConversation(String conversationId) async {
    try {
      final data = await _client
          .from('ai_chat_ratings')
          .select('id')
          .eq('conversation_id', conversationId)
          .limit(1);
      return (data as List).isNotEmpty;
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Reconstructs venue cards for previously recommended venues (used when
  /// reopening a chat from history, where only the venue ids are stored).
  Future<List<RecommendedVenue>> fetchVenuesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      final venuesData = await _client
          .from('venues')
          .select('id, title')
          .inFilter('id', ids);
      final mediaData = await _client
          .from('media')
          .select('venue_id, storage_path')
          .inFilter('venue_id', ids)
          .eq('is_cover', true);
      final coordsData = await _client.rpc(
        'get_venues_coordinates_batch',
        params: {'p_venue_ids': ids},
      );

      final venuesById = {
        for (final v in (venuesData as List).cast<Map<String, dynamic>>())
          v['id'] as String: v,
      };
      final mediaByVenueId = {
        for (final m in (mediaData as List).cast<Map<String, dynamic>>())
          m['venue_id'] as String: m['storage_path'] as String?,
      };
      final coordsByVenueId = {
        for (final c in (coordsData as List).cast<Map<String, dynamic>>())
          c['venue_id'] as String: c,
      };

      return ids
          .map((id) => venuesById[id])
          .whereType<Map<String, dynamic>>()
          .map((v) {
            final id = v['id'] as String;
            final coords = coordsByVenueId[id];
            return RecommendedVenue(
              id: id,
              title: v['title'] as String? ?? '',
              coverImagePath: mediaByVenueId[id],
              latitude: (coords?['latitude'] as num?)?.toDouble(),
              longitude: (coords?['longitude'] as num?)?.toDouble(),
            );
          })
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

  Future<
    ({
      String conversationId,
      String reply,
      List<RecommendedVenue> venues,
      SuggestedSeatInfo? suggestedSeat,
      SeatMapLink? seatMap,
      ChatBookingDraft? bookingDraft,
    })
  >
  sendMessage({
    required String message,
    String? conversationId,
    required String languageCode,
    // Caps how many venues the backend's broad semantic search hands
    // back (it defaults to 3). The randomizer passes 1 here — a random
    // pick should read as one confident answer, not a padded-out
    // recommendation list. Left null for normal typed messages.
    int? maxResults,
    // Set when the message came from the booking form (tapping Book on a
    // suggested venue): the backend checks a table with exactly these
    // values instead of re-reading them from the message text.
    Map<String, dynamic>? bookingRequest,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'ai-chat',
        body: {
          'message': message,
          'languageCode': languageCode,
          'conversationId': ?conversationId,
          'maxResults': ?maxResults,
          'bookingRequest': ?bookingRequest,
        },
      );

      if (response.status != 200) {
        throw AppFailure('Failed to get a response. Please try again.');
      }

      final data = response.data as Map<String, dynamic>;
      final venuesJson = data['recommendedVenues'] as List<dynamic>? ?? [];
      final suggestedSeatJson = data['suggestedSeat'] as Map<String, dynamic>?;
      final seatMapJson = data['seatMap'] as Map<String, dynamic>?;
      final bookingDraftJson = data['bookingDraft'] as Map<String, dynamic>?;

      return (
        conversationId: data['conversationId'] as String,
        reply: data['reply'] as String,
        venues: venuesJson
            .map((v) => RecommendedVenue.fromJson(v as Map<String, dynamic>))
            .toList(),
        suggestedSeat: suggestedSeatJson != null
            ? SuggestedSeatInfo.fromJson(suggestedSeatJson)
            : null,
        seatMap: seatMapJson != null ? SeatMapLink.fromJson(seatMapJson) : null,
        bookingDraft: bookingDraftJson != null
            ? ChatBookingDraft.fromJson(bookingDraftJson)
            : null,
      );
    } catch (e) {
      throw AppFailure('Failed to reach Booki AI. Please try again.');
    }
  }
}
