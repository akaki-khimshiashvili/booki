// lib/features/venues/presentation/screens/category_home_screen.dart
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../data/venue_model.dart';
import '../providers/venue_provider.dart';
import 'category_venues_screen.dart';
import 'venue_detail_screen.dart';
import '../../../ai_chat/presentation/screens/ai_chat_screen.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../booking/presentation/widgets/booking_feedback_listener.dart';
import '../../../booking/presentation/widgets/booking_outcome_listener.dart';
import '../../../booking/presentation/widgets/booking_reminder_scheduler.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../onboarding/presentation/screens/cuisine_interest_screen.dart';
import '../widgets/randomizer_dialog.dart';
import '../widgets/venue_map_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../core/widgets/venue_rating_badge.dart';

class CategoryDefinition {
  /// Stable id for this category's filter state; never shown.
  final String title;

  /// What the diner reads, in their language.
  final String Function(AppLocalizations l10n) label;
  final String Function(AppLocalizations l10n) subtitle;
  final IconData icon;
  final List<String> categoryKeys;
  final Color accentColor;
  final String? backgroundImageUrl;

  const CategoryDefinition({
    required this.title,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.categoryKeys,
    required this.accentColor,
    this.backgroundImageUrl,
  });
}

String _restaurantsCafesLabel(AppLocalizations l10n) =>
    l10n.categoryRestaurantsCafesTitle;
String _restaurantsCafesSubtitle(AppLocalizations l10n) =>
    l10n.categoryRestaurantsCafesSubtitle;

const categories = <CategoryDefinition>[
  CategoryDefinition(
    title: 'restaurants_cafes',
    label: _restaurantsCafesLabel,
    subtitle: _restaurantsCafesSubtitle,
    icon: Icons.restaurant_outlined,
    categoryKeys: ['restaurant', 'cafe'],
    accentColor: Color(0xFF34D399),
  ),
];

/// Home screen, redesigned as a bento grid: a large photo-forward featured
/// venue leads (discovery is the primary job of this screen), with smaller
/// tiles for BookiAI, category browsing, and a couple more venues alongside
/// it. "Your bookings" stays a full-width section below the grid.
class CategoryHomeScreen extends ConsumerWidget {
  /// Called when the BookiAI tile is tapped. Hosts may override navigation;
  /// otherwise the tile pushes [AiChatScreen] as a standalone route.
  final VoidCallback? onOpenAiChat;

