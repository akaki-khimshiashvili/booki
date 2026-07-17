// lib/core/services/distance_service.dart
import 'package:geolocator/geolocator.dart';

class DistanceService {
  /// Returns distance in meters between two coordinates, or null if
  /// the user's location isn't available.
  static double? distanceMeters({
    required double? userLat,
    required double? userLng,
    required double destLat,
    required double destLng,
  }) {
    if (userLat == null || userLng == null) return null;
    return Geolocator.distanceBetween(userLat, userLng, destLat, destLng);
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m away';
    }
    final km = meters / 1000;
    return '${km.toStringAsFixed(1)} km away';
  }
}
