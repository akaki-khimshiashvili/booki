// lib/features/venues/data/venue_detail_model.dart
import '../../../core/config/supabase_config.dart';

class VenueDetail {
  final String id;
  final String title;
  final String? description;
  final String primaryCategory;
  final String? addressLine;
  final String? whatsapp;
  final String? websiteUrl;
  final String? instagramUrl;
  final String? facebookUrl;
  final String? telegramUrl;
  final double ratingAvg;
  final int ratingCount;
  final double? latitude;
  final double? longitude;
  final List<String> cuisines;
  final String? districtName;
  final bool isOpen;
  final int? nextOpenDay;
  final String? nextOpenTime;

  /// Today's hours (Asia/Tbilisi, from venue_hours via
  /// get_venue_open_status) — used to gate same-day booking. Both times
  /// are "HH:MM:SS" strings; null/todayIsClosed=true means no session at
  /// all today.
  final String? todayOpenTime;
  final String? todayCloseTime;
  final bool todayIsClosed;

  VenueDetail({
    required this.id,
    required this.title,
    this.description,
    required this.primaryCategory,
    this.addressLine,
    this.whatsapp,
    this.websiteUrl,
    this.instagramUrl,
    this.facebookUrl,
    this.telegramUrl,
    required this.ratingAvg,
    required this.ratingCount,
    this.latitude,
    this.longitude,
    required this.cuisines,
    this.districtName,
    required this.isOpen,
    this.nextOpenDay,
    this.nextOpenTime,
    this.todayOpenTime,
    this.todayCloseTime,
    this.todayIsClosed = false,
  });

  factory VenueDetail.fromJson(Map<String, dynamic> json) {
    return VenueDetail(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      primaryCategory: json['primary_category'] as String? ?? '',
      addressLine: json['address_line'] as String?,
      whatsapp: json['whatsapp'] as String?,
      websiteUrl: json['website_url'] as String?,
      instagramUrl: json['instagram_url'] as String?,
      facebookUrl: json['facebook_url'] as String?,
      telegramUrl: json['telegram_url'] as String?,
      ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      cuisines: (json['cuisines'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      districtName: json['district_name'] as String?,
      isOpen: json['is_open'] as bool? ?? false,
      nextOpenDay: (json['next_open_day'] as num?)?.toInt(),
      nextOpenTime: json['next_open_time'] as String?,
      todayOpenTime: json['today_open_time'] as String?,
      todayCloseTime: json['today_close_time'] as String?,
      todayIsClosed: json['today_is_closed'] as bool? ?? false,
    );
  }
}

// venue_detail_model.dart — update VenueMediaItem
class VenueMediaItem {
  final String id;
  final String category;
  final String storagePath;
  final bool isCover;
  final String? label;

  VenueMediaItem({
    required this.id,
    required this.category,
    required this.storagePath,
    required this.isCover,
    this.label,
  });

  factory VenueMediaItem.fromJson(Map<String, dynamic> json) {
    return VenueMediaItem(
      id: json['id'] as String,
      category: json['category'] as String? ?? '',
      storagePath: json['storage_path'] as String,
      isCover: json['is_cover'] as bool? ?? false,
      label: json['label'] as String?,
    );
  }

  String get url => SupabaseConfig.client.storage
      .from('venue-media')
      .getPublicUrl(storagePath);
}

/// A single menu item — the same dish data the AI chat's document/context
/// (see ai-chat's "Signature dishes" and compileVenueDocument) is built
/// from, plus an optional photo so it can be shown, not just described.
class VenueDish {
  final String id;
  final String name;
  final String? description;
  final num? price;
  final String? photoPath;
  final int sortOrder;
  final int? avgPrepMinutes;
  final String? categoryId;
  // Denormalized straight off the venue_dish_categories join at fetch
  // time (see fetchVenueDishes) — the menu only ever needs the category's
  // name and its own display order, not a separate category model/fetch.
  final String? categoryName;
  final int categorySortOrder;

  VenueDish({
    required this.id,
    required this.name,
    this.description,
    this.price,
    this.photoPath,
    required this.sortOrder,
    this.avgPrepMinutes,
    this.categoryId,
    this.categoryName,
    this.categorySortOrder = 0,
  });

  factory VenueDish.fromJson(Map<String, dynamic> json) {
    final category = json['venue_dish_categories'] as Map<String, dynamic>?;
    return VenueDish(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      price: json['price'] as num?,
      photoPath: json['photo_path'] as String?,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      avgPrepMinutes: (json['avg_prep_minutes'] as num?)?.toInt(),
      categoryId: json['category_id'] as String?,
      categoryName: category?['name'] as String?,
      categorySortOrder: (category?['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  String? get photoUrl {
    final path = photoPath;
    if (path == null || path.isEmpty) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }
}

/// A dish found while searching the venue list for a food name — just
/// enough (which venue, a name, an optional photo) to show *which* dish
/// matched right on that venue's card, without the full [VenueDish] shape
/// (price, description, category, prep time, ...) a venue's own menu
/// needs. See `venueDishIndexProvider` / `filteredVenuesProvider`.
class VenueDishMatch {
  final String venueId;
  final String id;
  final String name;
  final String? photoPath;

  VenueDishMatch({
    required this.venueId,
    required this.id,
    required this.name,
    this.photoPath,
  });

  String? get photoUrl {
    final path = photoPath;
    if (path == null || path.isEmpty) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }
}
