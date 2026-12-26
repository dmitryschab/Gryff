import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/format.dart';
import '../../core/geo/basel_geo.dart';
import '../../core/geo/ride.dart';
import '../kit.dart';

export 'package:flutter_map/flutter_map.dart' show CameraFit, LatLngBounds, MapController;
export 'package:latlong2/latlong.dart' show LatLng;

/// Our own tiles, see tool/map/.
const _firstZoom = 12, _lastZoom = 16;

// The land colours of the tiles, so that a missing one does not stand out.
const _landLight = Color(0xFFF4F5F7);
const _landDark = GColors.night;

/// The map of Basel, drawn from files in the app. It never needs a network.
///
/// The first view shows the points of [fit], or else looks at [center]. Later
/// changes of the two do not move the map; use [controller] or a new key.
class GryffMap extends StatelessWidget {
  const GryffMap({
    super.key,
    this.controller,
    this.dark = false,
    this.center,
    this.zoom = 14.5,
    this.fit,
    this.fitPadding = const EdgeInsets.all(48),
    this.interactive = true,
    this.layers = const [],
    this.onTap,
    this.onMove,
    this.onReady,
    this.attributionPadding = EdgeInsets.zero,
  });

  final MapController? controller;
  final bool dark;
  final LatLng? center;

  /// 12 to 18.
  final double zoom;

  /// The first view shows all these points.
  final List<LatLng>? fit;
  final EdgeInsets fitPadding;
  final bool interactive;

  /// [RouteLayer], [RideLayer] and [PinLayer], the first one at the bottom.
  final List<Widget> layers;
  final ValueChanged<LatLng>? onTap;

  /// Every camera move, with the new centre and whether a finger did it.
  final void Function(LatLng center, bool byHand)? onMove;
  final VoidCallback? onReady;

  /// Space for whatever lies over the bottom of the map.
  final EdgeInsets attributionPadding;

  @override
  Widget build(BuildContext context) => _Map(this);
}

class _Map extends StatefulWidget {
  const _Map(this.map);

  final GryffMap map;

  @override
  State<_Map> createState() => _MapState();
}

class _MapState extends State<_Map> {
  late final _constraint = _StayInBasel(widget.map.fitPadding);
  late final _tiles = _Tiles();

  /// After a swipe the map drifts on by itself, without a finger on it.
  bool _drifts = false;

  // The options are compared on every build, so the callbacks stay the same.
  void _heard(MapEvent event) => _drifts = event is MapEventFlingAnimation;
  void _tapped(TapPosition _, LatLng point) => widget.map.onTap?.call(point);
  void _moved(MapCamera camera, bool byHand) =>
      widget.map.onMove?.call(camera.center, byHand && !_drifts);
  void _ready() => widget.map.onReady?.call();

  @override
  Widget build(BuildContext context) {
    final map = widget.map;
    final fit = map.fit;
    return FlutterMap(
      mapController: map.controller,
      options: MapOptions(
        initialCenter: map.center ?? BaselGeo.center,
        initialZoom: map.zoom,
        initialCameraFit: fit == null || fit.isEmpty
            ? null
            : CameraFit.bounds(
                bounds: _roomy(fit),
                padding: map.fitPadding,
                maxZoom: 16.5,
              ),
        cameraConstraint: _constraint,
        minZoom: _firstZoom.toDouble(),
        maxZoom: 18,
        backgroundColor: map.dark ? _landDark : _landLight,
        backgroundGridOptions: null,
        interactionOptions: InteractionOptions(
          flags: map.interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
          cursorKeyboardRotationOptions: _noRotation,
          keyboardOptions: const KeyboardOptions.disabled(),
        ),
        onTap: _tapped,
        onMapEvent: _heard,
        onPositionChanged: _moved,
        onMapReady: _ready,
      ),
      children: [
        TileLayer(
          key: ValueKey(map.dark),
          urlTemplate:
              'assets/map/${map.dark ? 'dark' : 'light'}/{z}_{x}_{y}.webp',
          tileProvider: _tiles,
          minNativeZoom: _firstZoom,
          maxNativeZoom: _lastZoom,
          // Tiles come from the phone itself and are large in memory.
          panBuffer: 0,
          keepBuffer: 1,
          errorTileCallback: (_, _, _) {},
        ),
        ...map.layers,
        _Credit(dark: map.dark, padding: map.attributionPadding),
      ],
    );
  }

  static final _noRotation = CursorKeyboardRotationOptions.disabled();

