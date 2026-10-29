// lib/features/ai_chat/data/chat_models.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/utils/venue_title.dart';
import '../../booking/data/seat_model.dart';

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
  // Whether this message originally showed a booking/seat suggestion card.
  // The suggestion itself is never persisted (see SuggestedSeatInfo — a
  // seat suggested minutes ago may no longer be free), only this flag, so
  // reopening the conversation can show a "check the Bookings section"
  // placeholder instead of the card just silently having vanished.
  final bool hadSuggestedSeat;

  StoredChatMessage({
    required this.role,
    required this.content,
    this.recommendedVenueIds = const [],
    this.hadSuggestedSeat = false,
  });

  factory StoredChatMessage.fromJson(Map<String, dynamic> json) {
    return StoredChatMessage(
      role: json['role'] as String,
      content: json['content'] as String,
      recommendedVenueIds:
          (json['recommended_venue_ids'] as List<dynamic>?)?.cast<String>() ??
          const [],
      hadSuggestedSeat: json['had_suggested_seat'] as bool? ?? false,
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
  // Null on messages saved before the ai-chat function started sending
  // ratings — the card just skips the badge for those.
  final double? ratingAvg;
  final int? ratingCount;

  RecommendedVenue({
    required this.id,
    required this.title,
    this.coverImagePath,
    this.ratingAvg,
    this.ratingCount,
    this.latitude,
    this.longitude,
  });

  /// [languageCode] picks between `titleEn` / `titleKa` when the JSON has
  /// them (the ai-chat function and [ChatRepository] send both); `title`
  /// is the fallback, and all that conversations saved earlier carry.
  factory RecommendedVenue.fromJson(
    Map<String, dynamic> json, {
    String languageCode = 'en',
  }) {
    return RecommendedVenue(
      id: json['id'] as String,
      title: localizedVenueTitle({
        'title': json['title'],
        'title_en': json['titleEn'],
        'title_ka': json['titleKa'],
      }, languageCode),
      coverImagePath: json['coverImagePath'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      ratingAvg: (json['ratingAvg'] as num?)?.toDouble(),
      ratingCount: (json['ratingCount'] as num?)?.toInt(),
    );
  }

  String? get coverImageUrl {
    if (coverImagePath == null) return null;
    return SupabaseConfig.client.storage
        .from('venue-media')
        .getPublicUrl(coverImagePath!);
  }
}

/// The diner's daily Booki AI message allowance — [used] of [limit] for the
/// current Georgian day, which ends at [resetsAt] (midnight Tbilisi). The
/// server keeps and enforces the count (ai-chat + ai_chat_daily_usage);
/// this is only for showing it.
class ChatQuota {
  final int used;
  final int limit;
  final DateTime resetsAt;

  const ChatQuota({
    required this.used,
    required this.limit,
    required this.resetsAt,
  });

  /// [used] for display, treating a day that has already ended as reset —
  /// so the counter clears at midnight even before the next server reply.
  int usedAt(DateTime now) => now.isBefore(resetsAt) ? used : 0;

  bool isExhaustedAt(DateTime now) => usedAt(now) >= limit;

  factory ChatQuota.fromJson(Map<String, dynamic> json) {
    return ChatQuota(
      used: (json['used'] as num).toInt(),
      limit: ((json['limit'] ?? json['daily_limit']) as num).toInt(),
      resetsAt: DateTime.parse(
        (json['resetsAt'] ?? json['resets_at']) as String,
      ),
    );
  }
}

/// Thrown by `sendMessage` when today's messages are used up. [quota] is the
/// server's count at that moment (null if it didn't send one).
class ChatQuotaExceeded implements Exception {
  final ChatQuota? quota;
  const ChatQuotaExceeded(this.quota);
}

/// Structured booking details Booki AI extracted from the current
/// conversation. These are hints for pre-filling the editable booking form;
/// the diner still reviews every value before submitting anything.
class ChatBookingDraft {
  final int? partySize;
  final String? time;
  final String? seatPreference;

  const ChatBookingDraft({this.partySize, this.time, this.seatPreference});

  bool get isEmpty =>
      partySize == null && time == null && seatPreference == null;

  ChatBookingDraft merge(ChatBookingDraft newer) => ChatBookingDraft(
    partySize: newer.partySize ?? partySize,
    time: newer.time ?? time,
    seatPreference: newer.seatPreference ?? seatPreference,
  );

  factory ChatBookingDraft.fromJson(Map<String, dynamic> json) {
    return ChatBookingDraft(
      partySize: (json['partySize'] as num?)?.toInt(),
      time: json['time'] as String?,
      seatPreference: json['seatPreference'] as String?,
    );
  }
}

/// The venue whose live seat map the AI points to when it couldn't put a
/// table on a [SuggestedSeatInfo] card — details still missing, nothing free
/// at the asked time, or fully booked — so the diner can always browse every
/// table and time themselves instead of hitting a dead end. Ephemeral like
/// the seat card: only on a reply that just came back from `sendMessage`.
class SeatMapLink {
  final String venueId;
  final String venueTitle;

  /// Why the AI couldn't put a table on a card (the backend's
  /// check_seat_availability reason, e.g. "missing_details",
  /// "fully_booked_today") — null from older backends.
  final String? reason;

  SeatMapLink({required this.venueId, required this.venueTitle, this.reason});

  /// The venue can't take a booking today at all, so a booking form
  /// wouldn't help — only the seat map is worth offering.
  bool get isUnbookableToday =>
      reason == 'booking_closed_today' || reason == 'fully_booked_today';

  factory SeatMapLink.fromJson(Map<String, dynamic> json) {
    return SeatMapLink(
      venueId: json['venueId'] as String,
      venueTitle: json['venueTitle'] as String? ?? '',
      reason: json['reason'] as String?,
    );
  }
}

/// A real, currently-available seat the AI found for the diner after they
/// asked to book a table (see ai-chat's step 6b) — ephemeral, computed
/// fresh on every `sendMessage` call, never persisted or replayed from
/// chat history (a seat suggested minutes ago may no longer be free).
class SuggestedSeatInfo {
  final String venueId;
  final String venueTitle;
  final String seatId;
  final String? seatName;
  final String? description;
  final List<String> seatType;
  final int capacityMin;
  final int capacityMax;
  final String? floor;
  final int suggestedPartySize;
  // A same-day "HH:MM" (24-hour, device-local) the diner asked for in
  // chat, e.g. "tonight around 8" -> "20:00" — null if they never gave a
  // specific time. Only ever used to pre-select the closest slot in the
  // booking sheet's time picker; the diner still reviews and confirms it
  // there like any other booking, so a wrong or stale guess here is
  // harmless and always editable.
  final String? requestedTimeOfDay;

  SuggestedSeatInfo({
    required this.venueId,
    required this.venueTitle,
    required this.seatId,
    this.seatName,
    this.description,
    required this.seatType,
    required this.capacityMin,
    required this.capacityMax,
    this.floor,
    required this.suggestedPartySize,
    this.requestedTimeOfDay,
  });

  factory SuggestedSeatInfo.fromJson(Map<String, dynamic> json) {
    return SuggestedSeatInfo(
      venueId: json['venueId'] as String,
      venueTitle: json['venueTitle'] as String? ?? '',
      seatId: json['seatId'] as String,
      seatName: json['seatName'] as String?,
      description: json['description'] as String?,
      seatType: (json['seatType'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      capacityMin: (json['capacityMin'] as num?)?.toInt() ?? 1,
      capacityMax: (json['capacityMax'] as num?)?.toInt() ?? 1,
      floor: json['floor'] as String?,
      suggestedPartySize: (json['suggestedPartySize'] as num?)?.toInt() ?? 1,
      requestedTimeOfDay: json['requestedTimeOfDay'] as String?,
    );
  }

  /// The AI chat surfaces just the seat fields needed to render the card
  /// and open the booking sheet — this reshapes them into the same [Seat]
  /// model [SeatDetailSheet] already knows how to work with, so booking
  /// from a chat suggestion reuses that exact flow (party size/time
  /// editing, overlap checking, RLS) rather than a separate code path.
  /// `status` is hardcoded 'available' since the backend only ever
  /// suggests a seat it just confirmed was free.
  Seat toSeat() {
    return Seat(
      id: seatId,
      venueId: venueId,
      name: seatName,
      description: description,
      seatType: seatType,
      capacityMin: capacityMin,
      capacityMax: capacityMax,
      status: 'available',
      floor: floor,
    );
  }
}

/// One bookable table's seating types and how many people it takes — what
/// the booking form needs to offer only seating that can really seat the
/// party (same fit rule as the backend: min <= party <= max).
class BookableSeatShape {
  final Set<String> types;
  final int capacityMin;
  final int capacityMax;

  const BookableSeatShape({
    required this.types,
    required this.capacityMin,
    required this.capacityMax,
  });

  bool fits(int partySize) =>
      partySize >= capacityMin && partySize <= capacityMax;
}
