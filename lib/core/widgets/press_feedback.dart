// lib/core/widgets/press_feedback.dart
import 'package:flutter/material.dart';

/// Wraps any tappable child with an immediate press-scale dip
/// (apple-design §1 — feedback starts on press, not on release), without
/// intercepting the tap itself. A [Listener] only *observes* pointer
/// events rather than competing for them in the gesture arena, so the
/// wrapped widget's own ripple, focus, and tap handling stay untouched.
class PressFeedback extends StatefulWidget {
  final Widget child;
  final double scale;

  const PressFeedback({super.key, required this.child, this.scale = 0.96});

  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
