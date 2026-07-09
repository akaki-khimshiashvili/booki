// lib/features/venues/presentation/providers/venue_review_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_review_model.dart';
import 'venue_provider.dart';
import 'venue_detail_provider.dart';

final venueReviewsProvider = FutureProvider.family
    .autoDispose<List<VenueReview>, String>((ref, venueId) async {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchVenueReviews(venueId);
    });

final reviewSubmissionProvider =
    StateNotifierProvider<ReviewSubmissionController, AsyncValue<void>>((ref) {
      return ReviewSubmissionController(ref);
    });

class ReviewSubmissionController extends StateNotifier<AsyncValue<void>> {
  ReviewSubmissionController(this._ref) : super(const AsyncData(null));

  final Ref _ref;

  Future<bool> submit({
    required String venueId,
    required int rating,
    String? comment,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(venueRepositoryProvider);
      await repo.submitReview(
        venueId: venueId,
        rating: rating,
        comment: comment,
      );
      state = const AsyncData(null);
      _ref.invalidate(venueReviewsProvider(venueId));
      _ref.invalidate(venueDetailProvider(venueId)); // refresh rating_avg/count
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}
