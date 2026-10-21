// lib/features/venues/presentation/widgets/venue_map.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:vector_map_tiles/vector_map_tiles.dart' as vmt;

import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../data/cached_map_style.dart';
import '../../data/venue_map_pin.dart';
import '../providers/venue_provider.dart';
import '../screens/venue_detail_screen.dart';

/// Where the map opens when the diner's location isn't available (central
/// Tbilisi), and how close it starts.
const LatLng kMapFallbackCenter = LatLng(41.7151, 44.8271);
const double _kInitialZoom = 13;

// ---------------------------------------------------------------------
// Base map — OpenFreeMap: free, no API key, no usage limits, commercial
// use allowed. It serves vector tiles; vector_map_tiles renders them to
// images once per tile ("raster" layer mode), so panning costs the same
// as plain image tiles instead of re-drawing every road each frame.
// ---------------------------------------------------------------------

const String _kLightStyle = 'https://tiles.openfreemap.org/styles/liberty';
const String _kDarkStyle = 'https://tiles.openfreemap.org/styles/dark';

/// The map style (colors, layers, where tiles come from), loaded once per
/// app run and shared by every map — not re-downloaded per screen. Saved
/// on the device, so the map opens instantly and still draws offline (see
/// readCachedMapStyle).
final _mapStyleProvider = FutureProvider.family<vmt.Style, bool>((ref, dark) {
  return readCachedMapStyle(dark ? _kDarkStyle : _kLightStyle);
});

/// The app's base map, in the palette people know from Google/Apple Maps
/// (OpenFreeMap "Liberty": warm land, white roads, blue water, green
/// parks; its "Dark" style in dark mode). Until the style has loaded — or
/// if it can't be — plain OpenStreetMap tiles stand in, so there's never
/// a blank map.
class AppMapTiles extends ConsumerWidget {
  const AppMapTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = ref.watch(_mapStyleProvider(dark)).valueOrNull;
    if (style == null) {
      return TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.booki.app',
      );
    }
    return vmt.VectorTileLayer(
      theme: style.theme,
      sprites: style.sprites,
      tileProviders: style.providers,
      layerMode: vmt.VectorTileLayerMode.raster,
      maximumZoom: 19,
      memoryTileCacheMaxSize: 80,
    );
  }
}

/// Tile credit the OpenFreeMap/OpenStreetMap terms require, folded into
/// a small "i" button on the map instead of a line of text — tapping it
/// shows the full credit, the same way Apple/Google Maps handle it.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  static const _credit = 'OpenFreeMap © OpenMapTiles © OpenStreetMap';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.55);

    return Semantics(
      button: true,
      label: AppLocalizations.of(context)!.mapCreditsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text(_credit))),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: 0.6,
              ),
            ),
            child: Icon(Icons.info_outline_rounded, size: 14, color: fg),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Pin geometry
// ---------------------------------------------------------------------

/// Pin head diameter for a zoom level. Pins grow as you zoom in and shrink
/// as you zoom out, like real map pins, but never below a size that's
/// easy to spot and tap, and never so big they bury the streets.
double pinHeadForZoom(double zoom) =>
    (44 * math.pow(1.15, zoom - 14)).clamp(32.0, 64.0).toDouble();

/// Full pin height (round head + point) for a head diameter.
double pinHeightFor(double head) => head * 1.3;

/// Pins resize per whole zoom level, not continuously: the pin list is
/// only rebuilt a handful of times during a pinch instead of every frame.
int _zoomLevel(double zoom) => zoom.floor().clamp(3, 19);

/// From this zoom level up, each pin also shows the venue's name under it
/// (the way Apple Maps labels places once there's room).
const int _kLabelZoom = 15;
const double _kLabelWidth = 120;
const double _kLabelHeight = 32;

/// Below this zoom level, pins closer than [_kClusterCell] px merge into
/// one count bubble, so a zoomed-out city is a few markers, not a hundred
/// overlapping ones.
const int _kClusterUntilZoom = 16;
const double _kClusterCell = 56;

