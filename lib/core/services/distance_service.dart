// lib/core/services/distance_service.dart
import 'package:geolocator/geolocator.dart';
import '../../l10n/generated/app_localizations.dart';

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

  static String formatDistance(AppLocalizations l10n, double meters) {
    if (meters < 1000) {
      return l10n.offersDistanceMeters(meters.round());
    }
    final km = meters / 1000;
    return l10n.offersDistanceKm(km.toStringAsFixed(1));
  }
}
