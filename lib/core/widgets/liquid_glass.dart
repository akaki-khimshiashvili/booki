// lib/core/widgets/liquid_glass.dart
//
// Shared "liquid glass" material for pills, chips, and buttons — the same
// glossy, hairline-bordered language introduced on the floating bottom nav
// bar (see AppBottomNav._GlossyPill): a soft diagonal gloss and a bright
// specular sheen along the top edge, like light catching curved glass.
// Pulled out here so filter chips, the segmented pill tab bar, and primary
// CTA buttons all read as the same material instead of each rolling its
// own flat Material fill.
//
// Deliberately opaque, not translucent — [tinted]/neutral fills stay at
// (near-)full alpha; the glass identity comes from the sheen + border +
// gradient, not from washing out contrast against whatever happens to sit
// behind them. That matters here because these are small, standalone
// surfaces (chips scattered in a Wrap, a CTA button inline in a sheet) with
// nothing worth backdrop-blurring behind them — unlike the nav bar, which
// genuinely floats over scrolling content. See `GlassBlurPanel` below for
// the real-backdrop-blur variant, for surfaces that do float over content.
import 'dart:ui';

import 'package:flutter/material.dart';

import 'press_feedback.dart';

class GlassSurface extends StatelessWidget {
  final Widget child;

  /// Neutral glass (a glossy `surfaceContainerHigh`) when false; accent
  /// glass (a glossy `colorScheme.primary`) when true — the
  /// "selected/active" state for a chip, or the fill for a primary CTA.
  final bool tinted;
  final BorderRadius borderRadius;
  final List<BoxShadow>? boxShadow;

  /// Overrides the computed hairline border — e.g. an accent ring while a
  /// composer beneath this surface has focus. Animates in over
  /// [borderAnimationDuration] rather than popping (apple-design §1/§14 —
  /// no instant state changes), same as every other state change in the app.
  final Color? borderColor;
  final double borderWidth;
  final Duration borderAnimationDuration;

  const GlassSurface({
    super.key,
    required this.child,
    this.tinted = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.boxShadow,
    this.borderColor,
    this.borderWidth = 1,
    this.borderAnimationDuration = const Duration(milliseconds: 180),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final base = tinted ? colorScheme.primary : colorScheme.surfaceContainerHigh;

    // Diagonal gloss: a touch lighter at the top-left "catch light"
    // corner, a touch deeper at the bottom-right. Purely a lightness
    // shift on top of a fully opaque base, so it never costs contrast —
    // unlike the nav bar's pill, this surface carries its own text/icon
    // directly with no blurred backdrop underneath to cushion it.
    final fillColors = [
      Color.lerp(base, Colors.white, isDark ? 0.08 : (tinted ? 0.10 : 0.12))!,
      base,
      Color.lerp(base, Colors.black, isDark ? (tinted ? 0.10 : 0.10) : (tinted ? 0.06 : 0.03))!,
    ];

    final defaultBorderColor = tinted
        ? (isDark
              ? Colors.white.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.55))
        : (isDark
              ? Colors.white.withValues(alpha: 0.12)
              : colorScheme.outline.withValues(alpha: 0.6));
    final resolvedBorderColor = borderColor ?? defaultBorderColor;

    final sheenAlpha = tinted
        ? (isDark ? 0.18 : 0.24)
        : (isDark ? 0.05 : 0.16);

    Widget glass = AnimatedContainer(
      duration: borderAnimationDuration,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fillColors,
          stops: const [0.0, 0.5, 1.0],
        ),
        border: Border.all(color: resolvedBorderColor, width: borderWidth),
      ),
      child: Stack(
        children: [
          // Specular highlight hugging the top edge, fading out by
          // mid-height — the "glossy shine" on top of the glass.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: sheenAlpha),
                      Colors.white.withValues(alpha: 0),
                    ],
                    stops: const [0.0, 0.55],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );

    glass = ClipRRect(borderRadius: borderRadius, child: glass);

    if (boxShadow != null) {
      glass = DecoratedBox(
        decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: boxShadow),
        child: glass,
      );
    }

    return glass;
  }
}

/// The real-backdrop-blur variant of the glass material — for surfaces
/// that genuinely float over other content (see [AppBottomNav]'s track).
/// Kept separate from [GlassSurface] since `BackdropFilter` saves an extra
/// compositing layer per instance: worth it once per screen for something
/// that floats over scrolling content, wasteful (and visually a no-op,
/// since there's only flat sheet background behind it) for a chip in a
/// `Wrap` or a button sitting inline in a list.
class GlassBlurPanel extends StatelessWidget {
  final Widget child;
  final bool tinted;
  final BorderRadius borderRadius;
  final double blurSigma;
  final List<BoxShadow>? boxShadow;

