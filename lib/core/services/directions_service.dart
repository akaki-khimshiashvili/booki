// lib/core/services/directions_service.dart
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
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
    if (app == NavApp.googleMaps) {
      await _launchGoogleMaps(
        destLat: destLat,
        destLng: destLng,
        originLat: originLat,
        originLng: originLng,
      );
      return;
    }

    final Uri uri;
    switch (app) {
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
      case NavApp.googleMaps:
        throw StateError('handled above');
    }

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open navigation app');
    }
  }

  /// The universal `https://www.google.com/maps/...` link often resolves to
  /// the browser instead of the Maps app on Android, since implicit intent
  /// resolution doesn't reliably prefer it over the default browser. On
  /// Android we target the Maps app directly via its `google.navigation:`
  /// intent, falling back to the web URL (any platform, or if the app isn't
  /// installed).
  static Future<void> _launchGoogleMaps({
    required double destLat,
    required double destLng,
    double? originLat,
    double? originLng,
  }) async {
    if (!kIsWeb && Platform.isAndroid) {
      final appUri = Uri.parse('google.navigation:q=$destLat,$destLng&mode=d');
      if (await launchUrl(appUri, mode: LaunchMode.externalNonBrowserApplication)) {
        return;
      }
    }

    final webUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '${originLat != null && originLng != null ? '&origin=$originLat,$originLng' : ''}'
      '&destination=$destLat,$destLng'
      '&travelmode=driving',
    );

    if (!await launchUrl(webUri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open navigation app');
    }
  }
}
