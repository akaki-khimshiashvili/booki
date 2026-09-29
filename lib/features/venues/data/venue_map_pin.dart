// lib/features/venues/data/venue_map_pin.dart
import '../../../core/config/supabase_config.dart';

/// One venue as the map shows it: where its pin goes, plus just enough for
/// the pin's popup (name, rating, cover photo). See get_venue_map_pins.
class VenueMapPin {
  final String id;
  final String title;
  final String primaryCategory;
  final double ratingAvg;
  final int ratingCount;
  final String? coverImagePath;
  final double latitude;
  final double longitude;

  const VenueMapPin({
    required this.id,
    required this.title,
    required this.primaryCategory,
    required this.ratingAvg,
    required this.ratingCount,
    required this.latitude,
    required this.longitude,
    this.coverImagePath,
  });

  factory VenueMapPin.fromJson(Map<String, dynamic> json) {
    return VenueMapPin(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      primaryCategory: json['primary_category'] as String? ?? '',
      ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      coverImagePath: json['cover_image_path'] as String?,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }

  String? get coverImageUrl {
    final path = coverImagePath;
    if (path == null) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }
}
