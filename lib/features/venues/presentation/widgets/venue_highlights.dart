// lib/features/venues/presentation/widgets/venue_highlights.dart
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/cuisine_labels.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../data/venue_detail_model.dart';
import 'fullscreen_gallery.dart';

/// Outer corner of the whole mosaic, and the gap between its tiles.
const double _kOuterRadius = 20;
const double _kGap = 4;

/// Mosaic height as a fraction of its width — tall enough that the lead
/// photo reads as a photo, not a strip.
const double _kHeightFactor = 0.64;

/// A venue's exterior/interior photos as one rounded mosaic — a large lead
/// photo with up to two smaller ones stacked beside it, the last carrying a
/// "+N" when there are more — instead of a sideways strip of same-size
/// cards that hides most of them off-screen.
///
/// The group is clipped as a single shape with thin gaps between tiles
/// (like a Photos memory), so it reads as one object rather than three
/// cards. Each tile flies into the fullscreen gallery from where it sits
/// (shared [mediaHeroTag]), and a photo fades in once decoded instead of
/// popping in over the shimmer.
class VenueHighlights extends StatelessWidget {
  final List<VenueMediaItem> items;

  const VenueHighlights({super.key, required this.items});

  void _open(BuildContext context, int index) {
    HapticsService.tap();
    Navigator.of(context).push(
      galleryRoute(
        items: items.map((m) => GalleryPhoto(id: m.id, url: m.url)).toList(),
        initialIndex: index,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                AppLocalizations.of(context)!.highlightsTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (items.length > 1)
              Text(
                '${items.length} photos',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _Mosaic(
          itemCount: items.length,
          tileBuilder: (index, {int extra = 0, bool lead = false}) =>
              _HighlightTile(
                item: items[index],
                extraCount: extra,
                showCategory: lead,
                onTap: () => _open(context, index),
              ),
        ),
      ],
    );
  }
}

/// Loading placeholder with the exact geometry the real mosaic will have,
/// so nothing shifts when photos arrive.
class VenueHighlightsSkeleton extends StatelessWidget {
  const VenueHighlightsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).colorScheme.surfaceContainerHigh;
    return AppShimmer(
      child: _Mosaic(
        itemCount: 3,
        tileBuilder: (_, {int extra = 0, bool lead = false}) =>
            ColoredBox(color: fill),
      ),
    );
  }
}

typedef _TileBuilder = Widget Function(int index, {int extra, bool lead});

class _Mosaic extends StatelessWidget {
  final int itemCount;
  final _TileBuilder tileBuilder;

  const _Mosaic({required this.itemCount, required this.tileBuilder});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final Widget content;

        if (itemCount == 1) {
          content = AspectRatio(
            aspectRatio: 16 / 10,
            child: tileBuilder(0, lead: true),
          );
        } else if (itemCount == 2) {
          content = SizedBox(
            height: width * 0.56,
            child: Row(
              children: [
                Expanded(child: tileBuilder(0, lead: true)),
                const SizedBox(width: _kGap),
                Expanded(child: tileBuilder(1)),
              ],
            ),
          );
        } else {
          content = SizedBox(
            height: width * _kHeightFactor,
            child: Row(
              children: [
                Expanded(flex: 2, child: tileBuilder(0, lead: true)),
                const SizedBox(width: _kGap),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: tileBuilder(1)),
                      const SizedBox(height: _kGap),
                      Expanded(child: tileBuilder(2, extra: itemCount - 3)),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(_kOuterRadius),
          child: content,
        );
      },
    );
  }
}

class _HighlightTile extends StatelessWidget {
  final VenueMediaItem item;
  final int extraCount;
  final bool showCategory;
  final VoidCallback onTap;

  const _HighlightTile({
    required this.item,
    required this.onTap,
    this.extraCount = 0,
    this.showCategory = false,
  });

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).colorScheme.surfaceContainerHigh;

    return PressFeedback(
      scale: 0.98,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: mediaHeroTag(item.id),
              child: Image(
                image: CachedNetworkImageProvider(item.url),
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, wasSync) {
                  if (wasSync) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      AppShimmer(child: ColoredBox(color: fill)),
                      AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        child: child,
                      ),
                    ],
                  );
                },
                errorBuilder: (_, _, _) => ColoredBox(
                  color: fill,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
            if (extraCount > 0)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.42),
                child: Center(
                  child: Text(
                    '+$extraCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            if (showCategory && item.category.isNotEmpty)
              Positioned(
                left: 10,
                bottom: 10,
                child: _GlassLabel(
                  text: mediaCategoryLabel(
                    AppLocalizations.of(context)!,
                    item.category,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small frosted label over a photo — dark material so white text stays
/// legible over any image.
class _GlassLabel extends StatelessWidget {
  final String text;

  const _GlassLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}
