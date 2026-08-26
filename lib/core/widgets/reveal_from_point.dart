// lib/core/widgets/reveal_from_point.dart
import 'package:flutter/material.dart';
import '../utils/motion.dart';

/// Opens [builder] anchored to [origin] — a screen point, typically the
/// tapped row's own center — so the content grows out of where the user
/// touched instead of fading in centered or sliding up from the bottom
/// (apple-design §7: "anchor interactions to their source... set
/// transform-origin to the trigger", the same origin-awareness a popover
/// or menu gets). Never starts from `scale(0)` — nothing in the real
/// world appears from nothing — and skips the scale entirely under
/// reduced motion, keeping just a quick cross-fade.
Future<T?> showRevealFromPoint<T>({
  required BuildContext context,
  required Offset origin,
  required WidgetBuilder builder,
}) {
  final screenSize = MediaQuery.of(context).size;
  final reduceMotion = MediaQuery.of(context).disableAnimations;

  // Origin in -1..1 space, which is what Alignment/Transform expect —
  // this is what lets the reveal grow from the exact row that was tapped
  // instead of always the screen's center.
  final alignment = Alignment(
    ((origin.dx / screenSize.width) * 2 - 1).clamp(-1.0, 1.0),
    ((origin.dy / screenSize.height) * 2 - 1).clamp(-1.0, 1.0),
  );

  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) =>
          builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reduceMotion) {
          return FadeTransition(opacity: animation, child: child);
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: kEaseOutStrong,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            // 0.85 → 1.0, never 0 — see the doc comment above.
            scale: Tween<double>(
              begin: 0.85,
              end: 1.0,
            ).animate(curved),
            alignment: alignment,
            child: child,
          ),
        );
      },
    ),
  );
}
