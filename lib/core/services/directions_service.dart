// lib/core/services/directions_service.dart
import 'package:url_launcher/url_launcher.dart';

enum NavApp { googleMaps, appleMaps, waze }

class DirectionsService {
  static Future<void> launchDirections({
    required NavApp app,
    required double destLat,
    required double destLng,
    double? originLat,
    double? originLng,
  }) async {
    final Uri uri;

    switch (app) {
      case NavApp.googleMaps:
        uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1'
          '${originLat != null && originLng != null ? '&origin=$originLat,$originLng' : ''}'
          '&destination=$destLat,$destLng'
          '&travelmode=driving',
        );
        break;
      case NavApp.appleMaps:
        uri = Uri.parse(
          'https://maps.apple.com/?'
          '${originLat != null && originLng != null ? 'saddr=$originLat,$originLng&' : ''}'
          'daddr=$destLat,$destLng&dirflg=d',
        );
        break;
      case NavApp.waze:
        uri = Uri.parse(
          'https://waze.com/ul?ll=$destLat,$destLng&navigate=yes',
        );
        break;
    }

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open navigation app');
    }
  }
}
