// lib/features/venues/data/venue_repository.dart
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'venue_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
}
