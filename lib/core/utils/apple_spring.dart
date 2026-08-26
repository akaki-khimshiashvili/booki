// lib/core/utils/apple_spring.dart
import 'dart:math' as math;

import 'package:flutter/physics.dart';

/// Converts Apple's designer-friendly damping-ratio/response spring pair
/// (see the apple-design skill's spring table — e.g. damping `1.0`,
/// response `0.4` for a critically damped "move/reposition") into the
/// mass/stiffness/damping triplet Flutter's [SpringSimulation] wants.
///
/// Response is the settle-speed knob (lower = snappier), damping ratio
/// controls overshoot (`1.0` = no bounce; below that oscillates).
SpringDescription appleSpring({
  double dampingRatio = 1.0,
  double response = 0.4,
  double mass = 1.0,
}) {
  final angularFrequency = 2 * math.pi / response;
  return SpringDescription(
    mass: mass,
    stiffness: mass * angularFrequency * angularFrequency,
    damping: 4 * math.pi * dampingRatio * mass / response,
  );
}
