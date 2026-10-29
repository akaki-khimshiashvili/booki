// lib/features/booking/data/booking_repository.dart
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';
import '../../../core/utils/booking_window.dart';
import '../../../core/utils/tbilisi_time.dart';
import '../../../core/utils/venue_title.dart';
import 'booking_item_model.dart';
import 'booking_model.dart';
import 'cart_item.dart';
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

  /// Requests [seat] starting at [startTime] -- a seat can carry several
  /// bookings across a day as it turns over; see
  /// [isBookingSlotAvailable]/[bookingEndTime]'s doc comments in
  /// booking_window.dart for the actual turnover rule (an estimated
  /// dining length that governs the earliest a following booking can
  /// start, and a separate, shorter hard minimum that governs the latest
  /// one can start before whatever's already booked after it). Checks the
  /// seat's whole schedule for a conflict first -- via
  /// [fetchSeatBookingWindows]'s SECURITY DEFINER RPC rather than a plain
  /// `bookings` select, since RLS on `bookings` itself only exposes a
  /// diner's own rows and this needs to see every pending/confirmed
  /// booking on the seat regardless of whose it is. Still an app-level
  /// check only (not race-proof under concurrent requests), good enough
  /// until this needs a real DB-level exclusion constraint.
  ///
  /// [startTime] is a Georgia wall-clock reading (see tbilisi_time.dart's
  /// tbilisiNow()/its own doc comment) -- e.g. the picker's slot the diner
  /// tapped, built from bookableTimeSlots(now: tbilisiNow()) -- not yet a
  /// real instant. This is where it becomes one, via fromTbilisiWallClock,
  /// before it's checked against seatWindows' real DB instants or stored.
  Future<Booking> createBooking({
    required String venueId,
    required String seatId,
    required int partySize,
    required DateTime startTime,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AppFailure(
        'You must be logged in to book a table',
        code: 'not_logged_in',
      );
    }

    try {
      final startInstant = fromTbilisiWallClock(startTime);
      final windowsBySeat = await fetchSeatBookingWindows(venueId);
      final seatWindows = (windowsBySeat[seatId] ?? const [])
          .map((w) => (w.start, w.end))
          .toList();
      if (!isBookingSlotAvailable(startInstant, seatWindows)) {
        throw const AppFailure(
          'That seat is already booked, or too close to another booking, around this time',
          code: 'slot_taken',
        );
      }
      final endInstant = bookingEndTime(startInstant, seatWindows);

      final row = await _client
          .from('bookings')
          .insert({
            'venue_id': venueId,
            'seat_id': seatId,
            'user_id': userId,
            'party_size': partySize,
            'start_time': startInstant.toIso8601String(),
            'end_time': endInstant.toIso8601String(),
          })
          .select()
          .single();
      return Booking.fromJson(row);
    } on PostgrestException catch (e) {
      // The booking rate limit (20260914120000_booking_rate_limit.sql)
      // raises a plain P0001 — tagged here so the app can say it in the
      // diner's language instead of showing the database's English text.
      // Same for the phone-on-file check
      // (20261019120000_google_sign_in_and_required_phone.sql) and a date
      // the venue has closed (20261022140000_closed_dates_override_hours.sql),
      // and the double-booking / active-booking checks
      // (20261023160000_booking_server_rules.sql), plus the hours/cutoff
      // and inactive-venue checks (20261025120000_security_audit_fixes.sql).
      throw AppFailure(
        e.message,
        code: e.message.contains('Too many booking requests')
            ? 'rate_limited'
            : e.message.startsWith('phone_required')
            ? 'phone_required'
            : e.message.startsWith('venue_closed')
            ? 'venue_closed'
            : e.message.startsWith('slot_taken')
            ? 'slot_taken'
            : e.message.startsWith('booking_limit_reached')
            ? 'booking_limit_reached'
            : e.message.startsWith('outside_booking_hours')
            ? 'outside_booking_hours'
            : e.message.startsWith('venue_inactive')
            ? 'venue_inactive'
            : e.code,
      );
    }
  }

  /// Every pending/confirmed booking's occupied window, across every seat
  /// at [venueId] -- via get_seat_booking_windows, a narrow SECURITY
  /// DEFINER escape hatch that exposes just seat/status/time, never who
  /// (see that function's own doc comment). Backs both the seat grid's
  /// "someone else already asked for this one" heads-up and, more load-
  /// bearing, [createBooking]'s own conflict check above -- RLS on
  /// `bookings` scopes a plain select to "your own rows only", which
  /// can't see other diners' bookings to check against at all.
  Future<Map<String, List<SeatBookingWindow>>> fetchSeatBookingWindows(
    String venueId,
  ) async {
    try {
      final data = await _client.rpc(
        'get_seat_booking_windows',
        params: {'p_venue_id': venueId},
      );
      final result = <String, List<SeatBookingWindow>>{};
      for (final row in (data as List).cast<Map<String, dynamic>>()) {
        final seatId = row['seat_id'] as String;
        result
            .putIfAbsent(seatId, () => [])
            .add(
              SeatBookingWindow(
                status: row['status'] as String,
                start: DateTime.parse(row['start_time'] as String),
                end: DateTime.parse(row['end_time'] as String),
              ),
            );
      }
      return result;
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Attaches a food order to [bookingId] -- one row per cart line, each
  /// snapshotting the dish's current name/price (see the booking_items
  /// migration for why) rather than just storing a dish_id and looking it
  /// up live. A no-op for an empty cart so callers can call this
  /// unconditionally right after [createBooking] without checking first.
  Future<void> saveBookingItems({
    required String bookingId,
    required String venueId,
    required List<CartItem> items,
  }) async {
    if (items.isEmpty) return;
    try {
      await _client.from('booking_items').insert([
        for (final item in items)
          {
            'booking_id': bookingId,
            'venue_id': venueId,
            'dish_id': item.dish.id,
            'dish_name': item.dish.name,
            'unit_price': item.dish.price,
            'quantity': item.quantity,
          },
      ]);
    } on PostgrestException catch (e) {
      throw _bookingItemsFailure(e);
    }
  }

  /// guard_booking_item refuses a dish the venue marked unavailable today
  /// (20261026120000_dish_sold_out_today.sql) -- tagged so the booking
  /// sheet can tell the diner instead of a generic failure.
  static AppFailure _bookingItemsFailure(PostgrestException e) => AppFailure(
    e.message,
    code: e.message.startsWith('dish_unavailable')
        ? 'dish_unavailable'
        : e.code,
  );

  /// Dish ids [venueId] has marked unavailable today in booki-partner's
  /// Menu tab. A row only counts on the Georgian day it was marked (see
  /// the venue_dish_sold_out migration), so yesterday's are ignored --
  /// that's what puts every dish back on the menu at midnight.
  Future<Set<String>> fetchSoldOutDishIds(String venueId) async {
    try {
      final data = await _client
          .from('venue_dish_sold_out')
          .select('dish_id')
          .eq('venue_id', venueId)
          .eq('sold_out_on', _tbilisiTodayDate());
      return {
        for (final row in (data as List).cast<Map<String, dynamic>>())
          row['dish_id'] as String,
      };
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// [fetchSoldOutDishIds], re-read whenever the venue switches a dish on
  /// or off and again when the day changes in Georgia. Any realtime event
  /// just triggers a re-read: a DELETE only carries the dish id, so it
  /// can't be filtered by venue.
  Stream<Set<String>> watchSoldOutDishIds(String venueId) {
    late final StreamController<Set<String>> controller;
    RealtimeChannel? channel;
    Timer? dayTimer;

    Future<void> refresh() async {
      try {
        final ids = await fetchSoldOutDishIds(venueId);
        if (!controller.isClosed) controller.add(ids);
      } catch (e, st) {
        if (!controller.isClosed) controller.addError(e, st);
      }
    }

    void onChange(PostgresChangePayload _) => refresh();

    controller = StreamController<Set<String>>.broadcast(
      onListen: () {
        refresh();
        final venueFilter = PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'venue_id',
          value: venueId,
        );
        channel = _client
            .channel('dish-sold-out-$venueId')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'venue_dish_sold_out',
              filter: venueFilter,
              callback: onChange,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'venue_dish_sold_out',
              filter: venueFilter,
              callback: onChange,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.delete,
              schema: 'public',
              table: 'venue_dish_sold_out',
              callback: onChange,
            )
            .subscribe();
        var day = _tbilisiTodayDate();
        dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
          final today = _tbilisiTodayDate();
          if (today != day) {
            day = today;
            refresh();
          }
        });
      },
      onCancel: () {
        dayTimer?.cancel();
        final ch = channel;
        if (ch != null) _client.removeChannel(ch);
      },
    );

    return controller.stream;
  }

  /// Today's date in Georgia as "YYYY-MM-DD", matching sold_out_on.
  static String _tbilisiTodayDate() {
    final now = toTbilisi(DateTime.now());
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  /// [seatId]'s photos, in the order the venue arranged them (the first
  /// one is the seat's "main" photo).
  Future<List<SeatPhoto>> fetchSeatPhotos(String seatId) async {
    try {
      final data = await _client
          .from('seat_photos')
          .select('id, storage_path')
          .eq('seat_id', seatId)
          .order('sort_order')
          .order('created_at');
      return (data as List)
          .map((row) => SeatPhoto.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// The food order attached to [bookingId], if any -- shown alongside the
  /// booking itself (see BookingStatusBanner / _YourBookingCard in
  /// seat_detail_sheet.dart) rather than through a live seat/booking
  /// stream, since an order doesn't change once placed except through the
  /// app's own edit flow, which re-fetches this directly.
  Future<List<BookingItem>> fetchBookingItems(String bookingId) async {
    try {
      final data = await _client
          .from('booking_items')
          .select('id, booking_id, dish_id, dish_name, unit_price, quantity')
          .eq('booking_id', bookingId)
          .order('created_at');
      return (data as List)
          .map((row) => BookingItem.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Replaces [bookingId]'s whole food order with [items] -- used by the
  /// "edit order" flow on an already-placed order (delete-then-reinsert is
  /// simpler and just as correct as diffing line by line for a list this
  /// small). Deleting down to an empty order is a valid way to cancel food
  /// without cancelling the seat itself, so this runs even for an empty
  /// [items].
  Future<void> replaceBookingItems({
    required String bookingId,
    required String venueId,
    required List<CartItem> items,
  }) async {
    // One transaction (replace_booking_items): if a new line is refused --
    // a dish taken off the menu, or the booking just stopped being pending
    // -- the old order stays instead of being deleted with nothing in its
    // place. Name, price and venue are filled in by the database.
    try {
      await _client.rpc(
        'replace_booking_items',
        params: {
          'p_booking_id': bookingId,
          'p_items': [
            for (final item in items)
              {'dish_id': item.dish.id, 'quantity': item.quantity},
          ],
        },
      );
    } on PostgrestException catch (e) {
      throw _bookingItemsFailure(e);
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
  ///
  /// The venue's cover photo isn't a column on `venues` itself — it lives
  /// in `media` (one row per photo, flagged `is_cover`) — so it can't be
  /// embedded in the same PostgREST select and is fetched as a second
  /// batched query instead, same pattern as
  /// ChatRepository.fetchVenuesByIds.
  Future<List<BookingWithDetails>> fetchMyBookings({
    required String languageCode,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];
    try {
      final since = DateTime.now().subtract(const Duration(days: 30));
      final data = await _client
          .from('bookings')
          .select(
            'id, seat_id, venue_id, party_size, start_time, end_time, status, feedback_prompted_at, decline_reason, decline_note, guest_confirmed_at, seats(name, floor), venues(title, title_en, title_ka)',
          )
          .eq('user_id', userId)
          .isFilter('hidden_by_customer_at', null)
          .gte('start_time', since.toUtc().toIso8601String())
          .order('start_time');
      final rows = (data as List).cast<Map<String, dynamic>>();

      final venueIds = rows
          .map((r) => r['venue_id'] as String)
          .toSet()
          .toList();
      final coverPathByVenueId = <String, String?>{};
      if (venueIds.isNotEmpty) {
        final mediaData = await _client
            .from('media')
            .select('venue_id, storage_path')
            .inFilter('venue_id', venueIds)
            .eq('is_cover', true);
        for (final m in (mediaData as List).cast<Map<String, dynamic>>()) {
          coverPathByVenueId[m['venue_id'] as String] =
              m['storage_path'] as String?;
        }
      }

      return rows.map((row) {
        final venue = row['venues'] as Map<String, dynamic>?;
        if (venue != null) {
          venue['cover_image_path'] = coverPathByVenueId[row['venue_id']];
          venue['title'] = localizedVenueTitle(
            venue,
            languageCode,
            fallback: 'Venue',
          );
        }
        return BookingWithDetails.fromJson(row);
      }).toList();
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

  /// The diner's answer to the one-hour "Still coming?" reminder: [coming]
  /// records that they're on their way (the venue sees it in
  /// booki-partner); otherwise the booking is cancelled and its seat freed
  /// up. See respond_to_booking_reminder, which checks ownership and that
  /// the booking is still confirmed.
  Future<void> respondToArrivalReminder({
    required String bookingId,
    required bool coming,
  }) async {
    try {
      await _client.rpc(
        'respond_to_booking_reminder',
        params: {'p_booking_id': bookingId, 'p_coming': coming},
      );
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Withdraws a pending request before the venue answers it. Only a
  /// pending request can be deleted (guard_booking_delete); a past or
  /// declined booking is removed from the list with [hideBookings].
  Future<void> deleteBooking(String bookingId) async {
    try {
      await _client.from('bookings').delete().eq('id', bookingId);
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Removes declined or past bookings from the diner's own list (swipe,
  /// and "clear all" in one round trip). They're hidden
  /// (hide_my_bookings), not deleted: the venue keeps its record and its
  /// Booki stats. Anything still active is silently skipped by the
  /// database rather than failing the whole batch.
  Future<void> hideBookings(List<String> bookingIds) async {
    if (bookingIds.isEmpty) return;
    try {
      await _client.rpc(
        'hide_my_bookings',
        params: {'p_booking_ids': bookingIds},
      );
    } on PostgrestException catch (e) {
      throw AppFailure(e.message, code: e.code);
    }
  }

  /// Re-runs [fetchMyBookings] on load and whenever any of the user's
  /// bookings change, via a raw realtime channel (not `.stream()`, since
  /// that convenience wrapper can't carry the venue/seat join above).
  Stream<List<BookingWithDetails>> watchMyBookings({
    required String languageCode,
  }) {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return Stream.value(const []);

    late final StreamController<List<BookingWithDetails>> controller;
    RealtimeChannel? channel;

    Future<void> refresh() async {
      try {
        final bookings = await fetchMyBookings(languageCode: languageCode);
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
