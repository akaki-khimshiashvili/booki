// lib/features/booking/data/booking_model.dart
import '../../../core/config/supabase_config.dart';

class Booking {
  final String id;
  final String seatId;
  final String venueId;
  final int partySize;
  final DateTime startTime;
  final DateTime? endTime;
  final String status;
  final DateTime? feedbackPromptedAt;

  /// Set together with status='cancelled' by whoever declined this --
  /// 'food_unavailable' (staff had flagged dish(es) unavailable; see
  /// [declineNote] for which), 'seat_conflict' (a different pending
  /// request on the same seat/overlapping time got accepted first,
  /// declined automatically rather than by a staff choice), or null/other
  /// for a plain decline with no specific reason given. See
  /// BookingOutcomeListener for where this actually gets shown.
  final String? declineReason;

  /// Only meaningful when [declineReason] is 'food_unavailable' -- the
  /// comma-joined names of the dish(es) staff marked unavailable.
  final String? declineNote;

  /// When the diner answered the one-hour "Still coming?" reminder with
  /// "I'm coming" (see respond_to_booking_reminder) -- null until then.
  final DateTime? guestConfirmedAt;

  const Booking({
    required this.id,
    required this.seatId,
    required this.venueId,
    required this.partySize,
    required this.startTime,
    this.endTime,
    required this.status,
    this.feedbackPromptedAt,
    this.declineReason,
    this.declineNote,
    this.guestConfirmedAt,
  });

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';
  bool get isDeclined => status == 'cancelled';
  // Set when the venue releases the seat a confirmed booking was on —
  // see venue-seat-grid.tsx's updateStatus in booki-partner.
  bool get isCompleted => status == 'completed';

  /// The reservation's time window has passed — the venue either never
  /// responded in time or the confirmed slot is over.
  bool get isExpired => DateTime.now().isAfter(endTime ?? startTime);

  /// Currently confirmed and still within its time window — a locked-in
  /// reservation the venue is honoring right now. Can't be removed until
  /// it's "lifted off from the venue" (expires, is declined, or the venue
  /// releases the seat early).
  bool get isActive => isConfirmed && !isExpired;

  /// Declined, completed, or its time has passed — nothing left to act on.
  bool get isResolved => isDeclined || isCompleted || isExpired;

  /// The seat has been released and we haven't asked for post-dining
  /// feedback yet (submitted or skipped) — see submit_booking_feedback /
  /// skip_booking_feedback. Drives the automatic feedback popup.
  bool get needsFeedback => isCompleted && feedbackPromptedAt == null;

  /// Anything except a locked-in active reservation: a still-pending
  /// request the venue hasn't committed to yet (so the user can withdraw
  /// it any time), or a resolved (declined/expired) one to clear away.
  bool get isDeletable => !isActive;

  /// How long before a confirmed booking the "Still coming?" reminder
  /// fires (as a scheduled notification) and the booking card starts
  /// asking for an answer.
  static const reminderLead = Duration(hours: 1);

  DateTime get reminderAt => startTime.subtract(reminderLead);

  /// Confirmed, not answered yet, and inside the reminder window -- from an
  /// hour before the start until the booking's time is over.
  bool needsArrivalAnswer(DateTime now) =>
      isConfirmed &&
      guestConfirmedAt == null &&
      !now.isBefore(reminderAt) &&
      !isExpired;

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] as String,
      seatId: json['seat_id'] as String,
      venueId: json['venue_id'] as String,
      partySize: (json['party_size'] as num?)?.toInt() ?? 1,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: json['end_time'] != null
          ? DateTime.parse(json['end_time'] as String)
          : null,
      status: json['status'] as String? ?? 'pending',
      feedbackPromptedAt: json['feedback_prompted_at'] != null
          ? DateTime.parse(json['feedback_prompted_at'] as String)
          : null,
      declineReason: json['decline_reason'] as String?,
      declineNote: json['decline_note'] as String?,
      guestConfirmedAt: json['guest_confirmed_at'] != null
          ? DateTime.parse(json['guest_confirmed_at'] as String)
          : null,
    );
  }
}

/// A booking joined with the venue/seat names needed to display it outside
/// the venue's own booking screen (e.g. the home screen's "Your bookings").
class BookingWithDetails {
  final Booking booking;
  final String venueTitle;
  final String seatName;
  final String? seatFloor;
  final String? venueCoverImagePath;

  const BookingWithDetails({
    required this.booking,
    required this.venueTitle,
    required this.seatName,
    this.seatFloor,
    this.venueCoverImagePath,
  });

  factory BookingWithDetails.fromJson(Map<String, dynamic> json) {
    final seat = json['seats'] as Map<String, dynamic>?;
    final venue = json['venues'] as Map<String, dynamic>?;
    return BookingWithDetails(
      booking: Booking.fromJson(json),
      venueTitle: venue?['title'] as String? ?? 'Venue',
      seatName: seat?['name'] as String? ?? 'Seat',
      seatFloor: seat?['floor'] as String?,
      venueCoverImagePath: venue?['cover_image_path'] as String?,
    );
  }

  /// Same public-URL derivation as [Venue.coverImageUrl] — the venue's
  /// photo, so a booking reads as "who/where it's with" rather than a
  /// generic seat icon.
  String? get venueCoverImageUrl {
    final path = venueCoverImagePath;
    if (path == null) return null;
    return SupabaseConfig.client.storage.from('venue-media').getPublicUrl(path);
  }
}
