// lib/features/venues/data/venue_model.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/utils/price_tiers.dart';

class Venue {
  final String id;
  final String title;
  final String? description;
  final String primaryCategory;
  final String? districtId;
  final String? districtName;
  final String? priceTier;

  /// Average spend per guest in GEL (`venues.avg_cost_per_customer_min`
  /// / `_max`). Read through [costRange], which falls back to the price
  /// tier when a venue has none saved.
  final double? avgCostMin;
  final double? avgCostMax;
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
    this.avgCostMin,
    this.avgCostMax,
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
      avgCostMin: (json['avg_cost_per_customer_min'] as num?)?.toDouble(),
      avgCostMax: (json['avg_cost_per_customer_max'] as num?)?.toDouble(),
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

  /// What a visit costs per guest, in GEL: the venue's own saved range,
  /// else its price tier's. Null when it has neither.
  ({double min, double max})? get costRange {
    if (avgCostMin != null && avgCostMax != null) {
      return (min: avgCostMin!, max: avgCostMax!);
    }
    final tier = priceTierRanges[priceTier];
    if (tier == null) return null;
    return (min: tier.min.toDouble(), max: tier.max.toDouble());
  }

  /// The single figure filtering and price sorting go by: the middle of
  /// [costRange].
  double? get costPerCustomer {
    final range = costRange;
    return range == null ? null : (range.min + range.max) / 2;
  }

  String? get coverImageUrl {
    if (coverImagePath == null) return null;
    return SupabaseConfig.client.storage
        .from('venue-media')
        .getPublicUrl(coverImagePath!);
  }
}
