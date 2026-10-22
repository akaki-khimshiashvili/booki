// lib/features/onboarding/presentation/screens/cuisine_interest_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/cuisine_visuals.dart';
import '../../../../core/utils/cuisine_labels.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../venues/presentation/providers/filter_options_provider.dart';

/// First-login cuisine-interest picker, also reused as the "edit your
/// taste" screen from Home/Settings.
///
/// [isOnboarding] controls the bottom actions: onboarding shows a Skip +
/// Continue pair (and hides the back button, since there's nowhere to go
/// back to — this replaces the login screen, it isn't pushed on top of
/// it); editing later shows just Save, with the normal back arrow acting
/// as cancel.
/// Past this (a tablet, even after ResponsiveScale) the picker stops
/// widening and centers.
const double _maxContentWidth = 560;

class CuisineInterestScreen extends ConsumerStatefulWidget {
  final bool isOnboarding;
  final List<String> initialSelection;

  const CuisineInterestScreen({
    super.key,
    required this.isOnboarding,
    this.initialSelection = const [],
  });

  @override
  ConsumerState<CuisineInterestScreen> createState() =>
      _CuisineInterestScreenState();
}

class _CuisineInterestScreenState extends ConsumerState<CuisineInterestScreen>
    with SingleTickerProviderStateMixin {
  late final Set<String> _selected;
  late final AnimationController _entrance;
  bool _saving = false;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _selected = Set.of(widget.initialSelection);
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    // The staggered "bloom in" is the one clearly ambient/decorative
    // animation on this screen — reduced motion drops it and shows every
    // tile settled immediately, rather than a shortened version of the
    // same movement (apple-design §14).
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  void _toggle(String cuisine) {
    setState(() {
      _selected.contains(cuisine)
          ? _selected.remove(cuisine)
          : _selected.add(cuisine);
    });
  }

  Future<void> _finish(List<String> cuisines) async {
    setState(() => _saving = true);
    await ref
        .read(profileUpdateProvider.notifier)
        .updateCuisineInterests(cuisines, markOnboarded: true);
    if (!mounted) return;
    if (widget.isOnboarding) {
      // Onboarding replaces the login screen in the widget tree (AuthGate
      // swaps based on profile state) rather than being pushed — nothing
      // to pop. The gate re-reads userProfileProvider (invalidated above)
      // and moves on to AppShell on its own.
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final cuisinesAsync = ref.watch(allCuisinesProvider);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isOnboarding,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: cuisinesAsync.when(
                // Header + grid scroll together as one unit now — on a
                // small phone (or a long translated subtitle) the title
                // used to sit in a fixed block above the grid and could
                // crowd it or clip; putting both inside the same
                // LayoutBuilder/SingleChildScrollView means the title
                // scrolls out of the way like everything else instead of
                // claiming a fixed slice of the screen no matter what.
                data: (cuisines) => LayoutBuilder(
                  builder: (context, constraints) {
                    final isSmallScreen = constraints.maxWidth < 360;

                    // Pills size to their own label and wrap onto as many
                    // rows as the width needs, so a long name (Georgian
                    // runs much wider than English) stays on one line
                    // instead of being squeezed into a fixed grid column.
                    // On tablets the content stops widening at
                    // _maxContentWidth and centers, so a row of pills
                    // doesn't stretch edge to edge.
                    return SingleChildScrollView(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: _maxContentWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  8,
                                  24,
                                  8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.interestsTitle,
                                      style: isSmallScreen
                                          ? theme.textTheme.headlineSmall
                                          : theme.textTheme.headlineMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      l10n.interestsSubtitle,
                                      style:
                                          (isSmallScreen
                                                  ? theme.textTheme.bodySmall
                                                  : theme.textTheme.bodyMedium)
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                                height: 1.4,
                                              ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  16,
                                ),
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    for (final (index, cuisine)
                                        in cuisines.indexed)
                                      _AnimatedTileEntry(
                                        controller: _entrance,
                                        index: index,
                                        total: cuisines.length,
                                        child: _CuisinePill(
                                          cuisine: cuisine,
                                          selected: _selected.contains(cuisine),
                                          onTap: () => _toggle(cuisine),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: Text(
                    AppLocalizations.of(context)!.cuisinesLoadFailed,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _selected.isNotEmpty
                        ? Padding(
                            key: const ValueKey('count'),
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              l10n.interestsSelectedCount(_selected.length),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-count')),
                  ),
                  PressFeedback(
                    child: _PillButton(
                      label: widget.isOnboarding
                          ? l10n.interestsContinue
                          : l10n.interestsSave,
                      isLoading: _saving,
                      onTap: () => _finish(_selected.toList()),
                    ),
                  ),
                  if (widget.isOnboarding) ...[
                    const SizedBox(height: 8),
                    PressFeedback(
                      child: TextButton(
                        // Skip discards any tentative taps rather than
                        // saving them — "skip" means opting out entirely,
                        // not a shortcut for "save whatever's selected".
                        onPressed: _saving ? null : () => _finish(const []),
                        child: Text(l10n.interestsSkip),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Staggers each pill's entrance off a single shared [controller] instead
/// of one AnimationController per tile — a fade + gentle scale-up, offset
/// a little further per index so the pills feel like they're blooming in
/// rather than all snapping in at once.
class _AnimatedTileEntry extends StatelessWidget {
  final AnimationController controller;
  final int index;
  final int total;
  final Widget child;

  const _AnimatedTileEntry({
    required this.controller,
    required this.index,
    required this.total,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final start = (index / total.clamp(1, 999)) * 0.5;
    final animation = CurvedAnimation(
      parent: controller,
      curve: Interval(start.clamp(0.0, 0.9), 1.0, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Opacity(
          opacity: animation.value,
          child: Transform.scale(
            scale: 0.85 + (0.15 * animation.value),
            child: child,
          ),
        );
      },
    );
  }
}

/// One cuisine as a pill: its icon in a tinted circle, then the name on
/// a single line. Sized by its label, not by a grid cell.
class _CuisinePill extends StatefulWidget {
  final String cuisine;
  final bool selected;
  final VoidCallback onTap;

  const _CuisinePill({
    required this.cuisine,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_CuisinePill> createState() => _CuisinePillState();
}

class _CuisinePillState extends State<_CuisinePill> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final visual = cuisineVisualFor(widget.cuisine);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final selected = widget.selected;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        // Touch and selection are two distinct signals, each with its own
        // immediate feedback (apple-design §1): the press dip fires the
        // instant a finger lands and reverses cleanly on cancel, layered
        // under the slower "now selected" pop that fires on commit —
        // dropped under reduced motion in favor of just the color, border
        // and checkmark change.
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          scale: _pressed ? 0.95 : 1.0,
          child: AnimatedScale(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            scale: reduceMotion ? 1.0 : (selected ? 1.04 : 1.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              // 48 tall: a comfortable touch target at every scale.
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primary.withValues(alpha: 0.14)
                    : colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.outline.withValues(alpha: 0.3),
                  width: selected ? 1.6 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? colorScheme.primary
                          : visual.tint.withValues(alpha: 0.18),
                    ),
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: selected
                          ? Icon(
                              Icons.check_rounded,
                              key: const ValueKey('check'),
                              size: 20,
                              color: colorScheme.onPrimary,
                            )
                          : Icon(
                              visual.icon,
                              key: const ValueKey('icon'),
                              size: 18,
                              color: visual.tint,
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Always one line: a name too long for the screen (only
                  // the longest Georgian ones, on the narrowest phones)
                  // shrinks a little to fit instead of wrapping, the same
                  // way PillTabBar's segments do.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        cuisineLabel(
                          AppLocalizations.of(context)!,
                          widget.cuisine,
                        ),
                        maxLines: 1,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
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

/// Flat gold pill button, no glow — matches the rest of the app's chrome.
class _PillButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onTap;

  const _PillButton({
    required this.label,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.primary,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: isLoading ? null : onTap,
        child: SizedBox(
          height: 56,
          child: Center(
            child: isLoading
                ? SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onPrimary,
                      fontSize: 16,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
