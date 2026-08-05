// lib/features/booking/presentation/providers/booking_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../../data/booking_repository.dart';
import '../../data/seat_model.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository();
});

final bookableSeatsProvider = StreamProvider.family
    .autoDispose<List<Seat>, String>((ref, venueId) {
      final repo = ref.watch(bookingRepositoryProvider);
      return repo.watchBookableSeats(venueId);
    });

final bookingStatusProvider = StreamProvider.family
    .autoDispose<Booking?, String>((ref, bookingId) {
      final repo = ref.watch(bookingRepositoryProvider);
      return repo.watchBooking(bookingId);
    });

final myBookingsProvider = StreamProvider.autoDispose<List<BookingWithDetails>>((
  ref,
) {
  final repo = ref.watch(bookingRepositoryProvider);
  return repo.watchMyBookings();
});

/// Drives [BookingFeedbackSheet]'s submit/skip actions.
final bookingFeedbackControllerProvider =
    StateNotifierProvider<BookingFeedbackController, AsyncValue<void>>((ref) {
      return BookingFeedbackController(ref);
    });

class BookingFeedbackController extends StateNotifier<AsyncValue<void>> {
  BookingFeedbackController(this._ref) : super(const AsyncData(null));

  final Ref _ref;

  Future<bool> submit({
    required String bookingId,
    required int venueRating,
    int? aiRating,
    String? notes,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(bookingRepositoryProvider);
      await repo.submitBookingFeedback(
        bookingId: bookingId,
        venueRating: venueRating,
        aiRating: aiRating,
        notes: notes,
      );
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  Future<bool> skip(String bookingId) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(bookingRepositoryProvider);
      await repo.skipBookingFeedback(bookingId);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}
