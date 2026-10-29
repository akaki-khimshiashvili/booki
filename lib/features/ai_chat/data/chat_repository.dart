// lib/features/ai_chat/data/chat_repository.dart
import '../../../core/cache/disk_cache.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'chat_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatRepository {
  final _client = SupabaseConfig.client;

  // Chat history is the diner's own data: saved on the device under their
  // user id, and wiped on sign-out (see DiskCache.clearUserData).
  static String _conversationsKey(String userId) =>
      '${DiskCache.userPrefix}${userId}_chats';
  static String _conversationKey(String userId, String conversationId) =>
      '${DiskCache.userPrefix}${userId}_chat_$conversationId';

  /// The database keeps each diner's 10 most recently used chats and
  /// archives the rest (see migration keep_last_10_chats); the device
  /// keeps the same 10.
  static const maxSavedChats = 10;

  // Users whose chat list has been checked with the server since the app
  // started. After that the saved list is trusted until a chat changes
  // (conversationChanged) — another device's new chats show up on the
  // next launch.
  final _listSyncedUsers = <String>{};

  Future<Object?> _conversationsRaw() async {
    try {
      return await _client
          .from('chat_conversations')
          .select('id, title, updated_at')
          .order('updated_at', ascending: false)
          .limit(maxSavedChats);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  static List<ChatConversationSummary> _parseConversations(Object? data) =>
      (data as List)
          .map(
            (row) =>
                ChatConversationSummary.fromJson(row as Map<String, dynamic>),
          )
          .toList();

  Future<List<ChatConversationSummary>> fetchConversations() async =>
      _parseConversations(await _conversationsRaw());

  /// The diner's past conversations: the saved list, checked with the
  /// server once per app launch and again after a chat changes. Each
  /// check also deletes the saved copy of any chat that's no longer in
  /// the list (archived as the 11th, or deleted on another device).
  Stream<List<ChatConversationSummary>> watchConversations(String userId) =>
      cachedQuery(
        key: _conversationsKey(userId),
        refresh: !_listSyncedUsers.contains(userId),
        fetch: () async {
          final raw = await _conversationsRaw();
          _listSyncedUsers.add(userId);
          await DiskCache.removePrefix(
            _conversationKey(userId, ''),
            except: [
              for (final c in _parseConversations(raw))
                _conversationKey(userId, c.id),
            ],
          );
          return raw;
        },
        parse: _parseConversations,
      );

  /// Call after a message is sent in [conversationId] (new or existing):
  /// its saved copy is out of date, and the list's order/titles may be.
  /// Dropping the copy means the next open fetches it once, then it's
  /// served from the device again.
  Future<void> conversationChanged(String userId, String conversationId) {
    _listSyncedUsers.remove(userId);
    return forgetConversation(userId, conversationId);
  }

  /// Drops the saved conversation list, so the next load is fresh — used
  /// after a delete, so the removed chat doesn't flash back from it.
  Future<void> forgetConversations(String userId) =>
      DiskCache.remove(_conversationsKey(userId));

  Future<Object?> _messagesRaw(String conversationId) async {
    try {
      return await _client
          .from('chat_messages')
          .select('role, content, recommended_venue_ids, had_suggested_seat')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  static List<StoredChatMessage> _parseMessages(Object? data) => (data as List)
      .map((row) => StoredChatMessage.fromJson(row as Map<String, dynamic>))
      .toList();

  Future<List<StoredChatMessage>> fetchMessages(String conversationId) async =>
      _parseMessages(await _messagesRaw(conversationId));

  /// A past conversation with everything needed to redraw it — its
  /// messages and the venue cards they recommended — saved on the device
  /// as one piece. Fetched only when there's no saved copy: a chat only
  /// changes when this diner sends to it, and that drops the copy (see
  /// [conversationChanged]).
  Stream<({List<StoredChatMessage> messages, List<RecommendedVenue> venues})>
  watchConversation({
    required String userId,
    required String conversationId,
    required String languageCode,
  }) =>
      cachedQuery(
        key: _conversationKey(userId, conversationId),
        refresh: false,
        fetch: () async {
          final messages = await _messagesRaw(conversationId);
          final ids = _parseMessages(
            messages,
          ).expand((m) => m.recommendedVenueIds).toSet().toList();
          return {'messages': messages, 'venues': await _venuesByIdsRaw(ids)};
        },
        parse: (raw) {
          final map = raw as Map<String, dynamic>;
          return (
            messages: _parseMessages(map['messages']),
            venues: (map['venues'] as List)
                .map(
                  (v) => RecommendedVenue.fromJson(
                    v as Map<String, dynamic>,
                    languageCode: languageCode,
                  ),
                )
                .toList(),
          );
        },
      );

  Future<void> forgetConversation(String userId, String conversationId) =>
      DiskCache.remove(_conversationKey(userId, conversationId));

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
  Future<List<RecommendedVenue>> fetchVenuesByIds(
    List<String> ids, {
    required String languageCode,
  }) async => (await _venuesByIdsRaw(ids))
      .map((v) => RecommendedVenue.fromJson(v, languageCode: languageCode))
      .toList();

  /// [fetchVenuesByIds] as plain JSON maps in [RecommendedVenue.fromJson]'s
  /// shape, so they can be saved on the device with the conversation.
  Future<List<Map<String, dynamic>>> _venuesByIdsRaw(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      final venuesData = await _client
          .from('venues')
          .select('id, title, title_en, title_ka, rating_avg, rating_count')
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
            return <String, dynamic>{
              'id': id,
              'title': v['title'] as String? ?? '',
              // Both names are saved, so the card follows a language switch.
              'titleEn': v['title_en'] as String?,
              'titleKa': v['title_ka'] as String?,
              'coverImagePath': mediaByVenueId[id],
              'latitude': (coords?['latitude'] as num?)?.toDouble(),
              'longitude': (coords?['longitude'] as num?)?.toDouble(),
              'ratingAvg': (v['rating_avg'] as num?)?.toDouble() ?? 0,
              'ratingCount': (v['rating_count'] as num?)?.toInt() ?? 0,
            };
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

  /// Today's message count for the signed-in diner (see ChatQuota).
  Future<ChatQuota?> fetchQuota() async {
    try {
      final data = await _client.rpc('get_my_ai_chat_quota');
      final rows = (data as List).cast<Map<String, dynamic>>();
      return rows.isEmpty ? null : ChatQuota.fromJson(rows.first);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Throws [ChatQuotaExceeded] once today's messages are used up, and
  /// [AppFailure] for anything else that goes wrong.
  Future<
    ({
      String conversationId,
      String reply,
      List<RecommendedVenue> venues,
      SuggestedSeatInfo? suggestedSeat,
      SeatMapLink? seatMap,
      ChatBookingDraft? bookingDraft,
      ChatQuota? quota,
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
      final quotaJson = data['quota'] as Map<String, dynamic>?;

      return (
        conversationId: data['conversationId'] as String,
        reply: data['reply'] as String,
        venues: venuesJson
            .map(
              (v) => RecommendedVenue.fromJson(
                v as Map<String, dynamic>,
                languageCode: languageCode,
              ),
            )
            .toList(),
        suggestedSeat: suggestedSeatJson != null
            ? SuggestedSeatInfo.fromJson(suggestedSeatJson)
            : null,
        seatMap: seatMapJson != null ? SeatMapLink.fromJson(seatMapJson) : null,
        bookingDraft: bookingDraftJson != null
            ? ChatBookingDraft.fromJson(bookingDraftJson)
            : null,
        quota: quotaJson != null ? ChatQuota.fromJson(quotaJson) : null,
      );
    } on FunctionException catch (e) {
      // The open chat was archived meanwhile (it fell out of the newest
      // 10 because chats were started on another device): carry on in a
      // new conversation rather than failing every message from here on.
      if (e.status == 404 && conversationId != null) {
        return sendMessage(
          message: message,
          languageCode: languageCode,
          maxResults: maxResults,
          bookingRequest: bookingRequest,
        );
      }
      if (e.status == 429) {
        final details = e.details;
        final quotaJson = details is Map ? details['quota'] : null;
        throw ChatQuotaExceeded(
          quotaJson is Map
              ? ChatQuota.fromJson(Map<String, dynamic>.from(quotaJson))
              : null,
        );
      }
      throw AppFailure('Failed to reach Booki AI. Please try again.');
    } catch (e) {
      throw AppFailure('Failed to reach Booki AI. Please try again.');
    }
  }
}