const double _kSelectedScale = 1.2;

// Popup geometry. The popup is its own marker anchored to the same point
// as the pin, sitting just above the pin's head, so it moves with the map
// like it's attached to the pin instead of floating over it.
const double _kPopupWidth = 248;
const double _kPopupCardHeight = 150;
const double _kPopupArrow = 8;
const double _kPopupGap = 6;
double _popupMarkerHeight(double pinHeight) =>
    _kPopupCardHeight + _kPopupArrow + _kPopupGap + pinHeight;

double _selectedPinHeight(int level) =>
    pinHeightFor(pinHeadForZoom(level.toDouble()) * _kSelectedScale);

// ---------------------------------------------------------------------
// Pin artwork, drawn once and reused
// ---------------------------------------------------------------------

/// Every pin at a given size/color/glyph looks identical, so its artwork
/// is painted once into a bitmap and every pin shows that bitmap. Painting
/// a shadowed vector shape per pin per frame is what made the map stutter
/// with ~100 venues on it.
final Map<String, ui.Image> _pinArtCache = {};

ui.Image _pinArt({
  required double head,
  required Color fill,
  required IconData icon,
  required double pixelRatio,
}) {
  final key =
      '${head.toStringAsFixed(1)}|${fill.toARGB32()}|${icon.codePoint}|$pixelRatio';
  final cached = _pinArtCache[key];
  if (cached != null) return cached;

  final width = head + 8;
  final height = pinHeightFor(head);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);

  final cx = width / 2;
  final r = head / 2;
  final stroke = math.max(2.0, head * 0.07);

  // Soft contact shadow under the tip — baked in, so it costs nothing at
  // draw time.
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(cx, height - head * 0.06),
      width: head * 0.5,
      height: head * 0.12,
    ),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );

  // A round head flowing into a point: two curves leave the head's lower
  // sides and meet at the tip, so the outline is one continuous drop.
  Path drop(double radius, double tipY, double dy) => Path()
    ..addOval(Rect.fromCircle(center: Offset(cx, radius + dy), radius: radius))
    ..moveTo(cx - radius * 0.72, radius * 1.7 + dy)
    ..quadraticBezierTo(cx - radius * 0.18, tipY - radius * 0.3, cx, tipY)
    ..quadraticBezierTo(
      cx + radius * 0.18,
      tipY - radius * 0.3,
      cx + radius * 0.72,
      radius * 1.7 + dy,
    )
    ..close();

  canvas.drawPath(
    drop(r, height, 0),
    Paint()..color = Colors.black.withValues(alpha: 0.18),
  );
  canvas.drawPath(drop(r, height - 1, 0), Paint()..color = Colors.white);
  canvas.drawPath(
    drop(r - stroke, height - stroke * 1.6, stroke),
    Paint()..color = fill,
  );

  final glyph = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: head * 0.46,
        color: Colors.white,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  glyph.paint(canvas, Offset(cx - glyph.width / 2, r - glyph.height / 2));

  final image = recorder.endRecording().toImageSync(
    (width * pixelRatio).ceil(),
    (height * pixelRatio).ceil(),
  );
  _pinArtCache[key] = image;
  return image;
}

/// The pin artwork on its own (no gestures), shared with the venue page's
/// location map so a venue's pin looks the same everywhere.
class MapPinGraphic extends StatelessWidget {
  final double head;
  final IconData icon;
  final bool emphasized;

