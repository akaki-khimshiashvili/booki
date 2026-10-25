// lib/features/favorites/data/favorite_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';

class FavoriteRepository {
  final _client = SupabaseConfig.client;

  Future<Set<String>> fetchFavoriteVenueIds() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return {};
    try {
      final data = await _client
          .from('favorites')
          .select('venue_id')
          .eq('user_id', userId);
      return (data as List).map((row) => row['venue_id'] as String).toSet();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<void> addFavorite(String venueId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AppFailure('You must be logged in');
    try {
      // Upsert, not insert: re-saving something already saved (e.g. a
      // race between two taps) should be a no-op, not a unique-violation
      // error surfaced to the user. ignoreDuplicates makes it ON CONFLICT
      // DO NOTHING: favorites has no UPDATE policy, so DO UPDATE would be
      // refused by RLS on exactly that duplicate save.
      await _client.from('favorites').upsert(
        {'user_id': userId, 'venue_id': venueId},
        onConflict: 'user_id,venue_id',
        ignoreDuplicates: true,
      );
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Future<void> removeFavorite(String venueId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AppFailure('You must be logged in');
    try {
      await _client
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('venue_id', venueId);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }
}
