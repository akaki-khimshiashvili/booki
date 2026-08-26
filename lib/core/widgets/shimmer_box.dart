// lib/core/widgets/shimmer_box.dart
import 'package:flutter/material.dart';

// Deliberately NOT drawn from the theme's tonal surface scale — this
// app's dark palette sets colorScheme.surfaceContainerHigh and
// surfaceContainerHighest to the exact same color (see AppTheme.dark),
// so an effect built from those two would animate between a color and
// itself: technically running, invisible in practice.
Color _shimmerBase(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return isDark ? const Color(0xFF2A2A30) : const Color(0xFFE4E6E1);
}

/// The glow blended into [_shimmerBase] at peak breath — a gentle
/// lightening, not a separate bright tone.
Color _shimmerGlow(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Color.alphaBlend(
    Colors.white.withValues(alpha: isDark ? 0.16 : 0.55),
    _shimmerBase(context),
  );
}

/// Self-contained loading placeholder — no third-party package, and
/// deliberately not a sweeping line. A soft diagonal sheen sits fixed
/// across [child] (top-left to bottom-right, the way light catches
/// brushed metal or pearl) and slowly breathes in and out — the same
/// calm, static-position pulse used for skeleton states in Linear,
/// Vercel and Notion, rather than a shimmer streak traveling across the
/// surface. Nothing moves sideways; only the glow's intensity rises and
/// falls, evenly, across the whole shape at once.
class AppShimmer extends StatefulWidget {
  final Widget child;

  const AppShimmer({super.key, required this.child});

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _breath;
  bool? _reduceMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
    _breath = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion == reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      // Reduced motion means fewer/gentler, not zero (apple-design §14,
      // animate's reduced-motion rule): hold a fixed, quiet glow instead
      // of breathing — a loading region still reads as distinct from
      // settled content without the oscillation.
      _controller.stop();
      _controller.value = 0.35;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = _shimmerBase(context);
    final glow = _shimmerGlow(context);

    return AnimatedBuilder(
      animation: _breath,
      builder: (context, child) {
        final t = _breath.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(base, glow, t * 0.5)!,
              Color.lerp(base, glow, t)!,
              Color.lerp(base, glow, t * 0.5)!,
            ],
          ).createShader(bounds),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// A single rounded placeholder block — the basic unit a text-line or
/// avatar skeleton is built from, painted in the same base tone
/// [AppShimmer] breathes its glow across. For a full-bleed photo
/// placeholder, a plain `Container(color: ...)` in any opaque color
/// works just as well, sized by its parent — [AppShimmer] paints over
/// whatever's opaque underneath, so the exact fill color never actually
/// shows through.
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: _shimmerBase(context),
        borderRadius: borderRadius,
      ),
    );
  }
}
