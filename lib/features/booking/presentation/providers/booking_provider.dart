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