  const CategoryHomeScreen({super.key, this.onOpenAiChat});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venuesAsync = ref.watch(venuesProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final signedIn = ref.watch(isSignedInProvider);
    final l10n = AppLocalizations.of(context)!;

    Future<void> openAiChat() async {
      if (!await requireSignIn(context, reason: AuthPromptReason.aiChat) ||
          !context.mounted) {
        return;
      }
      final callback = onOpenAiChat;
      if (callback != null) {
        callback();
      } else {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AiChatScreen()));
      }
    }

    void openVenue(String venueId) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => VenueDetailScreen(venueId: venueId)),
      );
    }

    // The randomizer never picks anything itself — it hands the composed
    // request off to BookiAI, which does the actual reasoning (venue and,
    // for Venue mode, what to eat there). Pushing a fresh AiChatScreen
    // with that as its initialMessage both opens the chat and auto-sends
    // it, so this always lands in a brand-new conversation.
    Future<void> openRandomizer() async {
      // The randomizer's pick comes from Booki AI, so it needs an account
      // too — asked up front, before they've set up a roll.
      if (!await requireSignIn(context, reason: AuthPromptReason.aiChat) ||
          !context.mounted) {
        return;
      }
      final prompt = await showRandomizer(context);
      if (prompt == null || !context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AiChatScreen(
            initialMessage: prompt,
            // A random pick should read as one confident answer, not a
            // padded-out recommendation list.
            initialMessageMaxResults: 1,
          ),
        ),
      );
    }

    void openCategory(CategoryDefinition category) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CategoryVenuesScreen(category: category),
        ),
      );
    }

    Future<void> openInterestPicker(List<String> current) async {
      if (!await requireSignIn(context, reason: AuthPromptReason.interests) ||
          !context.mounted) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CuisineInterestScreen(
            isOnboarding: false,
            initialSelection: current,
          ),
        ),
      );
    }

    // Profile load failing shouldn't block the whole home screen — treat
    // it the same as "no interests picked yet" and keep the rest working.
    final interests = profileAsync.valueOrNull?.cuisineInterests ?? const [];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(venuesProvider);
            ref.invalidate(userProfileProvider);
            ref.invalidate(venueMapPinsProvider);
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + AppBottomNav.reservedHeight(context),
            ),
            children: [
              // Guests browse freely; this is the one standing invitation
              // to sign in, at the top where it's seen but not in the way.
              if (!signedIn) ...[
                Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: const GuestAuthPrompt(
                    reason: AuthPromptReason.home,
                    compact: true,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              venuesAsync.when(
                data: (venues) => _DiscoveryBento(
                  venues: venues,
                  interests: interests,
                  showInterestPrompt: signedIn,
                  onOpenAiChat: openAiChat,
                  onOpenVenue: openVenue,
                  onOpenCategory: openCategory,
                  onEditInterests: () => openInterestPicker(interests),
                  onOpenRandomizer: openRandomizer,
                  aiPlaceholder: l10n.aiHomeInputPlaceholder,
                ),
                loading: () => _DiscoveryBentoSkeleton(
                  onOpenAiChat: openAiChat,
                  onOpenCategory: openCategory,
                  onOpenRandomizer: openRandomizer,
                  aiPlaceholder: l10n.aiHomeInputPlaceholder,
                ),
                error: (_, _) => _DiscoveryBento(
                  venues: const [],
                  interests: interests,
                  showInterestPrompt: signedIn,
                  onOpenAiChat: openAiChat,
                  onOpenVenue: openVenue,
                  onOpenCategory: openCategory,
                  onEditInterests: () => openInterestPicker(interests),
                  onOpenRandomizer: openRandomizer,
                  aiPlaceholder: l10n.aiHomeInputPlaceholder,
                ),
              ),
              const BookingFeedbackListener(),
              const BookingOutcomeListener(),
              const BookingReminderScheduler(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bento grid itself: one large featured venue, then a row mixing the
/// BookiAI entry point, category browse, and (space permitting) more
/// venues — all built from plain Rows/Columns so no new grid package is
/// needed for a handful of tiles.
///
/// When the diner has cuisine interests set, the grid splits into a "For
/// you" section (interest-matching venues lead) and a "Try something new"
/// section (one venue that doesn't match, with an explanatory line above
/// it — the point is contrast, not just another recommendation). With no
/// interests set, it falls back to a plain discovery grid plus a prompt
/// card nudging the diner to pick some.
class _DiscoveryBento extends StatelessWidget {
  final List<Venue> venues;
  final List<String> interests;
  final VoidCallback onOpenAiChat;
  final ValueChanged<String> onOpenVenue;
  final ValueChanged<CategoryDefinition> onOpenCategory;
  final VoidCallback onEditInterests;
  final VoidCallback onOpenRandomizer;
  final String aiPlaceholder;

  /// The "pick your cuisines" card — hidden for guests, who already have
  /// the sign-in banner above (picking interests needs an account).
  final bool showInterestPrompt;

  const _DiscoveryBento({
    required this.showInterestPrompt,
    required this.venues,
    required this.interests,
    required this.onOpenAiChat,
    required this.onOpenVenue,
    required this.onOpenCategory,
    required this.onEditInterests,
    required this.onOpenRandomizer,
    required this.aiPlaceholder,
  });

  bool _matches(Venue v) => v.cuisines.any(interests.contains);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    if (interests.isEmpty) {
      final featured = venues.isNotEmpty ? venues.first : null;
      final rest = venues.length > 1
          ? venues.sublist(1, venues.length)
          : const <Venue>[];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showInterestPrompt) ...[
            _InterestPromptCard(onTap: onEditInterests),
            const SizedBox(height: 16),
          ],
          if (featured != null)
            _FeaturedVenueTile(
              venue: featured,
              onTap: () => onOpenVenue(featured.id),
            )
          else
            _EmptyFeaturedTile(),
          const SizedBox(height: 12),
          _AiAndCategoryRow(
            aiPlaceholder: aiPlaceholder,
            onOpenAiChat: onOpenAiChat,
            onOpenCategory: onOpenCategory,
          ),
          const SizedBox(height: 12),
          _RandomizerCard(onTap: onOpenRandomizer),
          const SizedBox(height: 24),
          const VenueMapCard(),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 12),
            _VenueRow(venues: rest.take(2).toList(), onOpenVenue: onOpenVenue),
          ],
        ],
      );
    }

    // Interests set: lead with matches, keep AI/category, close with one
    // deliberately-different pick.
    final matching = venues.where(_matches).toList();
    final nonMatching = venues.where((v) => !_matches(v)).toList();

    final featured = matching.isNotEmpty
        ? matching.first
        : (venues.isNotEmpty ? venues.first : null);
    final moreMatching = matching.length > 1
        ? matching.sublist(1).take(2).toList()
        : const <Venue>[];
    final tryNew = nonMatching.isNotEmpty ? nonMatching.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: l10n.homeForYouTitle,
          trailing: TextButton(
            onPressed: onEditInterests,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(l10n.changeInterests),
          ),
        ),
        const SizedBox(height: 10),
        if (featured != null)
          _FeaturedVenueTile(
            venue: featured,
            onTap: () => onOpenVenue(featured.id),
          )
        else
          _EmptyFeaturedTile(),
        const SizedBox(height: 12),
        _AiAndCategoryRow(
          aiPlaceholder: aiPlaceholder,
          onOpenAiChat: onOpenAiChat,
          onOpenCategory: onOpenCategory,
        ),
        const SizedBox(height: 12),
        _RandomizerCard(onTap: onOpenRandomizer),
        const SizedBox(height: 24),
        const VenueMapCard(),
        if (moreMatching.isNotEmpty) ...[
          const SizedBox(height: 12),
          _VenueRow(venues: moreMatching, onOpenVenue: onOpenVenue),
        ],
        if (tryNew != null) ...[
          const SizedBox(height: 24),
          Text(l10n.homeTryNewTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            l10n.homeTryNewSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          _FeaturedVenueTile(
            venue: tryNew,
            onTap: () => onOpenVenue(tryNew.id),
          ),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        ?trailing,
      ],
    );
  }
}

