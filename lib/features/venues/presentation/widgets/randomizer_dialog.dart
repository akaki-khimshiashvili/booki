// lib/features/venues/presentation/widgets/randomizer_dialog.dart
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import '../providers/venue_provider.dart';
import '../providers/filter_options_provider.dart';
import '../providers/randomizer_provider.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../../core/utils/cuisine_labels.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../core/widgets/venue_rating_badge.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// How many random venues Food mode suggests before the diner searches.
const _suggestedVenueCount = 5;

/// The popup's fixed height (capped to 80% of short screens) — the card
/// never resizes between tabs, so nothing around it shifts.
const double _cardHeight = 640;

/// Horizontal inset shared by the header, tabs, body and footer so every
/// edge lines up down the card.
const double _gutter = 24;

/// Strong ease-out (emil-design-eng) for the segmented thumb and the
/// content fades — starts fast, so a tap feels answered immediately.
const _easeOut = Cubic(0.23, 1, 0.32, 1);

/// Opens the Randomizer as a centered popup "window" — the same rounded,
/// inset card on a dimmed backdrop as the offer detail popup, so both
/// focused moments in the app look and open the same way (apple-design
/// §16 — familiarity/consistency). This doesn't pick anything itself — it
/// just collects what to ask BookiAI for (a whole venue, scoped by cuisine
/// and/or district; or food at a venue the diner already picked) and
/// resolves to that request as a plain sentence, ready to hand straight to
/// the AI chat pipeline. Null if the diner closed it without asking
/// anything.
Future<String?> showRandomizer(BuildContext context) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) =>
        const RandomizerDialog(),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      // Matches OfferDetailDialog: a centered modal scales up a touch from
      // its own center rather than from scale(0); reduced motion keeps
      // just the fade (apple-design §7, §14).
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeIn,
      );
      final reduceMotion = MediaQuery.of(context).disableAnimations;
      return FadeTransition(
        opacity: curved,
        child: reduceMotion
            ? child
            : ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
                child: child,
              ),
      );
    },
  );
}

class RandomizerDialog extends ConsumerStatefulWidget {
  const RandomizerDialog({super.key});

  @override
  ConsumerState<RandomizerDialog> createState() => _RandomizerDialogState();
}

class _RandomizerDialogState extends ConsumerState<RandomizerDialog> {
  RandomizerMode _mode = RandomizerMode.venue;
  Venue? _foodVenue;
  bool _showHelp = false;
  bool _submitting = false;

  // Food mode's search and suggestions live here, not in the picker, so
  // they survive switching to the Venue tab and back.
  final _searchController = TextEditingController();
  List<Venue>? _suggestions;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setMode(RandomizerMode mode) {
    if (mode == _mode && !_showHelp) return;
    HapticsService.tap();
    setState(() {
      _mode = mode;
      _showHelp = false;
    });
  }

