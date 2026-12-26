import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart' show Distance;

import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import 'marks.dart';
import 'road_layout.dart';

/// The courier's map. One camera that glides to whatever matters right now:
/// the own vehicle, the whole route of an offer, or the door.
class RoadMap extends StatefulWidget {
  const RoadMap({
    super.key,
    required this.courier,
    required this.zoom,
    this.fit,
    this.layers = const [],
    this.target,
    this.dimmed = false,
    this.alive = false,
    this.topInset = 72,
  });

  final Courier courier;

  /// Used while following the vehicle.
  final double zoom;

  /// Show all these points instead of following.
  final List<LatLng>? fit;

  /// Between the streets and the vehicle.
  final List<Widget> layers;

  /// Where the ride ends. Lies on the line of the way, below the vehicle.
  final MapPin? target;

  /// Off duty: the map rests.
  final bool dimmed;

  /// A slow ring around the waiting vehicle.
  final bool alive;

  /// Height of what lies over the map at the top, left free when fitting.
  final double topInset;

  @override
  State<RoadMap> createState() => _RoadMapState();
}

class _RoadMapState extends State<RoadMap> with TickerProviderStateMixin {
  static const _backAfter = Duration(seconds: 8);

  final _map = MapController();
  late final Ticker _ticker = createTicker(_glide);
  Duration _last = Duration.zero;
  bool _ready = false;

  /// When a finger moved the map. The camera comes back by itself.
  DateTime? _touched;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void didUpdateWidget(RoadMap old) {
    super.didUpdateWidget(old);
    if ((old.fit == null) != (widget.fit == null)) _touched = null;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _map.dispose();
    super.dispose();
  }

  void _glide(Duration time) {
    final seconds = (time - _last).inMicroseconds / 1e6;
    _last = time;
    if (!_ready) return;
    final now = DateTime.now();
    if (_touched != null) {
      if (now.difference(_touched!) < _backAfter) return;
      setState(() => _touched = null);
    }
    final camera = _map.camera;
    final still = MediaQuery.disableAnimationsOf(context);
    final clock = GryffScope.read(context).now();
    // With "reduce motion" the vehicle moves once a second, and the camera with it.
    var target = widget.courier.positionAt(
      still ? clock.subtract(Duration(milliseconds: clock.millisecond)) : clock,
    );
    var zoom = widget.zoom;
    final fit = widget.fit;
    final covered = RoadLayout.covered(context);
    // On a tablet the banner lies above the panel, not above the vehicle.
    final top = RoadLayout.isWide(context) ? 0.0 : widget.topInset;
    if (fit == null) {
      // The middle of what is left free around the banner and the panel.
      final shift = Offset(covered.left / 2, (top - covered.bottom) / 2);
      target = camera.unprojectAtZoom(camera.projectAtZoom(target, zoom) - shift, zoom);
    } else {
      final view = CameraFit.coordinates(
        coordinates: fit,
        padding: covered + EdgeInsets.fromLTRB(48, math.max(top, 48), 48, 36),
        maxZoom: 16.5,
      ).fit(camera);
      target = view.center;
      zoom = view.zoom;
    }
    final share = still ? 1.0 : 1 - math.exp(-seconds.clamp(0, 0.2) * 6);
    final lat = target.latitude - camera.center.latitude, lng = target.longitude - camera.center.longitude;
    final dz = zoom - camera.zoom;
    if (lat.abs() < 1e-7 && lng.abs() < 1e-7 && dz.abs() < 0.001) return;
    _map.move(
      LatLng(camera.center.latitude + lat * share, camera.center.longitude + lng * share),
      camera.zoom + dz * share,
    );
  }