  const GlassBlurPanel({
    super.key,
    required this.child,
    this.tinted = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.blurSigma = 18,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final tint = tinted
        ? colorScheme.primary.withValues(alpha: isDark ? 0.30 : 0.20)
        : (isDark
              ? colorScheme.surface.withValues(alpha: 0.32)
              : colorScheme.surfaceContainerHigh.withValues(alpha: 0.88));
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : colorScheme.outline.withValues(alpha: 0.6);

    Widget glass = ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: tint,
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );

    if (boxShadow != null) {
      glass = DecoratedBox(
        decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: boxShadow),
        child: glass,
      );
    }

    return glass;
  }
}

/// A small glass badge for a pill floating over a photo — the venue card's
/// price and open/closed badges, and any similar "chip on top of an image"
/// spot. Fixed dark tint regardless of the app's light/dark theme (the
/// photo's own scrim is what this sits on, not the page background), with
/// a real backdrop blur — unlike [GlassSurface]'s chips, there's genuine
/// varied photo content behind these worth refracting. Stays dark enough
/// on average to guarantee the white text/icon convention these badges use
/// reads clearly over any photo, bright or dark; the sheen is a thin catch
/// of light near the top edge rather than a wash across the whole badge.
class PhotoGlassBadge extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final double blurSigma;

  const PhotoGlassBadge({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.blurSigma = 14,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.black.withValues(alpha: 0.42),
                Colors.black.withValues(alpha: 0.55),
                Colors.black.withValues(alpha: 0.62),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              // A thin catch of light along the top edge — not the wide
              // wash [GlassSurface] uses, since this badge stays small and
              // needs to hold its dark base under the text throughout.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.16),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0.0, 0.35],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// A full-width, pill-shaped primary CTA in the app's glass material —
/// the "Randomize" / "Show results" role. Same press-feedback dip as every
/// other tappable surface in the app ([PressFeedback]), a floating soft
/// shadow (bigger, more prominent surfaces read as thicker — apple-design
/// §12), and an accent glass fill instead of `FilledButton`'s flat one.
class GlassButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final double height;

  const GlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onPressed != null;

    return PressFeedback(
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: GlassSurface(
          tinted: true,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: [
            BoxShadow(
              color: colorScheme.primary.withValues(alpha: isDark ? 0.32 : 0.22),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                height: height,
                width: double.infinity,
                child: Center(
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(color: colorScheme.onPrimary),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small circular glass button for a single icon action — the AI chat
/// composer's send button. Same tinted accent glass, press-feedback dip,
/// and floating shadow as [GlassButton], sized down to a compact circle
/// instead of a full-width pill. Disabled state dims rather than
/// disappearing, so the send affordance stays put while a message is in
/// flight (apple-design §16 — predictability: nothing should jump).
/// A glass-material search field with an animated accent focus ring
/// (apple-design §1 — respond the instant it's touched, not just once a
/// result comes back) — the single primitive behind every text search in
/// the app (the venue list's search bar, a venue's own menu search), so
/// they all look and behave identically instead of each screen rolling
/// its own bordered `TextField`.
class GlassSearchField extends StatefulWidget {
  final String hintText;
  final ValueChanged<String> onChanged;
  final String? initialValue;
  final bool autofocus;

  const GlassSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.initialValue,
    this.autofocus = false,
  });

  @override
  State<GlassSearchField> createState() => _GlassSearchFieldState();
}

class _GlassSearchFieldState extends State<GlassSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return GlassSurface(
      borderRadius: BorderRadius.circular(16),
      borderColor: _focusNode.hasFocus
          ? colorScheme.primary.withValues(alpha: isDark ? 0.6 : 0.5)
          : null,
      borderWidth: _focusNode.hasFocus ? 1.5 : 1,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        style: TextStyle(color: colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
          filled: false,
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget icon;
  final double size;

  const GlassIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onPressed != null;

    return PressFeedback(
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: GlassSurface(
          tinted: true,
          borderRadius: BorderRadius.circular(size / 2),
          boxShadow: [
            BoxShadow(
              color: colorScheme.primary.withValues(alpha: isDark ? 0.32 : 0.22),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: size,
                height: size,
                child: Center(
                  child: IconTheme.merge(
                    data: IconThemeData(color: colorScheme.onPrimary, size: 20),
                    child: icon,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
