// lib/features/venues/presentation/providers/venue_review_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_review_model.dart';
import 'venue_provider.dart';
import 'venue_detail_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final venueReviewsProvider = FutureProvider.family
    .autoDispose<List<VenueReview>, String>((ref, venueId) async {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchVenueReviews(venueId);
    });

/// The current logged-in user's own review for this venue, if any
final myReviewProvider = Provider.family.autoDispose<VenueReview?, String>((
  ref,
  venueId,
) {
  final reviewsAsync = ref.watch(venueReviewsProvider(venueId));
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;

  return reviewsAsync.maybeWhen(
    data: (reviews) {
      for (final r in reviews) {
        if (r.userId == userId) return r;
      }
      return null;
    },
    orElse: () => null,
  );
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
    required bool isAnonymous,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(venueRepositoryProvider);
      await repo.submitReview(
        venueId: venueId,
        rating: rating,
        comment: comment,
        isAnonymous: isAnonymous,
      );
      await repo.forgetVenueDetail(venueId);
      state = const AsyncData(null);
      _ref.invalidate(venueReviewsProvider(venueId));
      _ref.invalidate(venueDetailProvider(venueId));
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  Future<bool> delete({
    required String reviewId,
    required String venueId,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(venueRepositoryProvider);
      await repo.deleteReview(reviewId);
      await repo.forgetVenueDetail(venueId);
      state = const AsyncData(null);
      _ref.invalidate(venueReviewsProvider(venueId));
      _ref.invalidate(venueDetailProvider(venueId));
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}
