// lib/features/onboarding/presentation/screens/cuisine_interest_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../venues/presentation/providers/filter_options_provider.dart';

/// Maps a cuisine name (public.cuisines.name) to an icon and a soft badge
/// tint — purely decorative, keeps the picker feeling playful without
/// resorting to emoji-as-icons.
class _CuisineVisual {
  final IconData icon;
  final Color tint;
  const _CuisineVisual(this.icon, this.tint);
}

const _cuisineVisuals = <String, _CuisineVisual>{
  'asian': _CuisineVisual(Icons.ramen_dining, Color(0xFFE07A5F)),
  'bakery_desserts': _CuisineVisual(Icons.bakery_dining, Color(0xFFD88AA8)),
  'bbq': _CuisineVisual(Icons.outdoor_grill, Color(0xFFB3541E)),
  'burgers': _CuisineVisual(Icons.lunch_dining, Color(0xFFC97A3D)),
  'fast_food': _CuisineVisual(Icons.fastfood, Color(0xFFD9A441)),
  'fusion': _CuisineVisual(Icons.soup_kitchen, Color(0xFF7C9885)),
  'georgian': _CuisineVisual(Icons.local_dining, Color(0xFFA9542F)),
  'georgian_khachapuri': _CuisineVisual(Icons.egg_alt, Color(0xFFE0A94A)),
  'italian': _CuisineVisual(Icons.dinner_dining, Color(0xFF7A9E7E)),
  'mediterranean': _CuisineVisual(Icons.tapas, Color(0xFF5B8A9A)),
  'pizza': _CuisineVisual(Icons.local_pizza, Color(0xFFCB5A45)),
  'seafood': _CuisineVisual(Icons.set_meal, Color(0xFF4E8CA6)),
  'sushi': _CuisineVisual(Icons.rice_bowl, Color(0xFF6B7FA3)),
  'vegan': _CuisineVisual(Icons.eco, Color(0xFF6F9B57)),
};

_CuisineVisual _visualFor(String cuisine) =>
    _cuisineVisuals[cuisine] ??
    const _CuisineVisual(Icons.restaurant, Color(0xFF9A9A9A));

/// First-login cuisine-interest picker, also reused as the "edit your
/// taste" screen from Home/Settings.
///
/// [isOnboarding] controls the bottom actions: onboarding shows a Skip +
/// Continue pair (and hides the back button, since there's nowhere to go
/// back to — this replaces the login screen, it isn't pushed on top of
/// it); editing later shows just Save, with the normal back arrow acting
/// as cancel.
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

  @override
  void initState() {
    super.initState();
    _selected = Set.of(widget.initialSelection);
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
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
                    final width = constraints.maxWidth;
                    final isSmallScreen = width < 360;

                    // Column count scales with available width, but never
                    // drops below 3 — even on the narrowest supported
                    // phones. mainAxisExtent (not childAspectRatio) gives
                    // every tile the same *absolute* height regardless of
                    // column count, which is what actually fixes tiles
                    // rendering at different sizes: aspect-ratio-based
                    // sizing ties height to width, so a longer 2-line
                    // label at a narrower column width would still come
                    // out a different size than a 1-line label at a wider
                    // one. A fixed extent sidesteps that entirely.
                    final crossAxisCount = width >= 600
                        ? 5
                        : width >= 400
                        ? 4
                        : 3;

                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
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
                                            color: colorScheme.onSurfaceVariant,
                                            height: 1.4,
                                          ),
                                ),
                              ],
                            ),
                          ),
                          GridView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                            shrinkWrap: true,
                            // The outer SingleChildScrollView owns all the
                            // scrolling now — without this the grid would
                            // try to scroll independently and immediately
                            // conflict with it.
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  mainAxisExtent: 128,
                                ),
                            itemCount: cuisines.length,
                            itemBuilder: (context, index) {
                              final cuisine = cuisines[index];
                              return _AnimatedTileEntry(
                                controller: _entrance,
                                index: index,
                                total: cuisines.length,
                                child: _CuisineTile(
                                  cuisine: cuisine,
                                  selected: _selected.contains(cuisine),
                                  onTap: () => _toggle(cuisine),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: Text(
                    'Could not load cuisines',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
            Padding(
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
                  _PillButton(
                    label: widget.isOnboarding
                        ? l10n.interestsContinue
                        : l10n.interestsSave,
                    isLoading: _saving,
                    onTap: () => _finish(_selected.toList()),
                  ),
                  if (widget.isOnboarding) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      // Skip discards any tentative taps rather than
                      // saving them — "skip" means opting out entirely,
                      // not a shortcut for "save whatever's selected".
                      onPressed: _saving ? null : () => _finish(const []),
                      child: Text(l10n.interestsSkip),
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

/// Staggers each tile's entrance off a single shared [controller] instead
/// of one AnimationController per tile — a fade + gentle scale-up, offset
/// a little further per index so the grid feels like it's blooming in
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

class _CuisineTile extends StatelessWidget {
  final String cuisine;
  final bool selected;
  final VoidCallback onTap;

  const _CuisineTile({
    required this.cuisine,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final visual = _visualFor(cuisine);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        scale: selected ? 1.04 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          // No fixed width/height here on purpose — the parent GridView
          // cell already gives this a tight, uniform size (same width per
          // its column count, same height via mainAxisExtent), so every
          // tile is identical regardless of label length.
          width: double.infinity,
          height: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? colorScheme.primary.withValues(alpha: 0.14)
                : colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outline.withValues(alpha: 0.3),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: visual.tint.withValues(alpha: 0.18),
                    ),
                    child: Icon(visual.icon, color: visual.tint, size: 24),
                  ),
                  if (selected)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.primary,
                          border: Border.all(
                            color: colorScheme.surfaceContainerLow,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.check,
                          size: 11,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                formatEnumLabel(cuisine),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ],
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
