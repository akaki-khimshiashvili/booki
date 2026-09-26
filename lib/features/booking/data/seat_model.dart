// lib/features/booking/data/seat_model.dart
import '../../../core/config/supabase_config.dart';

class Seat {
  final String id;
  final String venueId;
  final String? name;
  final String? description;
  final List<String> seatType;
  final int capacityMin;
  final int capacityMax;
  final String status;
  final String? floor;

  const Seat({
    required this.id,
    required this.venueId,
    this.name,
    this.description,
    required this.seatType,
    required this.capacityMin,
    required this.capacityMax,
    required this.status,
    this.floor,
  });

  bool get isOutdoor => seatType.contains('outdoor');
  bool get isAvailable => status == 'available';

  factory Seat.fromJson(Map<String, dynamic> json) {
    return Seat(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      name: json['name'] as String?,
      description: json['description'] as String?,
      seatType: (json['seat_type'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      capacityMin: (json['capacity_min'] as num?)?.toInt() ?? 1,
      capacityMax: (json['capacity_max'] as num?)?.toInt() ?? 1,
      status: json['status'] as String? ?? 'available',
      floor: json['floor'] as String?,
    );
  }
}

/// One pending/confirmed booking's occupied window on a seat, as returned
/// by get_seat_booking_windows -- deliberately just enough to check
/// scheduling conflicts and show a heads-up (see
/// BookingRepository.fetchSeatBookingWindows / isBookingSlotAvailable),
/// never anything identifying who it's for.
class SeatBookingWindow {
  final String status;
  final DateTime start;
  final DateTime end;

  const SeatBookingWindow({
    required this.status,
    required this.start,
    required this.end,
  });
}

/// One of a seat's photos, uploaded by the venue in booki-partner (or by
/// an admin) -- shown in the seat sheet and on the AI's suggested-seat
/// card. Files live in the public venue-media bucket like every other
/// venue photo.
class SeatPhoto {
  final String id;
  final String storagePath;

  const SeatPhoto({required this.id, required this.storagePath});

  String get url => SupabaseConfig.client.storage
      .from('venue-media')
      .getPublicUrl(storagePath);

  factory SeatPhoto.fromJson(Map<String, dynamic> json) {
    return SeatPhoto(
      id: json['id'] as String,
      storagePath: json['storage_path'] as String,
    );
  }
}