  void _submit() {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final String prompt;
    if (_mode == RandomizerMode.venue) {
      final criteria = ref.read(randomizerCriteriaProvider);
      final interests =
          ref.read(userProfileProvider).valueOrNull?.cuisineInterests ??
          const <String>[];
      final districts = ref.read(districtsProvider).valueOrNull ?? const [];
      prompt = _buildVenuePrompt(
        l10n: l10n,
        criteria: criteria,
        interests: interests,
        districtNamesById: {for (final d in districts) d.id: d.name},
      );
    } else {
      final venue = _foodVenue;
      if (venue == null) return;
      prompt = l10n.randomizerPromptFoodAtVenue(venue.title);
    }
    _submitting = true;
    HapticsService.tap();
    Navigator.of(context).pop(prompt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    // Watched here, for the dialog's whole lifetime, so the autoDispose
    // providers behind both tabs stay loaded while either tab is hidden —
    // otherwise leaving the Venue tab disposes the district/cuisine lists
    // and coming back re-fetches them, popping chips in a beat late.
    ref.watch(districtsProvider);
    ref.watch(allCuisinesProvider);
    final venuesAsync = ref.watch(venuesProvider);
    final pool = (venuesAsync.valueOrNull ?? const <Venue>[])
        .where((v) => randomizableCategoryKeys.contains(v.primaryCategory))
        .toList();
    // Sampled once, the first time venues are available, so suggestions
    // stay put instead of reshuffling on every rebuild or tab switch.
    if (_suggestions == null && pool.isNotEmpty) {
      _suggestions = (List<Venue>.of(
        pool,
      )..shuffle(math.Random())).take(_suggestedVenueCount).toList();
    }

    final canSubmit = _mode == RandomizerMode.venue || _foodVenue != null;
    // Pinned below the scroll area so the one action this popup leads to
    // stays in reach however far the diner scrolls.
    final footer = _Footer(onPressed: canSubmit ? _submit : null);

    final Widget body;
    final String bodyKey;
    if (_showHelp) {
      bodyKey = 'help';
      body = const _HowItWorks();
    } else if (_mode == RandomizerMode.venue) {
      bodyKey = 'venue';
      body = const _VenuePane();
    } else {
      bodyKey = 'food';
      body = _FoodPane(
        venue: _foodVenue,
        pool: pool,
        suggestions: _suggestions ?? const [],
        loading: venuesAsync.isLoading,
        searchController: _searchController,
        onSetVenue: (v) {
          HapticsService.tap();
          FocusScope.of(context).unfocus();
          setState(() => _foodVenue = v);
        },
        onChangeVenue: () => setState(() => _foodVenue = null),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      // One fixed size for every tab/state. Dialog already clamps this to
      // the space left when the keyboard is up.
      child: SizedBox(
        width: 440,
        height: math.min(_cardHeight, MediaQuery.sizeOf(context).height * 0.8),
        child: Material(
          color: colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final header = _Header(
                showHelp: _showHelp,
                onToggleHelp: () {
                  HapticsService.tap();
                  setState(() => _showHelp = !_showHelp);
                },
              );
              final tabs = Padding(
                padding: const EdgeInsets.fromLTRB(_gutter, 20, _gutter, 0),
                child: _SegmentedTabs(
                  labels: [l10n.randomizerModeVenue, l10n.randomizerModeFood],
                  activeIndex: _mode == RandomizerMode.venue ? 0 : 1,
                  onChanged: (i) => _setMode(
                    i == 0 ? RandomizerMode.venue : RandomizerMode.food,
                  ),
                ),
              );
              // Header + tabs stay pinned above the scrolling content only
              // when the card has room for them at the current text size.
              // On a short card (small phone, keyboard up) or with large
              // accessibility text they scroll along with the content
              // instead, so nothing ever overflows the fixed-height card.
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final pinChrome = constraints.maxHeight >= 420 * textScale;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pinChrome) ...[header, tabs],
                  Expanded(
                    // Opacity-only swap where the outgoing view leaves at
                    // once and the new one fades in — the two never
                    // overlap, so no half-transparent glass chips stacked
                    // over each other. Each view brings its own scroll
                    // view (keyed), so every tab opens scrolled to the top.
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      switchInCurve: _easeOut,
                      layoutBuilder: (current, previous) =>
                          current ?? const SizedBox.shrink(),
                      child: _ScrollBody(
                        key: ValueKey(bodyKey),
                        leading: pinChrome ? null : [header, tabs],
                        child: body,
                      ),
                    ),
                  ),
                  footer,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final VoidCallback? onPressed;

  const _Footer({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_gutter, 4, _gutter, 24),
      child: GlassButton(
        onPressed: onPressed,
        child: Text(
          l10n.randomizerRandomizeButton,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
    );
  }
}

/// Title + one-line subtitle, with the help and close actions as quiet
/// round buttons — neutral until help is open, then accent-tinted so the
/// "?" reads as a toggle that's currently on.
class _Header extends StatelessWidget {
  final bool showHelp;
  final VoidCallback onToggleHelp;

  const _Header({required this.showHelp, required this.onToggleHelp});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(_gutter, 22, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.randomizerSheetTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    height: 1.1,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.randomizerSheetSubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _RoundIconButton(
            icon: Icons.question_mark_rounded,
            tooltip: l10n.randomizerHowItWorks,
            active: showHelp,
            onPressed: onToggleHelp,
          ),
          const SizedBox(width: 8),
          _RoundIconButton(
            icon: Icons.close_rounded,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: PressFeedback(
        child: Material(
          color: active
              ? colorScheme.primary.withValues(alpha: 0.14)
              : colorScheme.surfaceContainerHigh,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                icon,
                size: 18,
                color: active
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS-style segmented control: a soft recessed track with a raised,
/// surface-colored thumb that slides under the active label — no
/// accent-filled capsule, so the tabs stay quiet next to the Randomize
/// button. The thumb retargets from wherever it currently is, so a quick
/// double-tap redirects smoothly instead of restarting.
class _SegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int activeIndex;
  final ValueChanged<int> onChanged;

  const _SegmentedTabs({
    required this.labels,
    required this.activeIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final thumbColor = isDark
        ? Color.lerp(colorScheme.surfaceContainerHigh, Colors.white, 0.1)!
        : colorScheme.surfaceContainerLowest;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.6 : 0.8,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: duration,
            curve: _easeOut,
            alignment: Alignment(
              labels.length == 1
                  ? 0
                  : -1 + 2 * activeIndex / (labels.length - 1),
              0,
            ),
            child: FractionallySizedBox(
              widthFactor: 1 / labels.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.25 : 0.08,
                      ),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: List.generate(labels.length, (i) {
              final active = i == activeIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: duration,
                        curve: _easeOut,
                        style: theme.textTheme.labelLarge!.copyWith(
                          color: active
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// One tab's scrollable content. Its top and bottom edges fade out instead
/// of cutting hard against the tabs and the Randomize button, so text
/// scrolling past them dissolves rather than sliding underneath.
class _ScrollBody extends StatelessWidget {
  final Widget child;

  /// Header + tabs, when the card is too short to pin them (they bring
  /// their own padding).
  final List<Widget>? leading;

  const _ScrollBody({super.key, required this.child, this.leading});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, 16 / rect.height, 1 - 20 / rect.height, 1],
      ).createShader(rect),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...?leading,
            Padding(
              padding: const EdgeInsets.fromLTRB(_gutter, 20, _gutter, 20),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// What the "?" swaps the tab content for — one short section per mode,
/// headed by the same name as its tab so the two map onto each other.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HelpSection(
          title: l10n.randomizerModeVenue,
          body: l10n.randomizerHelpVenue,
        ),
        const SizedBox(height: 24),
        _HelpSection(
          title: l10n.randomizerModeFood,
          body: l10n.randomizerHelpFood,
        ),
      ],
    );
  }
}

class _HelpSection extends StatelessWidget {
  final String title;
  final String body;

  const _HelpSection({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Text(
          body,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

/// Cuisine + district scoping for an AI-picked venue — no local picking,
/// the AI does the actual choosing (venue and what to eat there).
class _VenuePane extends StatelessWidget {
  const _VenuePane();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_CuisineSection(), SizedBox(height: 28), _DistrictSection()],
    );
  }
}

/// Food mode has a hard precondition: a venue. Until one's picked, the
/// diner chooses from a few random suggestions (or searches by name) —
/// once it's set, the only next action is asking BookiAI what to eat there.
class _FoodPane extends StatelessWidget {
  final Venue? venue;
  final List<Venue> pool;
  final List<Venue> suggestions;
  final bool loading;
  final TextEditingController searchController;
  final ValueChanged<Venue> onSetVenue;
  final VoidCallback onChangeVenue;

  const _FoodPane({
    required this.venue,
    required this.pool,
    required this.suggestions,
    required this.loading,
    required this.searchController,
    required this.onSetVenue,
    required this.onChangeVenue,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final selected = venue;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 160),
      switchInCurve: _easeOut,
      layoutBuilder: (current, previous) => current ?? const SizedBox.shrink(),
      child: selected == null
          ? Column(
              key: const ValueKey('search'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.randomizerFoodPickVenueHint,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                _VenuePicker(
                  controller: searchController,
                  pool: pool,
                  suggestions: suggestions,
                  loading: loading,
                  onPick: onSetVenue,
                ),
              ],
            )
          : KeyedSubtree(
              key: const ValueKey('selected'),
              child: _SelectedVenueCard(
                venue: selected,
                onChange: onChangeVenue,
              ),
            ),
    );
  }
}

class _SelectedVenueCard extends StatelessWidget {
  final Venue venue;
  final VoidCallback onChange;

  const _SelectedVenueCard({required this.venue, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final change = PressFeedback(
      child: TextButton(
        onPressed: onChange,
        child: Text(l10n.randomizerChangeVenueButton),
      ),
    );
    // Side by side normally; "Change" drops under the venue when the card
    // is too narrow for both (small phone + large accessibility text).
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= 220 * textScale
            ? Row(
                children: [
                  Expanded(child: _VenueSummary(venue: venue)),
                  change,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _VenueSummary(venue: venue),
                  Align(alignment: Alignment.centerRight, child: change),
                ],
              ),
      ),
    );
  }
}

/// Three mutually-exclusive cuisine scopes; picking "Choose cuisines"
/// reveals a multi-select chip list underneath (one or many at once).
class _CuisineSection extends ConsumerWidget {
  const _CuisineSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final criteria = ref.watch(randomizerCriteriaProvider);
    final controller = ref.read(randomizerCriteriaProvider.notifier);
    final interests =
        ref.watch(userProfileProvider).valueOrNull?.cuisineInterests ??
        const <String>[];
    final cuisines = ref.watch(allCuisinesProvider).valueOrNull ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.randomizerCuisineSectionLabel,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterOptionChip(
              label: l10n.randomizerCuisineOther,
              selected: criteria.cuisineScope == CuisineScope.other,
              onTap: () => controller.setCuisineScope(CuisineScope.other),
            ),
            FilterOptionChip(
              label: l10n.randomizerCuisineMyInterests,
              selected: criteria.cuisineScope == CuisineScope.myInterests,
              onTap: () => controller.setCuisineScope(CuisineScope.myInterests),
            ),
            FilterOptionChip(
              label: l10n.randomizerCuisineSelect,
              selected: criteria.cuisineScope == CuisineScope.selectCuisines,
              onTap: () =>
                  controller.setCuisineScope(CuisineScope.selectCuisines),
            ),
          ],
        ),
        if (criteria.cuisineScope == CuisineScope.myInterests &&
            interests.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.randomizerNoInterestsHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (criteria.cuisineScope == CuisineScope.selectCuisines &&
            cuisines.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: cuisines.map((cuisine) {
              final selected = criteria.selectedCuisines.contains(cuisine);
              return FilterOptionChip(
                label: cuisineLabel(AppLocalizations.of(context)!, cuisine),
                selected: selected,
                onTap: () => controller.toggleCuisine(cuisine),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

/// Multi-select district picker — "Anywhere" clears the set, any specific
/// district toggles independently, so one or several can be active at once.
class _DistrictSection extends ConsumerWidget {
  const _DistrictSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final criteria = ref.watch(randomizerCriteriaProvider);
    final controller = ref.read(randomizerCriteriaProvider.notifier);
    final districts = ref.watch(districtsProvider).valueOrNull ?? const [];

    if (districts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.randomizerDistrictLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterOptionChip(
              label: l10n.randomizerAnyDistrict,
              selected: criteria.districtIds.isEmpty,
              onTap: () => controller.clearDistricts(),
            ),
            ...districts.map((d) {
              final selected = criteria.districtIds.contains(d.id);
              return FilterOptionChip(
                label: d.name,
                selected: selected,
                onTap: () => controller.toggleDistrict(d.id),
              );
            }),
          ],
        ),
      ],
    );
  }
}

/// Food mode's venue picker: a handful of random venues straight away, with
/// an optional name search on top for when the diner already knows where
/// they're going. Stateless — the query and suggestions are owned by the
/// dialog so they outlive tab switches.
class _VenuePicker extends StatelessWidget {
  final TextEditingController controller;
  final List<Venue> pool;
  final List<Venue> suggestions;
  final bool loading;
  final ValueChanged<Venue> onPick;

  const _VenuePicker({
    required this.controller,
    required this.pool,
    required this.suggestions,
    required this.loading,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final query = value.text.trim().toLowerCase();
        final results = query.isEmpty
            ? suggestions
            : pool.where((v) => v.title.toLowerCase().contains(query)).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.randomizerSearchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: controller.clear,
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).deleteButtonTooltip,
                      ),
                isDense: true,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    l10n.randomizerSearchEmptyMessage,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final venue in results)
                _VenueTile(venue: venue, onTap: () => onPick(venue)),
          ],
        );
      },
    );
  }
}

class _VenueTile extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const _VenueTile({required this.venue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressFeedback(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _VenueSummary(venue: venue),
          ),
        ),
      ),
    );
  }
}