  /// The box around the points, never smaller than a street corner.
  static LatLngBounds _roomy(List<LatLng> points) {
    final box = LatLngBounds.fromPoints(points);
    const lat = 0.0007, lng = 0.001;
    final c = box.simpleCenter;
    return box
      ..extend(LatLng(c.latitude - lat, c.longitude - lng))
      ..extend(LatLng(c.latitude + lat, c.longitude + lng));
  }
}

/// Reads tiles from the app and leaves the land outside of Basel empty.
class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _drawn(coordinates)
      ? ExactAssetImage(getTileUrl(coordinates, options))
      : MemoryImage(TileProvider.transparentImage);

  /// The same area as in tool/map/render.mjs.
  static bool _drawn(TileCoordinates c) {
    final n = 1 << c.z;
    final pad = c.z <= 13 ? 2 : 1;
    int x(double lng) => ((lng + 180) / 360 * n).floor();
    int y(double lat) {
      final s = math.sin(lat * math.pi / 180);
      return ((0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * n).floor();
    }

    final b = BaselGeo.bounds;
    return c.x >= x(b.west) - pad &&
        c.x <= x(b.east) + pad &&
        c.y >= y(b.north) - pad &&
        c.y <= y(b.south) + pad;
  }
}

/// Keeps the visible part of the map on the drawn tiles.
class _StayInBasel extends CameraConstraint {
  _StayInBasel(this.covered);

  /// What screens put over the map does not count as visible.
  final EdgeInsets covered;

  /// At any zoom the tiles reach at least this far around the box.
  static const _margin = 180.0;

  final _last = _Accepted();

  @override
  MapCamera? constrain(MapCamera camera) {
    // The map must keep a camera that it already has, also after its size
    // has changed, and the first one comes before there is a size.
    if (_last.center == null ||
        !camera.nonRotatedSize.isFinite ||
        camera.center == _last.center && camera.zoom == _last.zoom) {
      return _accept(camera);
    }
    final b = BaselGeo.bounds;
    final nw = camera.projectAtZoom(b.northWest);
    final se = camera.projectAtZoom(b.southEast);
    final half = camera.size / 2;
    final at = camera.projectAtZoom(camera.center);
    final x = _keep(
      at.dx,
      nw.dx - _margin - covered.left + half.width,
      se.dx + _margin + covered.right - half.width,
    );
    final y = _keep(
      at.dy,
      nw.dy - _margin - covered.top + half.height,
      se.dy + _margin + covered.bottom - half.height,
    );
    if (x == at.dx && y == at.dy) return _accept(camera);
    return _accept(
      camera.withPosition(center: camera.unprojectAtZoom(Offset(x, y))),
    );
  }

  /// Where the box is smaller than the screen, it sits in the middle.
  static double _keep(double v, double low, double high) =>
      low > high ? (low + high) / 2 : v.clamp(low, high);

  MapCamera _accept(MapCamera camera) {
    _last
      ..center = camera.center
      ..zoom = camera.zoom;
    return camera;
  }
}

class _Accepted {
  LatLng? center;
  double? zoom;
}

/// The small credit in the corner. A tap tells who made the map.
class _Credit extends StatelessWidget {
  const _Credit({required this.dark, required this.padding});

  final bool dark;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showGSheet<void>(
              context,
              title: context.tr('About this map', 'Über diese Karte'),
              builder: _sheet,
            ),
            child: Padding(
              // A larger target than the few letters.
              padding: const EdgeInsets.fromLTRB(6, 18, 14, 4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: (dark ? _landDark : _landLight).withValues(alpha: 0.8),
                  borderRadius: GRadius.tagAll,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    '© OpenStreetMap',
                    textScaler: TextScaler.noScaling,
                    style: GText.label.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      decoration: TextDecoration.none,
                      color: dark ? GColors.nightText : GColors.slate,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _sheet(BuildContext context) {
    Widget row(String name, String text) => Padding(
      padding: const EdgeInsets.only(bottom: GSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: GText.bodyStrong),
          Text(text, style: GText.small.secondary(context)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(
          '© OpenStreetMap contributors',
          context.tr(
            'Streets, addresses and everything drawn on the map. Open Database License, openstreetmap.org/copyright',
            'Strassen, Adressen und alles, was auf der Karte zu sehen ist. Open Database License, openstreetmap.org/copyright',
          ),
        ),
        row(
          '© OpenMapTiles',
          context.tr(
            'The way the map data is arranged, openmaptiles.org',
            'Die Aufbereitung der Kartendaten, openmaptiles.org',
          ),
        ),
        row(
          'OpenFreeMap',
          context.tr(
            'The free tiles that our map is drawn from, openfreemap.org',
            'Die freien Kacheln, aus denen unsere Karte gezeichnet ist, openfreemap.org',
          ),
        ),
        row(
          'Geodaten Kanton Basel-Stadt',
          context.tr(
            'The car-free inner city, CC BY 4.0, data.bs.ch. We simplified its outline.',
            'Die autofreie Innenstadt, CC BY 4.0, data.bs.ch. Den Umriss haben wir vereinfacht.',
          ),
        ),
      ],
    );
  }
}

/// A route as a cobalt line with a casing.
class RouteLayer extends StatelessWidget {
  const RouteLayer({
    super.key,
    required this.points,
    this.dark = false,
    this.faded = false,
  });

  final List<LatLng> points;
  final bool dark;

  /// For a way that is not the one that counts right now.
  final bool faded;

  @override
  Widget build(BuildContext context) => MobileLayerTransformer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _LinePainter(MapCamera.of(context), points, dark, faded),
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.camera, this.points, this.dark, this.faded);

  final MapCamera camera;
  final List<LatLng> points;
  final bool dark, faded;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()
      ..addPolygon([for (final p in points) camera.getOffsetFromOrigin(p)], false);
    final palette = dark ? GPalette.dark : GPalette.light;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        path,
        pen
          ..strokeWidth = 11
          ..color = palette.background,
      )
      ..drawPath(
        path,
        pen
          ..strokeWidth = 6
          ..color = faded ? palette.accentPale : palette.accent,
      );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.camera != camera ||
      !identical(old.points, points) ||
      old.dark != dark ||
      old.faded != faded;
}

