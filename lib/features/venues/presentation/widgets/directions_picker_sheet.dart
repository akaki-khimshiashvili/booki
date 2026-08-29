// lib/features/venues/presentation/widgets/directions_picker_sheet.dart
import 'package:flutter/material.dart';
import '../../../../core/services/directions_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Directions to a venue — always shows [_DirectionsDialog], even on
/// Android where Google Maps is currently the only row in it (Waze is
/// gone, Apple Maps doesn't exist there): a confirmation step before
/// leaving the app is still worth the beat, not just a means to pick
/// between apps. Centered, not a sheet sliding up from an edge the tap
/// didn't come from (apple-design §7 — spatial consistency: this is a
/// small, singular decision, not a scrollable surface with room to grow,
/// and a sheet's bottom-edge origin belongs to gestures/flows that
/// actually come from the bottom of the screen).
Future<void> showDirectionsPicker(
  BuildContext context, {
  required double destLat,
  required double destLng,
  required String venueTitle,
}) async {
  final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
  final reduceMotion = MediaQuery.of(context).disableAnimations;

  final selected = await showGeneralDialog<NavApp>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        _DirectionsDialog(venueTitle: venueTitle, showAppleMaps: isIOS),
    // Materializes rather than just fading in (apple-design §12) — a
    // gentle ease-out scale-up growing from the dialog's own center, since
    // nothing on screen anchors it to an edge the way a sheet anchors to
    // the bottom.
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
      if (reduceMotion) return FadeTransition(opacity: animation, child: child);
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  if (selected == null || !context.mounted) return;
  await _launch(context, selected, destLat, destLng);
}

class _DirectionsDialog extends StatelessWidget {
  final String venueTitle;
  final bool showAppleMaps;

  const _DirectionsDialog({
    required this.venueTitle,
    required this.showAppleMaps,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.directions_rounded,
                color: colorScheme.primary,
                size: 26,
              ),
              const SizedBox(height: 10),
              Text(
                l10n.directionsDialogTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                venueTitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              _NavOptionRow(
                icon: Icons.map_rounded,
                brandColor: const Color(0xFF4285F4),
                label: l10n.googleMapsLabel,
                onTap: () => Navigator.of(context).pop(NavApp.googleMaps),
              ),
              if (showAppleMaps) ...[
                const SizedBox(height: 10),
                _NavOptionRow(
                  icon: Icons.location_on_rounded,
                  brandColor: isDark ? Colors.white : const Color(0xFF1D1D20),
                  label: l10n.appleMapsLabel,
                  onTap: () => Navigator.of(context).pop(NavApp.appleMaps),
                ),
              ],
              const SizedBox(height: 10),
              PressFeedback(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One selectable maps app — a neutral glass row (not the accent
/// [GlassButton] treatment; picking *which* app isn't this dialog's one
/// climactic action the way "Randomize" or "Show results" are elsewhere)
/// with a brand-tinted icon so Google's and Apple's rows read as visually
/// distinct entities, not two identical list items differing only in text.
class _NavOptionRow extends StatelessWidget {
  final IconData icon;
  final Color brandColor;
  final String label;
  final VoidCallback onTap;

  const _NavOptionRow({
    required this.icon,
    required this.brandColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PressFeedback(
      scale: 0.98,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: brandColor.withValues(alpha: 0.14),
                    ),
                    child: Icon(icon, size: 16, color: brandColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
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

Future<void> _launch(
  BuildContext context,
  NavApp app,
  double destLat,
  double destLng,
) async {
  final position = await LocationService.getCurrentPosition();

  if (!context.mounted) return;

  try {
    await DirectionsService.launchDirections(
      app: app,
      destLat: destLat,
      destLng: destLng,
      originLat: position?.latitude,
      originLng: position?.longitude,
    );
  } catch (e) {
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.directionsLaunchError('$e'))),
    );
  }
}
