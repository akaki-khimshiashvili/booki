// lib/features/venues/data/venue_repository.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'venue_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'venue_detail_model.dart';
import 'venue_review_model.dart';
import 'package:flutter/foundation.dart';

class VenueRepository {
  final _client = SupabaseConfig.client;

  Future<List<Venue>> fetchVenues({required String languageCode}) async {
    try {
      final data = await _client.rpc(
        'get_venues',
        params: {'lang': languageCode},
      );
      return (data as List)
          .map((row) => Venue.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  // venue_repository.dart
  Future<List<Venue>> fetchVenuesPage({
    required String languageCode,
    List<String>? categories,
    String? search,
    List<String>? cuisines,
    List<String>? priceTiers,
    String? districtId,
    double? minHourlyRate,
    double? maxHourlyRate,
    String sort = 'recommended',
    required int limit,
    required int offset,
  }) async {
    try {
      final data = await _client.rpc(
        'get_venues',
        params: {
          'lang': languageCode,
          'p_categories': categories,
          'p_search': search,
          'p_cuisines': cuisines,
          'p_price_tiers': priceTiers,
          'p_district_id': districtId,
          'p_min_hourly_rate': minHourlyRate,
          'p_max_hourly_rate': maxHourlyRate,
          'p_sort': sort,
          'p_limit': limit,
          'p_offset': offset,
        },
      );
      return (data as List)
          .map((row) => Venue.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<List<Map<String, dynamic>>> fetchAllCuisines() async {
    try {
      final data = await _client
          .from('cuisines')
          .select('id, name')
          .order('name', ascending: true);
      return (data as List).cast<Map<String, dynamic>>();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<List<Map<String, dynamic>>> fetchDistricts({
    required String languageCode,
  }) async {
    try {
      final data = await _client.rpc(
        'get_districts',
        params: {'lang': languageCode},
      );
      return (data as List).cast<Map<String, dynamic>>();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<VenueDetail> fetchVenueDetail({
    required String venueId,
    required String languageCode,
  }) async {
    try {
      final data = await _client.rpc(
        'get_venue_detail',
        params: {'p_venue_id': venueId, 'lang': languageCode},
      );
      debugPrint('RAW RPC RESPONSE: $data'); // ← add this line temporarily
      final row = (data as List).first as Map<String, dynamic>;
      debugPrint('is_open in row: ${row['is_open']}'); // ← and this
      return VenueDetail.fromJson(row);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<List<VenueMediaItem>> fetchVenueMedia(String venueId) async {
    try {
      final data = await _client.rpc(
        'get_venue_media',
        params: {'p_venue_id': venueId},
      );
      return (data as List)
          .map((row) => VenueMediaItem.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Same dish rows the AI chat backend reads for its "Signature dishes"
  /// context (venue_dishes) — "Anyone can view venue_dishes" RLS, so a
  /// plain select is enough, no RPC needed.
  Future<List<VenueDish>> fetchVenueDishes(String venueId) async {
    try {
      final data = await _client
          .from('venue_dishes')
          .select(
            'id, name, description, price, photo_path, sort_order, avg_prep_minutes, '
            'category_id, venue_dish_categories(name, sort_order)',
          )
          .eq('venue_id', venueId)
          .order('sort_order');
      return (data as List)
          .map((row) => VenueDish.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<List<VenueReview>> fetchVenueReviews(String venueId) async {
    try {
      final data = await _client.rpc(
        'get_venue_reviews',
        params: {'p_venue_id': venueId},
      );
      return (data as List)
          .map((row) => VenueReview.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  // lib/features/venues/data/venue_repository.dart — replace submitReview, add deleteReview
  Future<void> submitReview({
    required String venueId,
    required int rating,
    String? comment,
    required bool isAnonymous,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw AppFailure('You must be logged in to leave a review');
    }
    try {
      await _client.from('ratings').upsert({
        'venue_id': venueId,
        'user_id': userId,
        'rating': rating,
        'comment': comment,
        'is_anonymous': isAnonymous,
      }, onConflict: 'venue_id,user_id');
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<void> deleteReview(String reviewId) async {
    try {
      await _client.from('ratings').delete().eq('id', reviewId);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }
}
