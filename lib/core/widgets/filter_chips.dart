// lib/core/widgets/filter_chips.dart
//
// Shared pill-shaped controls for filter sheets (RestaurantFilterSheet,
// GamingHubFilterSheet): a segmented pill tab bar, a selectable option
// chip, and a removable "active filter" chip. Pulled out here so every
// filter surface in the app looks and behaves the same way instead of
// each sheet rolling its own Material ChoiceChip/FilterChip styling.
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../utils/apple_spring.dart';
import 'liquid_glass.dart';
import 'press_feedback.dart';

/// Segmented pill switcher — e.g. "Cuisine" / "District" — with a glass
/// capsule that *slides* from one segment to the other on a critically
/// damped spring (apple-design §3–4), the same physics driving the sliding
/// highlight on the app's bottom nav, instead of each segment cross-fading
/// its own background in place. The track and the sliding segment are both
/// [GlassSurface] — a neutral glass track with an accent glass capsule
/// gliding inside it, the same liquid-glass material used everywhere else
/// on this screen.
class PillTabBar extends StatelessWidget {
  final List<String> labels;
  // Optional leading icon per segment, parallel to [labels].
  final List<IconData>? icons;
  final int activeIndex;
  final ValueChanged<int> onChanged;

  const PillTabBar({
    super.key,
    required this.labels,
    this.icons,
    required this.activeIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GlassSurface(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segmentWidth = constraints.maxWidth / labels.length;
            return Stack(
              children: [
                _SlidingSegment(index: activeIndex, segmentWidth: segmentWidth),
                Row(
                  children: List.generate(labels.length, (i) {
                    final active = i == activeIndex;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 150),
                              style: Theme.of(context).textTheme.labelLarge!
                                  .copyWith(
                                    color: active
                                        ? colorScheme.onPrimary
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (icons != null) ...[
                                    TweenAnimationBuilder<Color?>(
                                      duration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      tween: ColorTween(
                                        end: active
                                            ? colorScheme.onPrimary
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                      builder: (context, color, _) => Icon(
                                        icons![i],
                                        size: 16,
                                        color: color,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  // Each segment is a fixed share of the
                                  // bar, so a long label (Georgian runs
                                  // much wider than English) shrinks to
                                  // fit its segment instead of spilling out.
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(labels[i], maxLines: 1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Positions the sliding capsule behind the active segment. Retargeted
/// with a [SpringSimulation] on every index change rather than a
/// fixed-duration tween, so it always animates from wherever it actually
/// is — a fast double-tap between segments redirects smoothly instead of
/// restarting from the old target (apple-design §3, interruptibility).
class _SlidingSegment extends StatefulWidget {
  final int index;
  final double segmentWidth;

  const _SlidingSegment({required this.index, required this.segmentWidth});

  @override
  State<_SlidingSegment> createState() => _SlidingSegmentState();
}

class _SlidingSegmentState extends State<_SlidingSegment>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );

  @override
  void didUpdateWidget(covariant _SlidingSegment oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    final target = widget.index.toDouble();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.value = target;
    } else {
      _controller.animateWith(
        SpringSimulation(
          appleSpring(response: 0.35),
          _controller.value,
          target,
          0,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          left: widget.segmentWidth * _controller.value,
          width: widget.segmentWidth,
          top: 0,
          bottom: 0,
          child: child!,
        );
      },
      child: const GlassSurface(tinted: true, child: SizedBox.shrink()),
    );
  }
}

/// A single selectable filter option (cuisine, district, sort, price tier).
/// Filled with the accent color when selected, a quiet neutral pill
/// otherwise — replaces the default Material ChoiceChip/FilterChip look.
///
/// [icon] is optional — cuisine options pass their cuisine glyph, district
/// and sort options leave it unset. The icon keeps [iconColor] (its own
/// identity tint) while unselected, but switches to the selected label
/// color once filled, so it never fights the accent fill for contrast.
class FilterOptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  const FilterOptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final labelColor = selected ? colorScheme.onPrimary : colorScheme.onSurface;

    return PressFeedback(
      child: GlassSurface(
        tinted: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 16,
                      color: selected ? labelColor : (iconColor ?? labelColor),
                    ),
                    const SizedBox(width: 6),
                  ],
                  // Flexible so a label wider than the row (narrow phone,
                  // large accessibility text) wraps inside the chip
                  // instead of overflowing past its edge.
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: labelColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An active-filter chip shown above the picker — tapping the trailing
/// "x" clears that one filter without opening its section. Solid accent
/// fill (same tone as a selected [FilterOptionChip]) rather than the
/// softer tonal "container" color Material 3 generates from the seed —
/// that tone reads muddy against this app's near-black dark surfaces, so
/// this stays legible and unambiguously "selected" in both themes.
class RemovableFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;
  final IconData? icon;

  const RemovableFilterChip({
    super.key,
    required this.label,
    required this.onRemove,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PressFeedback(
      child: GlassSurface(
        tinted: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onRemove,
            child: Padding(
              padding: const EdgeInsets.only(
                left: 12,
                right: 8,
                top: 6,
                bottom: 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: colorScheme.onPrimary),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: colorScheme.onPrimary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
