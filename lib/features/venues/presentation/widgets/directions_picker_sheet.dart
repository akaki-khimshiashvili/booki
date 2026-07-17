// lib/features/venues/presentation/widgets/directions_picker_sheet.dart
import 'package:flutter/material.dart';
import '../../../../core/services/directions_service.dart';
import '../../../../core/services/location_service.dart';

Future<void> showDirectionsPicker(
  BuildContext context, {
  required double destLat,
  required double destLng,
  required String venueTitle,
}) async {
  await showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(
              'Directions to $venueTitle',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Google Maps'),
              onTap: () => _launch(
                sheetContext,
                context,
                NavApp.googleMaps,
                destLat,
                destLng,
              ),
            ),
            if (Theme.of(sheetContext).platform == TargetPlatform.iOS)
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: const Text('Apple Maps'),
                onTap: () => _launch(
                  sheetContext,
                  context,
                  NavApp.appleMaps,
                  destLat,
                  destLng,
                ),
              ),
            ListTile(
              leading: const Icon(Icons.navigation_outlined),
              title: const Text('Waze'),
              onTap: () =>
                  _launch(sheetContext, context, NavApp.waze, destLat, destLng),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}

Future<void> _launch(
  BuildContext sheetContext,
  BuildContext pageContext,
  NavApp app,
  double destLat,
  double destLng,
) async {
  Navigator.of(sheetContext).pop();

  final position = await LocationService.getCurrentPosition();
  debugPrint('User position: ${position?.latitude}, ${position?.longitude}');

  try {
    await DirectionsService.launchDirections(
      app: app,
      destLat: destLat,
      destLng: destLng,
      originLat: position?.latitude,
      originLng: position?.longitude,
    );
  } catch (e) {
    debugPrint('Directions launch failed: $e');
    if (pageContext.mounted) {
      ScaffoldMessenger.of(
        pageContext,
      ).showSnackBar(SnackBar(content: Text('Could not open navigation: $e')));
    }
  }
}