  const MapPinGraphic({
    super.key,
    required this.head,
    this.icon = Icons.restaurant_rounded,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final fill = emphasized
        ? Color.lerp(primary, Colors.black, 0.12)!
        : primary;
    return RawImage(
      image: _pinArt(
        head: head,
        fill: fill,
        icon: icon,
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      width: head + 8,
      height: pinHeightFor(head),
      filterQuality: FilterQuality.medium,
    );
  }
}

IconData _iconFor(VenueMapPin pin) => pin.primaryCategory == 'cafe'
    ? Icons.local_cafe_rounded
    : Icons.restaurant_rounded;

// ---------------------------------------------------------------------
// The map
// ---------------------------------------------------------------------

/// Every venue on the app as a pin, centered on the diner. Tapping a pin
/// opens a small card right above it — cover photo, name, rating, and
/// "View details" — tied to the pin, so it pans and zooms with the map.
/// Tapping empty map closes it; tapping another pin moves it there.
/// Zoomed out, nearby pins merge into count bubbles; tapping one zooms in.
///
/// [compact] is the home-screen widget: it doesn't pan or zoom by touch (so
/// it never fights the page's own scroll), and a tap on empty map calls
/// [onExpand] to open the fullscreen map instead. The camera still moves
/// on its own to keep a selected pin's card fully in view.
class VenueMap extends ConsumerStatefulWidget {
  final bool compact;
  final VoidCallback? onExpand;

  /// Space along the top that floating chrome covers (the fullscreen
  /// map's buttons), so a selected pin's card is never framed under it.
  final double topInset;

  const VenueMap({
    super.key,
    this.compact = false,
    this.onExpand,
    this.topInset = 0,
  });

  @override
  ConsumerState<VenueMap> createState() => VenueMapState();
}

class VenueMapState extends ConsumerState<VenueMap>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  // Created in initState, not lazily: a map that never glided would
  // otherwise first build it inside dispose(), where looking up the
  // ticker's TickerMode ancestor is no longer allowed.
  late final AnimationController _camera;
  bool _mapReady = false;
  bool _centeredOnUser = false;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _camera = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// Glides the camera to [target] on a critically damped spring, always
  /// starting from wherever the map is right now — so a second tap mid-
  /// glide just redirects it rather than jumping (apple-design §3).
  void _glideTo(LatLng target, {double? zoom}) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final from = camera.center;
    final fromZoom = camera.zoom;
    final toZoom = zoom ?? fromZoom;

    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _mapController.move(target, toZoom);
      return;
    }

    _camera.stop();
    _camera.value = 0;
    void tick() {
      final t = _camera.value.clamp(0.0, 1.0);
      _mapController.move(
        LatLng(
          from.latitude + (target.latitude - from.latitude) * t,
          from.longitude + (target.longitude - from.longitude) * t,
        ),
        fromZoom + (toZoom - fromZoom) * t,
      );
    }