class _AiAndCategoryRow extends StatelessWidget {
  final String aiPlaceholder;
  final VoidCallback onOpenAiChat;
  final ValueChanged<CategoryDefinition> onOpenCategory;

  const _AiAndCategoryRow({
    required this.aiPlaceholder,
    required this.onOpenAiChat,
    required this.onOpenCategory,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _AiPromptTile(placeholder: aiPlaceholder, onTap: onOpenAiChat),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _CategoryTile(
            category: categories.first,
            onTap: () => onOpenCategory(categories.first),
          ),
        ),
      ],
    );
  }
}

class _VenueRow extends StatelessWidget {
  final List<Venue> venues;
  final ValueChanged<String> onOpenVenue;

  const _VenueRow({required this.venues, required this.onOpenVenue});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in venues.indexed) ...[
          if (entry.$1 > 0) const SizedBox(width: 12),
          Expanded(
            child: _SmallVenueTile(
              venue: entry.$2,
              onTap: () => onOpenVenue(entry.$2.id),
            ),
          ),
        ],
      ],
    );
  }
}

const double _tileRadius = 22;

/// Frosted-glass colors shared by every icon-led home tile — a flat,
/// translucent milky fill and a single hairline white edge. No gradients,
/// no glow: the glass reads from translucency, blur and the edge alone.
Color _glassFill(bool isDark) => isDark
    ? Colors.white.withValues(alpha: 0.06)
    : Colors.white.withValues(alpha: 0.55);

Color _glassBorder(bool isDark) => isDark
    ? Colors.white.withValues(alpha: 0.14)
    : Colors.white.withValues(alpha: 0.85);

