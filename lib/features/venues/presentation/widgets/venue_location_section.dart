// lib/features/venues/presentation/widgets/venue_location_section.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/services/distance_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import 'directions_picker_sheet.dart';

class VenueLocationSection extends ConsumerWidget {
  final double latitude;
  final double longitude;
  final String? addressLine;
  final String? districtName;
  final String venueTitle;

  const VenueLocationSection({
    super.key,
    required this.latitude,
    required this.longitude,
    this.addressLine,
    this.districtName,
    required this.venueTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final position = LatLng(latitude, longitude);
    final userPositionAsync = ref.watch(userPositionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Location',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            userPositionAsync.when(
              data: (userPos) {
                final distance = DistanceService.distanceMeters(
                  userLat: userPos?.latitude,
                  userLng: userPos?.longitude,
                  destLat: latitude,
                  destLng: longitude,
                );
                if (distance == null) return const SizedBox.shrink();
                return Row(
                  children: [
                    Icon(
                      Icons.near_me_outlined,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DistanceService.formatDistance(distance),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (addressLine != null || districtName != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (addressLine != null)
                      Text(addressLine!, style: theme.textTheme.bodyMedium),
                    if (districtName != null)
                      Text(
                        districtName!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

        const SizedBox(height: 12),

        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 180,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: position,
                    initialZoom: 15,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.booki.app',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: position,
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.location_on,
                            color: theme.colorScheme.primary,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outline.withValues(
                            alpha: 0.3,
                          ),
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 4),
        Text(
          '© OpenStreetMap contributors',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10,
          ),
        ),

        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          child: PressFeedback(
            child: OutlinedButton.icon(
              onPressed: () => showDirectionsPicker(
                context,
                destLat: latitude,
                destLng: longitude,
                venueTitle: venueTitle,
              ),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Get Directions'),
            ),
          ),
        ),
      ],
    );
  }
}
