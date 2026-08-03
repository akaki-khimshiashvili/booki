// lib/core/theme/haptic_splash_factory.dart
import 'package:flutter/material.dart';
import '../services/haptics_service.dart';

/// Wraps the standard ripple so every Material tap target (buttons,
/// InkWell, ListTile, Chip, ...) gets haptic feedback for free, gated by
/// [HapticsService.enabled], without touching each call site individually.
class HapticInkSplashFactory extends InteractiveInkFeatureFactory {
  const HapticInkSplashFactory();

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) {
    HapticsService.tap();
    return InkRipple.splashFactory.create(
      controller: controller,
      referenceBox: referenceBox,
      position: position,
      color: color,
      textDirection: textDirection,
      containedInkWell: containedInkWell,
      rectCallback: rectCallback,
      borderRadius: borderRadius,
      customBorder: customBorder,
      radius: radius,
      onRemoved: onRemoved,
    );
  }
}
