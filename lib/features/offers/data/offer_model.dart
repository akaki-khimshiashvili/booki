// lib/features/offers/data/offer_model.dart
import '../../../core/config/supabase_config.dart';

class Offer {
  final String id;
  final String venueId;
  final String venueTitle;
  final String? venueDistrictName;
  final String? venuePriceTier;
  final String? venuePrimaryCategory;
  final double venueRatingAvg;
  final int venueRatingCount;
  final String? venueCoverImagePath;
  final double? latitude;
  final double? longitude;
  final String title;
  final String? descriptionHtml;
  final String? photoPath;
  final DateTime startDate;
  final DateTime endDate;
  // Raw "HH:MM:SS" from Postgres, or null when the offer has no specific
  // time-of-day boundary (just a start/end date). A stored "00:00:00" is
  // indistinguishable from "no time set" and reads as midnight either way,
  // so [displayStartTime]/[displayEndTime] treat it the same as null.
  final String? startTime;
  final String? endTime;
  final DateTime createdAt;

  Offer({
    required this.id,
    required this.venueId,
    required this.venueTitle,
    this.venueDistrictName,
    this.venuePriceTier,
    this.venuePrimaryCategory,
    required this.venueRatingAvg,
    required this.venueRatingCount,
    this.venueCoverImagePath,
    this.latitude,
    this.longitude,
    required this.title,
    this.descriptionHtml,
    this.photoPath,
    required this.startDate,
    required this.endDate,
    this.startTime,
    this.endTime,
    required this.createdAt,
  });

  factory Offer.fromJson(Map<String, dynamic> json) {
    return Offer(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      venueTitle: json['venue_title'] as String? ?? '',
      venueDistrictName: json['venue_district_name'] as String?,
      venuePriceTier: json['venue_price_tier'] as String?,
      venuePrimaryCategory: json['venue_primary_category'] as String?,
      venueRatingAvg: (json['venue_rating_avg'] as num?)?.toDouble() ?? 0,
      venueRatingCount: (json['venue_rating_count'] as num?)?.toInt() ?? 0,
      venueCoverImagePath: json['venue_cover_image_path'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      title: json['title'] as String? ?? '',
      descriptionHtml: json['description_html'] as String?,
      photoPath: json['photo_path'] as String?,
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      startTime: json['start_time'] as String?,
      endTime: json['end_time'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  String? get photoUrl {
    final path = photoPath;
    if (path == null) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }

  String? get venueCoverImageUrl {
    final path = venueCoverImagePath;
    if (path == null) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }

  /// The image the card should lead with — the offer's own photo when the
  /// venue uploaded one, the venue's cover photo otherwise, so a card is
  /// never left with a bare fallback icon just because this particular
  /// offer has no dedicated artwork yet.
  String? get displayImageUrl => photoUrl ?? venueCoverImageUrl;

  bool get hasEnded => endDate.isBefore(DateTime.now());

  /// Whole-day difference to [endDate], ignoring time-of-day — "ends
  /// today"/"ends tomorrow" should read that way all day, not flip to
  /// "0 days left" a few hours before midnight.
  int get daysUntilEnd {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return end.difference(today).inDays;
  }

  bool get isEndingSoon => daysUntilEnd <= 2;

  bool get isNew => DateTime.now().difference(createdAt).inDays <= 3;

  /// 12h display time ("6:30 PM") for [startTime], or null when there's no
  /// specific time boundary — the offer detail popup shows just the date
  /// in that case instead of a misleading "12:00 AM".
  String? get displayStartTime => _formatTime(startTime);

  String? get displayEndTime => _formatTime(endTime);
}

String? _formatTime(String? rawTime) {
  if (rawTime == null || rawTime == '00:00:00') return null;
  final parts = rawTime.split(':');
  if (parts.length < 2) return null;

  var hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts[1];
  final period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;
  if (hour == 0) hour = 12;

  return '$hour:$minute $period';
}
