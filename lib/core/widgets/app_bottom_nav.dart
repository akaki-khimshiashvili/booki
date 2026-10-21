// lib/core/widgets/app_bottom_nav.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';
import 'package:flutter/physics.dart';

import '../services/haptics_service.dart';
import '../utils/apple_spring.dart';

class _NavDestination {
  final IconData icon;
  final IconData? outlinedIcon;

  /// Screen-reader name of the tab, in the diner's language.
  final String Function(AppLocalizations l10n) label;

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
/// still slides behind whichever item is selected, and a soft shadow lifts
/// the whole bar off the page so it reads as a floating material rather
/// than a flat strip.
String _homeLabel(AppLocalizations l10n) => l10n.navHome;
String _favoritesLabel(AppLocalizations l10n) => l10n.favoritesTitle;
String _offersLabel(AppLocalizations l10n) => l10n.offersTitle;
String _bookingsLabel(AppLocalizations l10n) => l10n.bookingsPageTitle;
String _settingsLabel(AppLocalizations l10n) => l10n.settings;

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
      label: _homeLabel,
    ),
    _NavDestination(
      icon: Icons.favorite_rounded,
      outlinedIcon: Icons.favorite_border,
      label: _favoritesLabel,
    ),
    _NavDestination(
      icon: Icons.local_offer_rounded,
      outlinedIcon: Icons.local_offer_outlined,
      label: _offersLabel,
    ),
    _NavDestination(
      icon: Icons.event_seat_rounded,
      outlinedIcon: Icons.event_seat_outlined,
      label: _bookingsLabel,
    ),
    _NavDestination(
      icon: Icons.settings_rounded,
      outlinedIcon: Icons.settings_outlined,
      label: _settingsLabel,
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
          // Shadow lives on an undipped ancestor of the ClipRRect below —
          // clipping the bar's own corners would clip the shadow too.
          // Bigger floating surfaces should read as thicker (apple-design
          // §12), so this pill gets a real lift instead of sitting flat.
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_kBarRadius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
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
                          // Glossy glass capsule that slides behind the
                          // selected item, driven by a critically damped
                          // spring rather than a fixed-duration curve — see
                          // _SlidingPill for why.
                          _SlidingPill(
                            index: currentIndex,
                            itemWidth: itemWidth,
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
      ),
    );
  }
}

/// Positions the glossy pill behind the selected tab. The position is
/// driven by an [AnimationController] retargeted with a [SpringSimulation]
/// on every index change instead of an `AnimatedPositioned` curve, so a
/// rapid double-tap across tabs restarts smoothly from wherever the pill
/// actually is on screen — never a jump-cut to the old target mid-flight
/// (apple-design §3, interruptibility). Reduced-motion users get an
/// instant snap instead of the spring.
class _SlidingPill extends StatefulWidget {
  final int index;
  final double itemWidth;

  const _SlidingPill({required this.index, required this.itemWidth});

  @override
  State<_SlidingPill> createState() => _SlidingPillState();
}

class _SlidingPillState extends State<_SlidingPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.index.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant _SlidingPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _animateTo(widget.index.toDouble());
    }
  }

  void _animateTo(double target) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.value = target;
      return;
    }
    // Start from the pill's current live position, not the old target —
    // this is what makes a second tap mid-slide feel continuous.
    _controller.animateWith(
      SpringSimulation(appleSpring(), _controller.value, target, 0),
    );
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
          left: widget.itemWidth * _controller.value + _kPillMargin,
          top: _kPillInset,
          bottom: _kPillInset,
          width: widget.itemWidth - _kPillMargin * 2,
          child: child!,
        );
      },
      child: const _GlossyPill(),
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

/// A single icon-only tab. The text label is dropped visually — the
/// glass pill plus icon shape/fill is enough to read "selected" against
/// only four, well-known destinations — but the label is kept as a
/// [Semantics] name so screen readers still announce "Home", "Favorites",
/// etc. (apple-design §16: dropping a visible label is fine only when the
/// mapping stays obvious; losing it for assistive tech would not be).
class _NavItem extends StatefulWidget {
  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = widget.selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.7);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.destination.label(
        AppLocalizations.of(context) ??
            lookupAppLocalizations(const Locale('en')),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Feedback starts on press, not on release (apple-design §1) — the
        // icon dips the instant a finger lands, well before onTap commits.
        // No material ripple/highlight otherwise: the only other motion
        // here is the glass capsule sliding behind the selected item.
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: () {
          HapticsService.tap();
          widget.onTap();
        },
        child: Center(
          child: AnimatedScale(
            scale: _pressed ? 0.86 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            child: Icon(
              widget.selected
                  ? widget.destination.icon
                  : (widget.destination.outlinedIcon ??
                        widget.destination.icon),
              color: color,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