    _camera.addListener(tick);
    _camera
        .animateWith(SpringSimulation(appleSpring(response: 0.45), 0, 1, 0))
        .whenCompleteOrCancel(() => _camera.removeListener(tick));
  }

  /// Recenters on the diner (or the fallback center when unknown).
  void recenter() {
    final position = ref.read(userPositionProvider).valueOrNull;
    setState(() => _selectedId = null);
    _glideTo(
      position != null
          ? LatLng(position.latitude, position.longitude)
          : kMapFallbackCenter,
      zoom: _kInitialZoom,
    );
  }

  void _select(VenueMapPin pin) {
    HapticsService.tap();
    setState(() => _selectedId = pin.id);
    if (!_mapReady) return;

    // Frame the pin + its card together: center the map on a point above
    // the pin by half the card's height, so the whole thing sits in the
    // middle of whatever space is actually visible.
    final camera = _mapController.camera;
    final pinPx = camera.project(LatLng(pin.latitude, pin.longitude));
    final pinHeight = _selectedPinHeight(_zoomLevel(camera.zoom));
    final centerPx = math.Point<double>(
      pinPx.x,
      pinPx.y - _popupMarkerHeight(pinHeight) / 2 - widget.topInset / 2,
    );
    _glideTo(camera.unproject(centerPx));
  }

  /// A count bubble opens up: zoom in two levels on its middle, which is
  /// usually enough to split it into its pins.
  void _expandCluster(LatLng center) {
    HapticsService.tap();
    if (!_mapReady) return;
    final zoom = _mapController.camera.zoom;
    _glideTo(center, zoom: math.min(zoom + 2, 18));
  }

  void _deselectOrExpand() {
    if (_selectedId != null) {
      setState(() => _selectedId = null);
    } else if (widget.compact) {
      widget.onExpand?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinsAsync = ref.watch(venueMapPinsProvider);
    final position = ref.watch(userPositionProvider).valueOrNull;
    final userPoint = position != null
        ? LatLng(position.latitude, position.longitude)
        : null;

    // The first fix of the diner's location arrives after the map is
    // built — glide there once, unless they've already picked a pin.
    if (userPoint != null && !_centeredOnUser && _mapReady) {
      _centeredOnUser = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedId == null) {
          _glideTo(userPoint, zoom: _kInitialZoom);
        }
      });
    }

    final pins = pinsAsync.valueOrNull ?? const <VenueMapPin>[];

    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: userPoint ?? kMapFallbackCenter,
            initialZoom: _kInitialZoom,
            minZoom: 5,
            maxZoom: 19,
            backgroundColor: theme.colorScheme.surfaceContainerHigh,
            interactionOptions: InteractionOptions(
              flags: widget.compact
                  ? InteractiveFlag.none
                  : InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () {
              _mapReady = true;
              if (userPoint != null) _centeredOnUser = true;
            },
            onTap: (_, _) => _deselectOrExpand(),
          ),
          children: [
            const AppMapTiles(),
            if (userPoint != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: userPoint,
                    width: 44,
                    height: 44,
                    child: const _UserLocationDot(),
                  ),
                ],
              ),
            _VenuePinsLayer(
              pins: pins,
              selectedId: _selectedId,
              onSelect: _select,
              onExpandCluster: _expandCluster,
              onViewDetails: (pin) => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VenueDetailScreen(venueId: pin.id),
                ),
              ),
            ),
          ],
        ),
        if (pinsAsync.isLoading)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: Center(child: _LoadingPill()),
          ),
        const Positioned(left: 4, bottom: 4, child: MapAttribution()),
      ],
    );
  }
}

/// The venue pins, clusters and selected-pin card, as one map layer.
///
/// A map layer rebuilds on every camera frame while panning. This one
/// keeps its marker list (and so every pin widget in it) cached, and only
/// rebuilds it when something that changes what's drawn changes: the
/// whole-number zoom level (pin size, clustering, labels), the selection,
/// or the venue list. In between, panning just moves the same cached pins.
class _VenuePinsLayer extends StatefulWidget {
  final List<VenueMapPin> pins;
  final String? selectedId;
  final ValueChanged<VenueMapPin> onSelect;
  final ValueChanged<LatLng> onExpandCluster;
  final ValueChanged<VenueMapPin> onViewDetails;

  const _VenuePinsLayer({
    required this.pins,
    required this.selectedId,
    required this.onSelect,
    required this.onExpandCluster,
    required this.onViewDetails,
  });

  @override
  State<_VenuePinsLayer> createState() => _VenuePinsLayerState();
}

