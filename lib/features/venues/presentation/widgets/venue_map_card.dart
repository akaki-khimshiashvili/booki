// lib/features/venues/presentation/widgets/venue_map_card.dart
import 'package:flutter/material.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../providers/venue_provider.dart';
import 'venue_map.dart';

void _openFullMap(BuildContext context) {
  HapticsService.tap();
  Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const VenueMapScreen()));
}

/// Home's map widget: every venue on the app as a pin around the diner.
/// Pins open their little card right here; the expand button (or a tap on
/// empty map) opens the fullscreen map for panning and zooming.
class VenueMapCard extends ConsumerWidget {
  const VenueMapCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final count = ref.watch(venueMapPinsProvider).valueOrNull?.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                AppLocalizations.of(context)!.placesNearYou,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (count != null && count > 0)
              Text(
                AppLocalizations.of(context)!.placesCount(count),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 320,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              VenueMap(compact: true, onExpand: () => _openFullMap(context)),
              Positioned(
                top: 10,
                right: 10,
                child: _MapChromeButton(
                  icon: Icons.open_in_full_rounded,
                  tooltip: AppLocalizations.of(context)!.openFullMap,
                  onPressed: () => _openFullMap(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The map on its own screen — pan, pinch, and the same pin cards as the
/// home widget, with a button to glide back to the diner's position.
class VenueMapScreen extends ConsumerStatefulWidget {
  const VenueMapScreen({super.key});

  @override
  ConsumerState<VenueMapScreen> createState() => _VenueMapScreenState();
}

class _VenueMapScreenState extends ConsumerState<VenueMapScreen> {
  final _mapKey = GlobalKey<VenueMapState>();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final count = ref.watch(venueMapPinsProvider).valueOrNull?.length;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          VenueMap(key: _mapKey, topInset: topPadding + 64),
          Positioned(
            top: topPadding + 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                _MapChromeButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                if (count != null && count > 0)
                  GlassBlurPanel(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(
                        AppLocalizations.of(context)!.placesCount(count),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                _MapChromeButton(
                  icon: Icons.near_me_rounded,
                  tooltip: AppLocalizations.of(context)!.myLocation,
                  onPressed: () {
                    HapticsService.tap();
                    _mapKey.currentState?.recenter();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Round frosted button floating over the map.
class _MapChromeButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _MapChromeButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressFeedback(
        scale: 0.92,
        child: GlassBlurPanel(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                width: 42,
                height: 42,
                child: Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
