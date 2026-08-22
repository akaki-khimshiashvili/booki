// lib/core/widgets/app_bottom_nav.dart
import 'package:flutter/material.dart';

import '../services/haptics_service.dart';

class _NavDestination {
  final IconData icon;
  final IconData? outlinedIcon;
  final String label;

  const _NavDestination({
    required this.icon,
    this.outlinedIcon,
    required this.label,
  });
}

const double _kBarHeight = 68;
const double _kBarRadius = _kBarHeight / 2;
const double _kPillInset = 8; // vertical gap between bar edge and pill
const double _kPillMargin = 8; // horizontal gap between segment edge and pill

/// Floating pill bottom navigation bar with a solid (non-transparent) track
/// and a glossy glass capsule that slides smoothly behind whichever item is
/// selected — no drop shadow, no tap ripple.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _destinations = <_NavDestination>[
    _NavDestination(
      icon: Icons.home_rounded,
      outlinedIcon: Icons.home_outlined,
      label: 'Home',
    ),
    _NavDestination(icon: Icons.auto_awesome_rounded, label: 'BookiAi'),
    _NavDestination(
      icon: Icons.settings_rounded,
      outlinedIcon: Icons.settings_outlined,
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final barColor = isDark
        ? const Color(0xFF1F1F23)
        : colorScheme.surfaceContainerHigh;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Container(
        height: _kBarHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: barColor,
          borderRadius: BorderRadius.circular(_kBarRadius),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / _destinations.length;

            return Stack(
              alignment: Alignment.center,
              children: [
                // Glossy glass capsule that slides behind the selected item.
                // Sized purely from its Positioned insets (no fixed height)
                // so it can never poke past the track's rounded edges.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  left: itemWidth * currentIndex + _kPillMargin,
                  top: _kPillInset,
                  bottom: _kPillInset,
                  width: itemWidth - _kPillMargin * 2,
                  child: const _GlossyPill(),
                ),
                Row(
                  children: [
                    for (final entry in _destinations.indexed)
                      Expanded(
                        child: _NavItem(
                          destination: entry.$2,
                          selected: currentIndex == entry.$1,
                          onTap: () => onTap(entry.$1),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The moving highlight: a glossy glass capsule with a bright diagonal
/// sheen and a crisp top specular line, like light catching a curved
/// glass surface.
class _GlossyPill extends StatelessWidget {
  const _GlossyPill();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kBarRadius - _kPillInset),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.white.withValues(alpha: 0.30),
                  Colors.white.withValues(alpha: 0.12),
                  Colors.white.withValues(alpha: 0.20),
                ]
              : [
                  Colors.white.withValues(alpha: 0.95),
                  Colors.white.withValues(alpha: 0.65),
                  Colors.white.withValues(alpha: 0.85),
                ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 1),
          width: 1,
        ),
      ),
      child: Padding(
        // Inset specular highlight: a bright sliver hugging the top edge,
        // fading out — the "glossy shine" on top of the glass.
        padding: const EdgeInsets.all(1.5),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kBarRadius - _kPillInset - 3),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: isDark ? 0.22 : 0.55),
                Colors.white.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.6],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.7);

    // Plain gesture handling on purpose: no ripple/highlight at the tap
    // point — the only motion here should be the glass capsule sliding
    // behind the selected item. Haptic feedback is fired explicitly since
    // we're bypassing the app's default (InkWell-driven) haptic splash
    // factory.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticsService.tap();
        onTap();
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            selected
                ? destination.icon
                : (destination.outlinedIcon ?? destination.icon),
            color: color,
            size: 22,
          ),
          const SizedBox(height: 3),
          Text(
            destination.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