class _VenuePinsLayerState extends State<_VenuePinsLayer> {
  List<Marker> _markers = const [];
  Object? _builtFor;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final level = _zoomLevel(camera.zoom);
    final primary = Theme.of(context).colorScheme.primary;
    final key = (level, widget.selectedId, widget.pins, primary);
    if (key != _builtFor) {
      _builtFor = key;
      _markers = _buildMarkers(camera, level);
    }
    return MarkerLayer(markers: _markers);
  }

  List<Marker> _buildMarkers(MapCamera camera, int level) {
    VenueMapPin? selected;
    final others = <VenueMapPin>[];
    for (final pin in widget.pins) {
      if (pin.id == widget.selectedId) {
        selected = pin;
      } else {
        others.add(pin);
      }
    }

    final markers = <Marker>[];
    if (level >= _kClusterUntilZoom) {
      for (final pin in others) {
        markers.add(_pinMarker(pin, level, selected: false));
      }
    } else {
      // Grid clustering in screen pixels at this zoom level: pins that
      // land in the same cell merge. Cheap enough to redo per level.
      final cells = <(int, int), List<VenueMapPin>>{};
      for (final pin in others) {
        final p = camera.project(
          LatLng(pin.latitude, pin.longitude),
          level.toDouble(),
        );
        final cell = (
          (p.x / _kClusterCell).floor(),
          (p.y / _kClusterCell).floor(),
        );
        (cells[cell] ??= []).add(pin);
      }
      for (final group in cells.values) {
        if (group.length == 1) {
          markers.add(_pinMarker(group.single, level, selected: false));
        } else {
          markers.add(_clusterMarker(group));
        }
      }
    }

    // The selected pin is drawn last so it's never under a neighbour or a
    // bubble, and its card last of all. It's never folded into a cluster.
    if (selected != null) {
      final pin = selected;
      final pinHeight = _selectedPinHeight(level);
      markers
        ..add(_pinMarker(pin, level, selected: true))
        ..add(
          Marker(
            key: ValueKey('popup-${pin.id}'),
            point: LatLng(pin.latitude, pin.longitude),
            width: _kPopupWidth,
            height: _popupMarkerHeight(pinHeight),
            alignment: Alignment.topCenter,
            child: _PinPopup(
              pin: pin,
              pinHeight: pinHeight,
              onViewDetails: () => widget.onViewDetails(pin),
            ),
          ),
        );
    }
    return markers;
  }

  Marker _pinMarker(VenueMapPin pin, int level, {required bool selected}) {
    final head =
        pinHeadForZoom(level.toDouble()) * (selected ? _kSelectedScale : 1);
    final pinHeight = pinHeightFor(head);
    final showLabel = level >= _kLabelZoom && !selected;
    final width = showLabel ? math.max(head + 8, _kLabelWidth) : head + 8;
    final height = pinHeight + (showLabel ? _kLabelHeight : 0);

    return Marker(
      key: ValueKey('pin-${pin.id}'),
      point: LatLng(pin.latitude, pin.longitude),
      width: width,
      height: height,
      // The pin's tip sits exactly on the venue; any label hangs below it.
      alignment: Alignment(0, 1 - 2 * pinHeight / height),
      child: _VenuePin(
        pin: pin,
        head: head,
        showLabel: showLabel,
        selected: selected,
        onTap: () => widget.onSelect(pin),
      ),
    );
  }

  Marker _clusterMarker(List<VenueMapPin> group) {
    var lat = 0.0;
    var lng = 0.0;
    for (final pin in group) {
      lat += pin.latitude;
      lng += pin.longitude;
    }
    final center = LatLng(lat / group.length, lng / group.length);
    final size = 38 + math.min(group.length, 40) / 40 * 14;
    return Marker(
      key: ValueKey('cluster-${group.first.id}-${group.length}'),
      point: center,
      width: size,
      height: size,
      child: _ClusterBubble(
        count: group.length,
        size: size,
        onTap: () => widget.onExpandCluster(center),
      ),
    );
  }
}

/// A classic map pin in the app's own color, with a glyph for what kind of
/// place it is. Dips on touch-down (apple-design §1); up close, the
/// venue's name sits under it with a halo so it reads over any street.
class _VenuePin extends StatefulWidget {
  final VenueMapPin pin;
  final double head;
  final bool showLabel;
  final bool selected;
  final VoidCallback onTap;

  const _VenuePin({
    required this.pin,
    required this.head,
    required this.showLabel,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_VenuePin> createState() => _VenuePinState();
}

class _VenuePinState extends State<_VenuePin> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: _pressed ? 0.9 : 1.0,
            alignment: Alignment.bottomCenter,
            duration: Duration(milliseconds: _pressed ? 100 : 200),
            curve: const Cubic(0.23, 1, 0.32, 1),
            child: MapPinGraphic(
              head: widget.head,
              icon: _iconFor(widget.pin),
              emphasized: widget.selected,
            ),
          ),
          if (widget.showLabel)
            SizedBox(
              width: _kLabelWidth,
              height: _kLabelHeight,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _HaloLabel(text: widget.pin.title),
              ),
            ),
        ],
      ),
    );
  }
}

