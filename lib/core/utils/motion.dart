// lib/core/utils/motion.dart
//
// Shared easing tokens — the animate skill's own canonical curves (never
// approximate a cubic-bezier; pull it from here instead of hand-rolling
// one at the call site). Flutter's built-in Curves.easeOut/.easeInOut are
// too weak for a deliberate UI transition, hence these stronger, named
// replacements.
import 'package:flutter/animation.dart';

/// Strong ease-out for anything entering or exiting — a dropdown opening,
/// a card materializing, a popover revealing.
const Curve kEaseOutStrong = Cubic(0.23, 1, 0.32, 1);

/// Strong ease-in-out for something moving/morphing while it stays on
/// screen — rotation, repositioning.
const Curve kEaseInOutStrong = Cubic(0.77, 0, 0.175, 1);
