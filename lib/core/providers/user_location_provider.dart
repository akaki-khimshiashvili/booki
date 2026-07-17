// lib/core/providers/user_location_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../services/location_service.dart';

final userPositionProvider = FutureProvider.autoDispose<Position?>((ref) async {
  return LocationService.getCurrentPosition();
});