/// Several venues too close to tell apart at this zoom, as one bubble with
/// how many there are — the app's color, a white ring so it separates from
/// the map, and a soft halo instead of a (costly) blurred shadow.
class _ClusterBubble extends StatelessWidget {
  final int count;
  final double size;
  final VoidCallback onTap;

  const _ClusterBubble({
    required this.count,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return PressFeedback(
      scale: 0.9,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primary.withValues(alpha: 0.25),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primary,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.34,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A place name drawn the way map apps label places: the text sits on a
/// halo of the map's own background color, so it stays legible over roads
/// and other labels without needing a box behind it.
class _HaloLabel extends StatelessWidget {
  final String text;

  const _HaloLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const base = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      height: 1.15,
      letterSpacing: 0.1,
    );
    Text label(TextStyle style) => Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        label(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeJoin = StrokeJoin.round
              ..color = isDark ? const Color(0xFF1C1C1E) : Colors.white,
          ),
        ),
        label(
          base.copyWith(
            color: Color.lerp(
              theme.colorScheme.primary,
              isDark ? Colors.white : Colors.black,
              0.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// The small card over a selected pin. Materializes from its arrow — the
/// point closest to the pin — with a quick scale + fade, so it visibly
/// comes out of the pin that was tapped (emil: popovers scale from their
/// trigger, never from their own center or from nothing).
class _PinPopup extends StatelessWidget {
  final VenueMapPin pin;
  final VoidCallback onViewDetails;

  final double pinHeight;

  const _PinPopup({
    required this.pin,
    required this.pinHeight,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final photoUrl = pin.coverImageUrl;

    final card = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: colorScheme.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.12),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Container(
              height: _kPopupCardHeight,
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: photoUrl != null
                              ? Image(
                                  image: CachedNetworkImageProvider(photoUrl),
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return AppShimmer(
                                      child: ColoredBox(
                                        color: colorScheme.surfaceContainerHigh,
                                      ),
                                    );
                                  },
                                  errorBuilder: (_, _, _) =>
                                      _photoPlaceholder(colorScheme),
                                )
                              : _photoPlaceholder(colorScheme),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              pin.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _RatingLine(pin: pin),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 38,
                    child: PressFeedback(
                      child: FilledButton(
                        onPressed: () {
                          HapticsService.tap();
                          onViewDetails();
                        },
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(AppLocalizations.of(context)!.viewDetails),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        CustomPaint(
          size: const Size(18, _kPopupArrow),
          painter: _ArrowPainter(color: colorScheme.surface),
        ),
        SizedBox(height: _kPopupGap + pinHeight),
      ],
    );

    if (reduceMotion) return card;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: const Cubic(0.23, 1, 0.32, 1),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.9 + 0.1 * t,
          // The arrow tip — right above the pin's head.
          alignment: Alignment(
            0,
            1 - 2 * (_kPopupGap + pinHeight) / _popupMarkerHeight(pinHeight),
          ),
          child: child,
        ),
      ),
      child: card,
    );
  }

  static Widget _photoPlaceholder(ColorScheme colorScheme) => ColoredBox(
    color: colorScheme.surfaceContainerHigh,
    child: Icon(Icons.restaurant_outlined, color: colorScheme.onSurfaceVariant),
  );
}

class _RatingLine extends StatelessWidget {
  final VenueMapPin pin;

  const _RatingLine({required this.pin});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    if (pin.ratingCount == 0) {
      return Text(
        AppLocalizations.of(context)!.noReviewsYet,
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      );
    }
    return Row(
      children: [
        const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB800)),
        const SizedBox(width: 3),
        Text(
          pin.ratingAvg.toStringAsFixed(1),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '(${pin.ratingCount})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final Color color;

  const _ArrowPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
}

/// The diner's own position — the familiar blue dot with a soft halo.
class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF0A84FF);
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: blue.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: blue,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LoadingPill extends StatelessWidget {
  const _LoadingPill();

  @override
  Widget build(BuildContext context) {
    return GlassBlurPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              AppLocalizations.of(context)!.findingPlaces,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
