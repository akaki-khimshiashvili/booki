// lib/features/venues/data/venue_repository.dart
import '../../../core/cache/disk_cache.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'venue_model.dart';
import 'venue_map_pin.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'venue_detail_model.dart';
import 'venue_review_model.dart';
import 'package:flutter/foundation.dart';

class VenueRepository {
  final _client = SupabaseConfig.client;

  /// Runs a request, turning database errors into [AppFailure]s.
  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  // --- Raw requests + parsers. Each response is fetched raw so it can be
  // saved on the device as-is (see cachedQuery), and is parsed by the same
  // function whether it came from the server or from the saved copy. ---

  /// get_venues doesn't return the venues' cost per customer, so it's read
  /// from the venues table alongside and merged into each row — saved and
  /// parsed together, so the cached copy has it too.
  Future<Object?> _venuesRaw(String lang) => _guard(() async {
    final (venues, costs) = await (
      _client.rpc('get_venues', params: {'lang': lang}),
      _client
          .from('venues')
          .select('id, avg_cost_per_customer_min, avg_cost_per_customer_max'),
    ).wait;
    final costById = {for (final row in costs) row['id']: row};
    return [
      for (final row in venues as List)
        {...row as Map<String, dynamic>, ...?costById[row['id']]},
    ];
  });

  static List<Venue> _parseVenues(Object? data) => (data as List)
      .map((row) => Venue.fromJson(row as Map<String, dynamic>))
      .toList();

  Future<Object?> _mapPinsRaw(String lang) =>
      _guard(() => _client.rpc('get_venue_map_pins', params: {'lang': lang}));

  static List<VenueMapPin> _parseMapPins(Object? data) => (data as List)
      .map((row) => VenueMapPin.fromJson(row as Map<String, dynamic>))
      .toList();

  Future<Object?> _cuisinesRaw() =>
      _guard(() => _client.from('cuisines').select('id, name').order('name'));

  Future<Object?> _districtsRaw(String lang) =>
      _guard(() => _client.rpc('get_districts', params: {'lang': lang}));

  static List<Map<String, dynamic>> _parseRows(Object? data) =>
      (data as List).cast<Map<String, dynamic>>();

  Future<Object?> _venueDetailRaw(String venueId, String lang) => _guard(
    () => _client.rpc(
      'get_venue_detail',
      params: {'p_venue_id': venueId, 'lang': lang},
    ),
  );

  /// No row means the venue isn't (or is no longer) listed -- e.g. a
  /// deactivated one still open from a favourite.
  static VenueDetail _parseVenueDetail(Object? data) {
    final rows = data as List;
    if (rows.isEmpty) {
      throw const AppFailure('Venue not found', code: 'venue_not_found');
    }
    return VenueDetail.fromJson(rows.first as Map<String, dynamic>);
  }

  /// How long before closing [venueId] stops taking bookings
  /// (venues.booking_cutoff_minutes), or null if it couldn't be read.
  Future<Duration?> fetchBookingCutoff(String venueId) => _guard(() async {
    final row = await _client
        .from('venues')
        .select('booking_cutoff_minutes')
        .eq('id', venueId)
        .maybeSingle();
    final minutes = (row?['booking_cutoff_minutes'] as num?)?.toInt();
    return minutes == null ? null : Duration(minutes: minutes);
  });

  Future<Object?> _venueMediaRaw(String venueId) => _guard(
    () => _client.rpc('get_venue_media', params: {'p_venue_id': venueId}),
  );

  // Menu photos are retired (the real menu is venue_dishes) — any still
  // stored from before are skipped so they never turn up as a cover or in
  // a gallery.
  static List<VenueMediaItem> _parseVenueMedia(Object? data) => (data as List)
      .map((row) => VenueMediaItem.fromJson(row as Map<String, dynamic>))
      .where((m) => m.category != 'menu')
      .toList();

  /// Same dish rows the AI chat backend reads for its "Signature dishes"
  /// context (venue_dishes) — "Anyone can view venue_dishes" RLS, so a
  /// plain select is enough, no RPC needed.
  Future<Object?> _venueDishesRaw(String venueId) => _guard(
    () => _client
        .from('venue_dishes')
        .select(
          'id, name, name_ka, description, description_ka, price, photo_path, '
          'sort_order, avg_prep_minutes, '
          'category_id, venue_dish_categories(name, sort_order)',
        )
        .eq('venue_id', venueId)
        .order('sort_order'),
  );

  static List<VenueDish> _parseVenueDishes(Object? data) => (data as List)
      .map((row) => VenueDish.fromJson(row as Map<String, dynamic>))
      .toList();

  /// Every dish across the whole catalog — just enough (which venue, a
  /// name, an optional photo) to let the venue list's search bar match on
  /// a food name ("khinkali") and then actually show which dish it found
  /// on the matching card, without fetching each venue's full menu
  /// (price, description, prep time, ...) up front. Same `venue_dishes`
  /// table/RLS as [fetchVenueDishes]. Read in pages: the API returns at
  /// most 1000 rows per request, and the catalog is larger than that, so a
  /// single select silently missed dishes.
  Future<Object?> _dishSummariesRaw() => _guard(() async {
    const pageSize = 1000;
    final rows = <dynamic>[];
    for (var from = 0; ; from += pageSize) {
      final page = await _client
          .from('venue_dishes')
          .select('id, venue_id, name, name_ka, photo_path')
          .order('id')
          .range(from, from + pageSize - 1);
      rows.addAll(page);
      if (page.length < pageSize) break;
    }
    return rows;
  });