/// The vehicle of a running [ride], gliding along its route, with the way
/// that is left. It moves by itself; nobody has to rebuild it.
class RideLayer extends StatefulWidget {
  const RideLayer({
    super.key,
    required this.ride,
    required this.vehicleAsset,
    this.dark = false,
    this.vehicleSize = 56,
    this.showPath = true,
  });

  final Ride ride;

  /// A picture from above with the nose up, `assets/sprites/bike.webp`.
  final String vehicleAsset;
  final bool dark;

  /// The long side of the vehicle in logical pixels.
  final double vehicleSize;
  final bool showPath;

  @override
  State<RideLayer> createState() => _RideLayerState();
}

class _RideLayerState extends State<RideLayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(RideLayer old) {
    super.didUpdateWidget(old);
    _now = DateTime.now();
    _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _start() {
    if (!_ticker.isActive && !widget.ride.isDoneAt(_now)) _ticker.start();
  }

  void _tick(Duration _) {
    final now = DateTime.now();
    final done = widget.ride.isDoneAt(now);
    // With "reduce motion" the vehicle moves on with every new second.
    if (!done && MediaQuery.disableAnimationsOf(context) && now.second == _now.second) return;
    if (done) _ticker.stop();
    setState(() => _now = now);
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final ride = widget.ride, size = widget.vehicleSize;
    return MobileLayerTransformer(
      child: Stack(
        children: [
          if (widget.showPath)
            Positioned.fill(
              child: CustomPaint(
                painter: _LinePainter(camera, ride.pathLeft(_now), widget.dark, false),
              ),
            ),
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: camera.getOffsetFromOrigin(ride.positionAt(_now)),
              width: size,
              height: size,
            ),
            child: Transform.rotate(
              angle: ride.headingAt(_now) * math.pi / 180,
              child: Image.asset(
                widget.vehicleAsset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) =>
                    CustomPaint(painter: _ArrowPainter(widget.dark)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stands in for a vehicle without a picture. Points up.
class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide, c = size.center(Offset.zero);
    Offset at(double x, double y) => c + Offset(x * s, y * s);
    final path = Path()
      ..addPolygon([at(0, -0.36), at(0.26, 0.3), at(0, 0.17), at(-0.26, 0.3)], true);
    final palette = dark ? GPalette.dark : GPalette.light;
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = s * 0.12
          ..color = palette.background,
      )
      ..drawPath(path, Paint()..color = palette.accent);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.dark != dark;
}

/// Pins that stay upright when the map is turned.
class PinLayer extends StatelessWidget {
  const PinLayer({super.key, required this.pins});

  /// The last one lies on top.
  final List<MapPin> pins;

  @override
  Widget build(BuildContext context) => MarkerLayer(
    rotate: true,
    markers: [
      for (final pin in pins)
        Marker(
          point: pin.point,
          width: pin.size.width,
          height: pin.size.height,
          alignment: pin.alignment,
          child: pin.child,
        ),
    ],
  );
}

class MapPin {
  const MapPin({
    required this.point,
    required this.child,
    this.size = const Size(48, 56),
    this.alignment = Alignment.topCenter,
  });

  final LatLng point;
  final Widget child;
  final Size size;

  /// Where the pin lies as seen from [point]: `topCenter` stands on it.
  final Alignment alignment;
}
