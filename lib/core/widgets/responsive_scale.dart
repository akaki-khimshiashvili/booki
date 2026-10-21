// lib/core/widgets/responsive_scale.dart
import 'package:flutter/material.dart';

/// Scales the whole app in proportion to the screen's width, the way
/// Android's own "display size" setting does: buttons, fonts, icons,
/// padding and gaps all scale together. A 360dp-wide phone (Samsung S20,
/// most compact Androids) shows the same layout as the design phone, just
/// a little smaller, instead of design-sized controls crowding a narrower
/// screen; a tablet shows it a little larger, instead of phone-sized text
/// floating in stretched-out cards.
///
/// The factor stays between [minScale] and [maxScale], so a tiny phone
/// keeps readable text and a big tablet gets a roomier layout rather than
/// a blown-up phone.
///
/// It also caps the system font-size setting at [maxTextScale]. A phone
/// set to very large text otherwise blows labels past the pills, buttons
/// and cards sized for them; up to 115% still honors the setting.
///
/// Everything lays out against a virtual screen of `size / scale`
/// logical pixels and is then drawn scaled to fit the real screen, so
/// layout code, MediaQuery, safe areas and the keyboard inset all see one
/// consistent, already-scaled world. Text stays sharp because Flutter
/// draws it at the final size rather than shrinking a bitmap.
class ResponsiveScale extends StatelessWidget {
  final Widget child;

  /// The width the app's sizes were designed for (a standard 411dp
  /// Android phone).
  static const double designWidth = 411;

  /// Never shrink past this, so even a 320dp phone keeps text readable
  /// and touch targets large enough to hit.
  static const double minScale = 0.8;

  /// Never grow past this: beyond it a tablet uses the extra width for a
  /// wider layout instead of ever-bigger controls.
  static const double maxScale = 1.3;

  static const double maxTextScale = 1.15;
  static const double minTextScale = 0.9;

  const ResponsiveScale({super.key, required this.child});

  /// The factor the app is drawn at for a screen [width] logical pixels
  /// wide: 1 at [designWidth], proportionally less or more either side.
  static double scaleFor(double width) {
    if (width <= 0) return 1;
    return (width / designWidth).clamp(minScale, maxScale);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final textScaler = media.textScaler.clamp(
      minScaleFactor: minTextScale,
      maxScaleFactor: maxTextScale,
    );
    final scale = scaleFor(media.size.width);

    if ((scale - 1).abs() < 0.01) {
      return MediaQuery(
        data: media.copyWith(textScaler: textScaler),
        child: child,
      );
    }

    final virtualSize = media.size / scale;
    return FittedBox(
      fit: BoxFit.fill,
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: virtualSize,
        child: MediaQuery(
          data: media.copyWith(
            size: virtualSize,
            devicePixelRatio: media.devicePixelRatio * scale,
            padding: media.padding / scale,
            viewPadding: media.viewPadding / scale,
            viewInsets: media.viewInsets / scale,
            systemGestureInsets: media.systemGestureInsets / scale,
            textScaler: textScaler,
          ),
          child: child,
        ),
      ),
    );
  }
}
