// lib/features/venues/data/venue_model.dart
import '../../../core/config/supabase_config.dart';

class Venue {
  final String id;
  final String title;
  final String? description;
  final String primaryCategory;
  final String? districtId;
  final String? districtName;
  final String? priceTier;
  final double? hourlyRate;
  final double ratingAvg;
  final int ratingCount;
  final String? coverImagePath;
  final List<String> cuisines;
  final int totalCount;
  final bool isOpen;

  Venue({
    required this.id,
    required this.title,
    this.description,
    required this.primaryCategory,
    this.districtId,
    this.districtName,
    this.priceTier,
    this.hourlyRate,
    required this.ratingAvg,
    required this.ratingCount,
    this.coverImagePath,
    required this.cuisines,
    required this.totalCount,
    this.isOpen = false,
  });

  factory Venue.fromJson(Map<String, dynamic> json) {
    return Venue(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      primaryCategory: json['primary_category'] as String? ?? '',
      districtId: json['district_id'] as String?,
      districtName: json['district_name'] as String?,
      priceTier: json['price_tier'] as String?,
      hourlyRate: (json['hourly_rate'] as num?)?.toDouble(),
      ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      coverImagePath: json['cover_image_path'] as String?,
      cuisines: (json['cuisines'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      totalCount: (json['total_count'] as num?)?.toInt() ?? 0,
      isOpen: json['is_open'] as bool? ?? false,
    );
  }

  String? get coverImageUrl {
    if (coverImagePath == null) return null;
    return SupabaseConfig.client.storage
        .from('venue-media')
        .getPublicUrl(coverImagePath!);
  }
}