/// Photo + name + cuisine/district line, shared by the picker rows and the
/// selected-venue card.
class _VenueSummary extends StatelessWidget {
  final Venue venue;

  const _VenueSummary({required this.venue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final placeholder = Container(color: colorScheme.surfaceContainerHighest);

    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 56,
            height: 56,
            child: venue.coverImageUrl != null
                ? Image(
                    image: CachedNetworkImageProvider(venue.coverImageUrl!),
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return AppShimmer(child: placeholder);
                    },
                    errorBuilder: (context, error, stackTrace) => placeholder,
                  )
                : placeholder,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      venue.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Shrinks (and truncates) too, so a narrow row at large
                  // text sizes never overflows.
                  Flexible(
                    child: VenueRatingInline(
                      ratingAvg: venue.ratingAvg,
                      ratingCount: venue.ratingCount,
                    ),
                  ),
                ],
              ),
              if (venue.cuisines.isNotEmpty || venue.districtName != null) ...[
                const SizedBox(height: 2),
                Text(
                  [
                    if (venue.cuisines.isNotEmpty)
                      venue.cuisines
                          .take(2)
                          .map(
                            (c) =>
                                cuisineLabel(AppLocalizations.of(context)!, c),
                          )
                          .join(' · '),
                    if (venue.districtName != null) venue.districtName!,
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Composes the free-text request sent to BookiAI for Venue mode — reads
/// as something a diner might actually type, since it's both shown as
/// their own chat bubble and what the AI parses for cuisine/district
/// filters (see the ai-chat function's own extraction step).
String _buildVenuePrompt({
  required AppLocalizations l10n,
  required RandomizerCriteria criteria,
  required List<String> interests,
  required Map<String, String> districtNamesById,
}) {
  final clauses = <String>[l10n.randomizerPromptVenueBase];

  switch (criteria.cuisineScope) {
    case CuisineScope.myInterests:
      if (interests.isNotEmpty) {
        clauses.add(l10n.randomizerPromptCuisineInterests);
      }
      break;
    case CuisineScope.other:
      clauses.add(l10n.randomizerPromptCuisineOther);
      break;
    case CuisineScope.selectCuisines:
      if (criteria.selectedCuisines.isNotEmpty) {
        // "or", not a comma list: "serving Georgian, Asian" read as one
        // place serving both, so BookiAI hunted for that combination.
        final names = criteria.selectedCuisines
            .map((c) => cuisineLabel(l10n, c))
            .join(' ${l10n.randomizerPromptJoinOr} ');
        clauses.add(l10n.randomizerPromptCuisineSelected(names));
      }
      break;
  }

  if (criteria.districtIds.isNotEmpty) {
    final names = criteria.districtIds
        .map((id) => districtNamesById[id])
        .whereType<String>()
        .join(' ${l10n.randomizerPromptJoinOr} ');
    if (names.isNotEmpty) {
      clauses.add(l10n.randomizerPromptDistricts(names));
    }
  }

  return '${clauses.join(' ')}. ${l10n.randomizerPromptVenueFoodSuffix}';
}