  @override
  Widget build(BuildContext context) {
    final courier = widget.courier;
    final ride = courier.ride;
    final covered = RoadLayout.covered(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        GryffMap(
          controller: _map,
          dark: true,
          center: courier.positionAt(GryffScope.read(context).now()),
          zoom: widget.zoom,
          onReady: () => _ready = true,
          onMove: (_, byHand) {
            if (!byHand) return;
            final first = _touched == null;
            _touched = DateTime.now();
            if (first) setState(() {});
          },
          attributionPadding: covered,
          layers: [
            ...widget.layers,
            if (ride != null) ...[
              RideLayer(ride: ride, vehicleAsset: courier.vehicle.asset, dark: true, vehicleSize: 64),
              // The line would run across the plate, so pin and vehicle come again on top.
              if (widget.target case final pin?) ...[
                PinLayer(pins: [pin]),
                RideLayer(
                  ride: ride,
                  vehicleAsset: courier.vehicle.asset,
                  dark: true,
                  vehicleSize: 64,
                  showPath: false,
                ),
              ],
            ] else
              PinLayer(
                pins: [
                  MapPin(
                    point: courier.position,
                    size: const Size.square(180),
                    alignment: Alignment.center,
                    child: _Standing(courier: courier, alive: widget.alive),
                  ),
                ],
              ),
          ],
        ),
        IgnorePointer(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            color: GColors.night.withValues(alpha: widget.dimmed ? 0.62 : 0),
          ),
        ),
        if (_touched != null)
          Positioned(
            right: GSpace.l,
            bottom: covered.bottom + GSpace.l,
            child: RoundButton(
              Icons.my_location_rounded,
              label: context.tr('Back to my position', 'Zurück zu meiner Position'),
              onPressed: () => setState(() => _touched = null),
            ),
          ),
      ],
    );
  }
}

/// 64 px round, for gloves and one thumb.
class RoundButton extends StatelessWidget {
  const RoundButton(this.icon, {super.key, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GTap(
      onTap: onPressed,
      label: label,
      shrink: true,
      focusRadius: BorderRadius.circular(GRadius.round),
      builder: (context, pressed) => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: pressedShade(p.surface, pressed),
          shape: BoxShape.circle,
          boxShadow: GShadow.float,
        ),
        child: Icon(icon, size: 30, color: p.text),
      ),
    );
  }
}

/// The vehicle while it stands still, with a slow ring while it waits.
class _Standing extends StatefulWidget {
  const _Standing({required this.courier, required this.alive});

  final Courier courier;
  final bool alive;

  @override
  State<_Standing> createState() => _StandingState();
}

class _StandingState extends State<_Standing> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  void _run() {
    final alive = widget.alive && !MediaQuery.disableAnimationsOf(context);
    if (alive && !_breath.isAnimating) _breath.repeat();
    if (!alive) {
      _breath
        ..stop()
        ..value = 0.45;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(_Standing old) {
    super.didUpdateWidget(old);
    _run();
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        if (widget.alive)
          AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              final t = Curves.easeOut.transform(_breath.value);
              return Container(
                width: 72 + 108 * t,
                height: 72 + 108 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: GColors.cobaltBright.withValues(alpha: 0.28 * (1 - t)),
                  border: Border.all(color: GColors.cobaltBright.withValues(alpha: 0.7 * (1 - t)), width: 2),
                ),
              );
            },
          ),
        VehicleSprite(widget.courier.vehicle, size: 64),
      ],
    );
  }
}

/// Where the food waits.
MapPin restaurantPin(Restaurant r, {double size = 60}) =>
    _pin(r.position, size, RestaurantMark(r, size: size));

/// The door of the customer. Only shown to a courier who has the job.
MapPin doorPin(LatLng point, {double size = 56}) => _pin(point, size, _Disc(Icons.home_rounded, size: size));

MapPin _pin(LatLng point, double size, Widget child) =>
    MapPin(point: point, size: Size.square(size), alignment: Alignment.center, child: child);

class _Disc extends StatelessWidget {
  const _Disc(this.icon, {required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(color: GColors.paper, shape: BoxShape.circle, boxShadow: GShadow.float),
    child: Icon(icon, size: size * 0.54, color: GColors.ink),
  );
}

/// Before the job is accepted: roughly there, without the house.
MapPin areaPin(LatLng point) => MapPin(
  point: point,
  size: const Size.square(88),
  alignment: Alignment.center,
  child: DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: GColors.paper.withValues(alpha: 0.16),
      border: Border.all(color: GColors.paper, width: 2.5),
    ),
  ),
);

/// The route without its last metres, so that it does not point at a house.
List<LatLng> withoutEnd(List<LatLng> points, {double cut = 130}) {
  const distance = Distance();
  var left = cut;
  for (var i = points.length - 1; i > 0; i--) {
    final step = distance(points[i - 1], points[i]);
    if (step > left) {
      final f = 1 - left / step;
      final a = points[i - 1], b = points[i];
      return [
        ...points.take(i),
        LatLng(a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f),
      ];
    }
    left -= step;
  }
  return points.take(1).toList();
}
