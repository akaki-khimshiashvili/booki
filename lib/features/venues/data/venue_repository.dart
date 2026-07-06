// lib/features/venues/data/venue_repository.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'venue_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'venue_detail_model.dart';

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

  Future<VenueDetail> fetchVenueDetail({
    required String venueId,
    required String languageCode,
  }) async {
    try {
      final data = await _client.rpc(
        'get_venue_detail',
        params: {'p_venue_id': venueId, 'lang': languageCode},
      );
      final row = (data as List).first as Map<String, dynamic>;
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
}
