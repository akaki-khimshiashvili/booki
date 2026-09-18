// lib/features/offers/data/offer_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'offer_model.dart';

class OfferRepository {
  final _client = SupabaseConfig.client;

  Future<List<Offer>> fetchOffers({required String languageCode}) async {
    try {
      final data = await _client.rpc(
        'get_offers',
        params: {'lang': languageCode},
      );
      return (data as List)
          .map((row) => Offer.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }
}