/// Icon container shared by every tile in this file — a smaller pane of
/// the same frosted glass, the icon itself carrying the accent.
class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color accent;

  static const double size = 46;
  static const double iconSize = 22;

  const _IconBadge({required this.icon, required this.accent});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _glassFill(isDark),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _glassBorder(isDark)),
      ),
      child: Icon(icon, color: accent, size: iconSize),
    );
  }
}

/// Small frosted circle around a trailing chevron, so the affordance reads
/// as part of the same glass material as the badge.
class _GlassChevron extends StatelessWidget {
  const _GlassChevron();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _glassFill(isDark),
        border: Border.all(color: _glassBorder(isDark)),
      ),
      child: Icon(
        Icons.chevron_right_rounded,
        color: theme.colorScheme.onSurfaceVariant,
        size: 18,
      ),
    );
  }
}

/// Shared pressable glass shell for every icon-led home tile ([_ActionCard]
/// and [_SquareActionTile], and everything built from them — BookiAI, the
/// category tile, the randomizer card, the interest prompt): a backdrop
/// blur under a flat translucent frost, with a hairline white edge. The
/// card dips the instant a finger lands, not when it lifts (apple-design
/// §1 — feedback starts on press), and springs back on release *or*
/// cancel, so dragging off to abort reads as cleanly as committing the tap.
class _PressableTile extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const _PressableTile({required this.onTap, required this.child});

  @override
  State<_PressableTile> createState() => _PressableTileState();
}

class _PressableTileState extends State<_PressableTile> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(_tileRadius);

    // A short, non-bouncy scale reads fine even with reduced motion on —
    // no slide, no overshoot, just the kind of immediate opacity/scale
    // feedback apple-design §14 says to keep rather than strip.
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              // Frost laid over the page surface so the tile still lifts
              // off the flat home background it sits on.
              color: Color.alphaBlend(
                _glassFill(isDark),
                theme.colorScheme.surfaceContainer,
              ),
              borderRadius: borderRadius,
              border: Border.all(color: _glassBorder(isDark)),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                onTapDown: (_) => _setPressed(true),
                onTapCancel: () => _setPressed(false),
                onTapUp: (_) => _setPressed(false),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width action row shared by [_InterestPromptCard] and
/// [_RandomizerCard]: icon, a title that says exactly what the card does,
/// a one-line description, trailing chevron. Title carries the hierarchy
/// on its own — no eyebrow label, no badge, nothing else fighting for the
/// eye — set in the app's own display serif ([AppTheme]'s Fraunces) so it
/// reads as considered typography rather than a bolded system-font label.
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return _PressableTile(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _IconBadge(icon: icon, accent: accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Two lines: Georgian runs much longer than English and
                  // was cut off mid-word at one.
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const _GlassChevron(),
          ],
        ),
      ),
    );
  }
}

/// Nudges diners who skipped onboarding (or haven't picked yet) to set
/// their taste, without blocking anything — home still works fine without
/// it, this is just an invitation.
class _InterestPromptCard extends StatelessWidget {
  final VoidCallback onTap;

  const _InterestPromptCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return _ActionCard(
      icon: Icons.restaurant_menu,
      accent: colorScheme.primary,
      title: l10n.homePickInterestsPrompt,
      subtitle: l10n.homePickInterestsSubtitle,
      onTap: onTap,
    );
  }
}

/// "Feeling lucky?" entry point — opens the randomizer popup, which can
/// either roll the dice for a random venue (optionally scoped to a cuisine
/// or neighborhood) or fall back to a plain name search.
class _RandomizerCard extends StatelessWidget {
  final VoidCallback onTap;

  const _RandomizerCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return _ActionCard(
      icon: Icons.question_mark_rounded,
      accent: colorScheme.primary,
      title: l10n.randomizerHomeTitle,
      subtitle: l10n.randomizerHomeSubtitle,
      onTap: onTap,
    );
  }
}

/// Same grid shape as [_DiscoveryBento], with a shimmering placeholder for
/// the featured-tile slot while venues are loading — the AI and category
/// tiles don't depend on the venues fetch, so they render live
/// immediately instead of also skeletonizing.
class _DiscoveryBentoSkeleton extends StatelessWidget {
  final VoidCallback onOpenAiChat;
  final ValueChanged<CategoryDefinition> onOpenCategory;
  final VoidCallback onOpenRandomizer;
  final String aiPlaceholder;

