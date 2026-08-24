// lib/features/booking/data/booking_repository.dart
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import 'booking_model.dart';
import 'seat_model.dart';

class BookingRepository {
  final _client = SupabaseConfig.client;

  Future<List<Seat>> fetchBookableSeats(String venueId) async {
    try {
      final data = await _client
          .from('seats')
          .select(
            'id, venue_id, name, description, seat_type, capacity_min, capacity_max, status, floor',
          )
          .eq('venue_id', venueId)
          .eq('is_bookable', true);
      return (data as List)
          .map((row) => Seat.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Stream<List<Seat>> watchBookableSeats(String venueId) {
    return _client
        .from('seats')
        .stream(primaryKey: ['id'])
        .eq('venue_id', venueId)
        .map(
          (rows) => rows
              .where((row) => row['is_bookable'] == true)
              .map(Seat.fromJson)
              .toList(),
        );
  }

  /// Requests [seat] for [startTime]..[startTime]+[duration]. Checks for an
  /// overlapping pending/confirmed booking on the same seat first — an
  /// app-level check only (not race-proof under concurrent requests), good
  /// enough until this needs a real DB-level exclusion constraint.
  Future<Booking> createBooking({
    required String venueId,
    required String seatId,
    required int partySize,
    required DateTime startTime,
    Duration duration = const Duration(hours: 2),
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AppFailure('You must be logged in to book a table');
    }
    final endTime = startTime.add(duration);
    // startTime is built from wall-clock picks (see booking_window.dart's
    // bookableTimeSlots / DateTime.now()), i.e. a *local* DateTime.
    // toIso8601String() on a local DateTime has no 'Z'/offset at all, so
    // Postgres was reading e.g. "14:30" local as if it were already
    // "14:30 UTC" -- 4 hours off for anyone not on UTC. .toUtc() first makes
    // the instant explicit and correct regardless of device timezone; keep
    // this paired with the .toLocal() in seat_detail_sheet.dart's
    // formatBookingDateTime, which un-does exactly this on the way back out.
    final startTimeUtc = startTime.toUtc();
    final endTimeUtc = endTime.toUtc();

    try {
      final overlapping = await _client
          .from('bookings')
          .select('id')
          .eq('seat_id', seatId)
          .inFilter('status', ['pending', 'confirmed'])
          .lt('start_time', endTimeUtc.toIso8601String())
          .gt('end_time', startTimeUtc.toIso8601String());
      if ((overlapping as List).isNotEmpty) {
        throw const AppFailure('That seat is already booked around this time');
      }

      final row = await _client
          .from('bookings')
          .insert({
            'venue_id': venueId,
            'seat_id': seatId,
            'user_id': userId,
            'party_size': partySize,
            'start_time': startTimeUtc.toIso8601String(),
            'end_time': endTimeUtc.toIso8601String(),
          })
          .select()
          .single();
      return Booking.fromJson(row);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  Stream<Booking?> watchBooking(String bookingId) {
    return _client
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('id', bookingId)
        .map((rows) => rows.isEmpty ? null : Booking.fromJson(rows.first));
  }

  /// The current user's recent bookings — pending/confirmed ones plus any
  /// expired/declined ones the user hasn't swiped away yet (bounded to the
  /// last 30 days so that list can't grow unbounded), with venue/seat names
  /// joined in for display. `.stream()` can't express that join, so this is
  /// a plain fetch — see [watchMyBookings] for the live version.
  Future<List<BookingWithDetails>> fetchMyBookings() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];
    try {
      final since = DateTime.now().subtract(const Duration(days: 30));
      final data = await _client
          .from('bookings')
          .select(
            'id, seat_id, venue_id, party_size, start_time, end_time, status, feedback_prompted_at, seats(name), venues(title)',
          )
          .eq('user_id', userId)
          .gte('start_time', since.toUtc().toIso8601String())
          .order('start_time');
      return (data as List)
          .map(
            (row) => BookingWithDetails.fromJson(row as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Submits (or, if already submitted, edits) post-dining feedback for a
  /// completed booking — a 1-5 venue rating, an optional 1-10 "how good was
  /// the AI's suggestion" score, and optional notes. Stored hidden in the
  /// venue's review system (never shown publicly) purely to sharpen future
  /// AI chat recommendations — see submit_booking_feedback in the DB and
  /// ai-chat's verified-diner re-rank. Server-side enforces booking
  /// ownership and that the booking is actually completed.
  Future<void> submitBookingFeedback({
    required String bookingId,
    required int venueRating,
    int? aiRating,
    String? notes,
  }) async {
    try {
      await _client.rpc(
        'submit_booking_feedback',
        params: {
          'p_booking_id': bookingId,
          'p_venue_rating': venueRating,
          'p_ai_rating': aiRating,
          'p_notes': notes,
        },
      );
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Marks the feedback prompt as resolved without leaving a review, so it
  /// won't be shown again for this booking.
  Future<void> skipBookingFeedback(String bookingId) async {
    try {
      await _client.rpc(
        'skip_booking_feedback',
        params: {'p_booking_id': bookingId},
      );
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Only succeeds for a declined booking or one whose time has passed —
  /// enforced by RLS ("Customers can delete their own expired or declined
  /// bookings"), not just this client-side check.
  Future<void> deleteBooking(String bookingId) async {
    try {
      await _client.from('bookings').delete().eq('id', bookingId);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Re-runs [fetchMyBookings] on load and whenever any of the user's
  /// bookings change, via a raw realtime channel (not `.stream()`, since
  /// that convenience wrapper can't carry the venue/seat join above).
  Stream<List<BookingWithDetails>> watchMyBookings() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return Stream.value(const []);

    late final StreamController<List<BookingWithDetails>> controller;
    RealtimeChannel? channel;

    Future<void> refresh() async {
      try {
        final bookings = await fetchMyBookings();
        if (!controller.isClosed) controller.add(bookings);
      } catch (e, st) {
        if (!controller.isClosed) controller.addError(e, st);
      }
    }

    controller = StreamController<List<BookingWithDetails>>.broadcast(
      onListen: () {
        refresh();
        channel = _client
            .channel('my-bookings-$userId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'bookings',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'user_id',
                value: userId,
              ),
              callback: (_) => refresh(),
            )
            .subscribe();
      },
      onCancel: () {
        final ch = channel;
        if (ch != null) _client.removeChannel(ch);
      },
    );

    return controller.stream;
  }
}