  static List<VenueDishMatch> _parseDishSummaries(Object? data) =>
      (data as List)
          .map(
            (row) => VenueDishMatch(
              venueId: row['venue_id'] as String,
              id: row['id'] as String,
              name: row['name'] as String? ?? '',
              nameKa: row['name_ka'] as String?,
              photoPath: row['photo_path'] as String?,
            ),
          )
          .where(
            (dish) =>
                dish.name.isNotEmpty || (dish.nameKa?.isNotEmpty ?? false),
          )
          .toList();

  // --- Saved-on-device streams: the last saved copy first (instant, and
  // works offline), then the fresh one from the server. Responses that
  // depend on the language are saved once per language. ---

  Stream<List<Venue>> watchVenues({required String languageCode}) =>
      cachedQuery(
        key: 'venues_$languageCode',
        fetch: () => _venuesRaw(languageCode),
        parse: _parseVenues,
      );

  Stream<List<VenueMapPin>> watchVenueMapPins({required String languageCode}) =>
      cachedQuery(
        key: 'map_pins_$languageCode',
        fetch: () => _mapPinsRaw(languageCode),
        parse: _parseMapPins,
      );

  Stream<List<Map<String, dynamic>>> watchAllCuisines() =>
      cachedQuery(key: 'cuisines', fetch: _cuisinesRaw, parse: _parseRows);

  Stream<List<Map<String, dynamic>>> watchDistricts({
    required String languageCode,
  }) => cachedQuery(
    key: 'districts_$languageCode',
    fetch: () => _districtsRaw(languageCode),
    parse: _parseRows,
  );

  Stream<List<VenueDishMatch>> watchAllDishSummaries() => cachedQuery(
    key: 'dish_index',
    fetch: _dishSummariesRaw,
    parse: _parseDishSummaries,
  );

  static String venueDetailCacheKey(String venueId, String languageCode) =>
      'venue_detail_${venueId}_$languageCode';

  /// Drops a venue's saved details (every language), so the next load
  /// comes straight from the server — used after the diner changes
  /// something shown there, like their review moving the rating.
  Future<void> forgetVenueDetail(String venueId) =>
      DiskCache.removePrefix('venue_detail_${venueId}_');

  Stream<VenueDetail> watchVenueDetail({
    required String venueId,
    required String languageCode,
  }) => cachedQuery(
    key: venueDetailCacheKey(venueId, languageCode),
    fetch: () => _venueDetailRaw(venueId, languageCode),
    parse: _parseVenueDetail,
  );

  Stream<List<VenueMediaItem>> watchVenueMedia(String venueId) => cachedQuery(
    key: 'venue_media_$venueId',
    fetch: () => _venueMediaRaw(venueId),
    parse: _parseVenueMedia,
  );

  Stream<List<VenueDish>> watchVenueDishes(String venueId) => cachedQuery(
    key: 'venue_menu_$venueId',
    fetch: () => _venueDishesRaw(venueId),
    parse: _parseVenueDishes,
  );

  // --- One-shot fetches, always straight from the server. ---

  Future<List<Venue>> fetchVenues({required String languageCode}) async =>
      _parseVenues(await _venuesRaw(languageCode));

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

  /// Every active venue that has a location, for the venue map's pins.
  Future<List<VenueMapPin>> fetchVenueMapPins({
    required String languageCode,
  }) async => _parseMapPins(await _mapPinsRaw(languageCode));

  Future<List<Map<String, dynamic>>> fetchAllCuisines() async =>
      _parseRows(await _cuisinesRaw());

  Future<List<Map<String, dynamic>>> fetchDistricts({
    required String languageCode,
  }) async => _parseRows(await _districtsRaw(languageCode));

  Future<VenueDetail> fetchVenueDetail({
    required String venueId,
    required String languageCode,
  }) async => _parseVenueDetail(await _venueDetailRaw(venueId, languageCode));

  Future<List<VenueMediaItem>> fetchVenueMedia(String venueId) async =>
      _parseVenueMedia(await _venueMediaRaw(venueId));

  Future<List<VenueDish>> fetchVenueDishes(String venueId) async =>
      _parseVenueDishes(await _venueDishesRaw(venueId));

  Future<List<VenueDishMatch>> fetchAllDishSummaries() async =>
      _parseDishSummaries(await _dishSummariesRaw());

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

  /// One public review per venue per diner: edits the existing one, or
  /// adds it. Not an upsert -- the only unique index on (venue_id, user_id)
  /// is partial (public rows only, so post-visit feedback doesn't collide),
  /// and ON CONFLICT can't target a partial index from the API.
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
    final fields = {
      'rating': rating,
      'comment': comment,
      'is_anonymous': isAnonymous,
    };
    Future<bool> updateExisting() async {
      final updated = await _client
          .from('ratings')
          .update(fields)
          .eq('venue_id', venueId)
          .eq('user_id', userId)
          .eq('is_hidden', false)
          .select('id');
      return (updated as List).isNotEmpty;
    }

    try {
      if (await updateExisting()) return;
      try {
        await _client.from('ratings').insert({
          'venue_id': venueId,
          'user_id': userId,
          ...fields,
        });
      } on PostgrestException catch (e) {
        // Another tap saved it first: edit that one instead.
        if (e.code != '23505' || !await updateExisting()) rethrow;
      }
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

  /// Logs a tap on a venue card in the category list, for the owner and
  /// admin listing-click metrics. Fire-and-forget: analytics must never
  /// block or break opening the venue, so every error is swallowed.
  ///
  /// Clicks are counted per account (the database ignores anonymous ones
  /// and guests can't call it), so a guest's tap skips the request.
  Future<void> logListingClick(String venueId) async {
    if (_client.auth.currentUser == null) return;
    try {
      await _client.rpc(
        'log_venue_listing_click',
        params: {'p_venue_id': venueId},
      );
    } catch (e) {
      debugPrint('log_venue_listing_click failed: $e');
    }
  }
}