  const _DiscoveryBentoSkeleton({
    required this.onOpenAiChat,
    required this.onOpenCategory,
    required this.onOpenRandomizer,
    required this.aiPlaceholder,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppShimmer(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _AiAndCategoryRow(
          aiPlaceholder: aiPlaceholder,
          onOpenAiChat: onOpenAiChat,
          onOpenCategory: onOpenCategory,
        ),
        const SizedBox(height: 12),
        _RandomizerCard(onTap: onOpenRandomizer),
      ],
    );
  }
}

/// Large lead tile — a real photo, the whole point of leading with
/// discovery per the chosen home-page direction.
class _FeaturedVenueTile extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const _FeaturedVenueTile({required this.venue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PressFeedback(
      scale: 0.985,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                venue.coverImageUrl != null
                    ? Image(
                        image: CachedNetworkImageProvider(venue.coverImageUrl!),
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return AppShimmer(
                            child: Container(
                              color: colorScheme.surfaceContainerHigh,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            Container(color: colorScheme.surfaceContainerHigh),
                      )
                    : Container(
                        color: colorScheme.surfaceContainerHigh,
                        child: Icon(
                          Icons.storefront_outlined,
                          size: 40,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.35, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: VenueRatingBadge(
                    ratingAvg: venue.ratingAvg,
                    ratingCount: venue.ratingCount,
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        venue.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      if (venue.districtName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          venue.districtName!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyFeaturedTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Icon(
            Icons.storefront_outlined,
            size: 32,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Smaller companion venue tile used in the row under the featured one.
class _SmallVenueTile extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const _SmallVenueTile({required this.venue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PressFeedback(
      scale: 0.97,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                venue.coverImageUrl != null
                    ? Image(
                        image: CachedNetworkImageProvider(venue.coverImageUrl!),
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return AppShimmer(
                            child: Container(
                              color: colorScheme.surfaceContainerHigh,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            Container(color: colorScheme.surfaceContainerHigh),
                      )
                    : Container(color: colorScheme.surfaceContainerHigh),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.4, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.7),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: VenueRatingBadge(
                    ratingAvg: venue.ratingAvg,
                    ratingCount: venue.ratingCount,
                    compact: true,
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Text(
                    venue.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Half-width square tile shared by [_AiPromptTile] and [_CategoryTile] —
/// icon up top, title + one-line description anchored to the bottom. The
/// title is set as-is, no all-caps label above it: what the card is called
/// *is* the headline, nothing stands between the eye and it.
class _SquareActionTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String caption;
  final VoidCallback onTap;

  const _SquareActionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return _PressableTile(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _IconBadge(icon: icon, accent: accent),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    caption,
                    maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.05
                        ? 2
                        : 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// BookiAI entry tile — square-ish, icon-led, tap opens the BookiAi tab.
/// Titled plainly "BookiAI" so the card names itself instead of leaning on
/// the dynamic placeholder text alone to carry that meaning.
class _AiPromptTile extends StatelessWidget {
  final String placeholder;
  final VoidCallback onTap;

  const _AiPromptTile({required this.placeholder, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return _SquareActionTile(
      icon: Icons.auto_awesome,
      accent: colorScheme.primary,
      title: 'BookiAI',
      caption: placeholder,
      onTap: onTap,
    );
  }
}

/// Category browse tile — same footprint as the AI tile so the two sit
/// evenly side by side. Shows the category's own subtitle underneath —
/// data the model already carries but the tile never surfaced before.
class _CategoryTile extends StatelessWidget {
  final CategoryDefinition category;
  final VoidCallback onTap;

  const _CategoryTile({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _SquareActionTile(
      icon: category.icon,
      accent: category.accentColor,
      title: category.label(AppLocalizations.of(context)!),
      caption: category.subtitle(AppLocalizations.of(context)!),
      onTap: onTap,
    );
  }
}
