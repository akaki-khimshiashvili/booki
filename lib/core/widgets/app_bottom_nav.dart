// lib/core/widgets/app_bottom_nav.dart
import 'dart:ui';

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
const double _kMaxBarWidth = 480; // caps the pill's width on tablets/web

/// Floating pill bottom navigation bar. The track itself is genuinely
/// see-through — a light blur plus a faint tint, not a solid fill — so
/// content that scrolls underneath it (the screen extends behind the bar;
/// see [reservedHeight]) stays visible through the pill's own shape,
/// instead of being hidden by an opaque background. A glossy glass capsule
/// still slides behind whichever item is selected.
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
    _NavDestination(
      icon: Icons.favorite_rounded,
      outlinedIcon: Icons.favorite_border,
      label: 'Favorites',
    ),
    _NavDestination(
      icon: Icons.event_seat_rounded,
      outlinedIcon: Icons.event_seat_outlined,
      label: 'Bookings',
    ),
    _NavDestination(
      icon: Icons.settings_rounded,
      outlinedIcon: Icons.settings_outlined,
      label: 'Settings',
    ),
  ];

  /// Total vertical footprint of the floating nav (bar height + its own
  /// margins + the device's bottom safe-area inset). Screens whose content
  /// scrolls behind the nav (via `Scaffold(extendBody: true)`) should add
  /// this as bottom padding on their scrollable/pinned content so nothing
  /// ends up permanently hidden or unreachable underneath the bar.
  static double reservedHeight(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const margin = 12.0; // matches the SafeArea `minimum` bottom below
    const breathingRoom = 16.0;
    return _kBarHeight +
        (bottomInset > margin ? bottomInset : margin) +
        breathingRoom;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      // heightFactor: 1.0 pins this to shrink-wrap its child's height —
      // without it, Center expands to fill all available vertical space
      // (the full screen, since the Scaffold uses extendBody) and centers
      // the pill inside that, which is what stranded it mid-screen instead
      // of hugging the bottom. Width is left free to fill the row, which is
      // what lets the ConstrainedBox below center horizontally on wide
      // screens.
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxBarWidth),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_kBarRadius),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: _kBarHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_kBarRadius),
                  // Dark mode: a faint tint of the theme's own dark surface —
                  // enough to read as "a pill is here" without blocking the
                  // blur. Light mode needs a different source color: the page
                  // background and colorScheme.surface are the *same* warm
                  // off-white, so a tint of it disappears entirely — use the
                  // theme's slightly deeper cream surfaceContainerHigh instead,
                  // at higher opacity, so the pill actually reads as its own
                  // shape against the page.
                  color: isDark
                      ? colorScheme.surface.withValues(alpha: 0.32)
                      : colorScheme.surfaceContainerHigh.withValues(
                          alpha: 0.88,
                        ),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : colorScheme.outline.withValues(alpha: 0.6),
                    width: 1,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth =
                        constraints.maxWidth / _destinations.length;

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        // Glossy glass capsule that slides behind the selected
                        // item. Sized purely from its Positioned insets (no
                        // fixed height) so it can never poke past the track's
                        // rounded edges.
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
            ),
          ),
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;

    // Dark mode: a white glass gradient pops fine against the deep ink
    // track. Light mode is the opposite problem — white-on-near-white
    // track was invisible, so instead of white we tint with the theme's
    // own accent (same 15%-ish tint convention already used for the
    // category tile elsewhere), which guarantees contrast against the
    // light track regardless of exactly how light it is.
    final fillColors = isDark
        ? [
            Colors.white.withValues(alpha: 0.30),
            Colors.white.withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0.20),
          ]
        : [
            accent.withValues(alpha: 0.24),
            accent.withValues(alpha: 0.12),
            accent.withValues(alpha: 0.18),
          ];
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.35)
        : accent.withValues(alpha: 0.55);
    final shineColor = isDark ? Colors.white : accent;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kBarRadius - _kPillInset),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fillColors,
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(color: borderColor, width: 1),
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
                shineColor.withValues(alpha: isDark ? 0.22 : 0.35),
                shineColor.withValues(alpha: 0),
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
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
