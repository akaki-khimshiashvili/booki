// lib/features/venues/data/venue_model.dart
import '../../../core/config/supabase_config.dart';

class Venue {
  final String id;
  final String title;
  final String? description;
  final String primaryCategory;
  final double ratingAvg;
  final int ratingCount;
  final String? coverImagePath;
  final List<String> cuisines;

  Venue({
    required this.id,
    required this.title,
    this.description,
    required this.primaryCategory,
    required this.ratingAvg,
    required this.ratingCount,
    this.coverImagePath,
    required this.cuisines,
  });

  factory Venue.fromJson(Map<String, dynamic> json) {
    return Venue(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      primaryCategory: json['primary_category'] as String? ?? '',
      ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      coverImagePath: json['cover_image_path'] as String?,
      cuisines: (json['cuisines'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  /// Public URL for the cover image, or null if the venue has none yet
  String? get coverImageUrl {
    if (coverImagePath == null) return null;
    return SupabaseConfig.client.storage
        .from('venue-media') // ← fixed: was 'media'
        .getPublicUrl(coverImagePath!);
  }
}
