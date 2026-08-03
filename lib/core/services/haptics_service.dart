// lib/core/services/haptics_service.dart
import 'package:flutter/services.dart';

class HapticsService {
  HapticsService._();

  static bool enabled = true;

  static void tap() {
    if (enabled) HapticFeedback.lightImpact();
  }
}
