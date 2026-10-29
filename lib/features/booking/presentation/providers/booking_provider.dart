// lib/features/booking/presentation/providers/booking_provider.dart
import 'dart:async';
import 'package:flutter/material.dart'; // for Locale
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../data/booking_item_model.dart';
import '../../data/booking_model.dart';
import '../../data/booking_repository.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/cart_item.dart';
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

/// Every pending/confirmed booking's occupied window, across every seat
/// at this venue -- see BookingRepository.fetchSeatBookingWindows. Backs
/// both the seat grid's "someone else already asked for this one"
/// heads-up and the time-slot picker's per-slot availability (see
/// SeatDetailSheet). Polled rather than realtime (RLS on `bookings`
/// itself only exposes a diner's own rows, so there's no realtime
/// channel to subscribe to for other diners' bookings); autoDispose so
/// this stops polling the moment nothing's watching it anymore (leaving
/// the booking screen). 20s strikes a balance between "meaningfully
/// current" and not hammering the RPC while a diner sits on the seat grid.
final seatBookingWindowsProvider = StreamProvider.family
    .autoDispose<Map<String, List<SeatBookingWindow>>, String>((
      ref,
      venueId,
    ) async* {
      final repo = ref.watch(bookingRepositoryProvider);
      while (true) {
        yield await repo.fetchSeatBookingWindows(venueId);
        await Future.delayed(const Duration(seconds: 20));
      }
    });

final myBookingsProvider = StreamProvider.autoDispose<List<BookingWithDetails>>(
  (ref) {
    // Resubscribes for whoever is signed in now (empty for a guest).
    ref.watch(currentUserIdProvider);
    // ...and again on a language switch, for the venue names.
    final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
    final repo = ref.watch(bookingRepositoryProvider);
    return repo.watchMyBookings(languageCode: locale.languageCode);
  },
);

/// Ticks every 30 seconds while something watches it -- lets the booking
/// card's "Still coming?" prompt appear on its own once the reminder hour
/// starts, instead of waiting for some unrelated rebuild.
final clockTickProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now()),
);

/// A seat's photos -- see BookingRepository.fetchSeatPhotos. Shared by the
/// seat sheet and the AI's suggested-seat card, so opening the sheet from
/// that card reuses the card's already-loaded photos.
final seatPhotosProvider = FutureProvider.family
    .autoDispose<List<SeatPhoto>, String>((ref, seatId) {
      final repo = ref.watch(bookingRepositoryProvider);
      return repo.fetchSeatPhotos(seatId);
    });

/// The food order (if any) attached to a booking -- see
/// BookingRepository.fetchBookingItems.
final bookingItemsProvider = FutureProvider.family
    .autoDispose<List<BookingItem>, String>((ref, bookingId) {
      final repo = ref.watch(bookingRepositoryProvider);
      return repo.fetchBookingItems(bookingId);
    });

/// Drives editing the food order on an already-placed booking (the
/// "Add/edit food" action on a pending booking in [SeatDetailSheet]'s
/// _YourBookingCard) -- saving replaces the whole order and invalidates
/// [bookingItemsProvider] so the summary shown there picks it up.
final bookingItemsControllerProvider =
    StateNotifierProvider<BookingItemsController, AsyncValue<void>>((ref) {
      return BookingItemsController(ref);
    });

class BookingItemsController extends StateNotifier<AsyncValue<void>> {
  BookingItemsController(this._ref) : super(const AsyncData(null));

  final Ref _ref;

  Future<bool> save({
    required String bookingId,
    required String venueId,
    required List<CartItem> items,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(bookingRepositoryProvider);
      await repo.replaceBookingItems(
        bookingId: bookingId,
        venueId: venueId,
        items: items,
      );
      _ref.invalidate(bookingItemsProvider(bookingId));
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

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
