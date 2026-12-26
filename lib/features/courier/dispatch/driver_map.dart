import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../parts/marks.dart';
import '../parts/road_map.dart';

/// All drivers of one company who are on duty, live. Nobody else.
class DriverMap extends StatefulWidget {
  const DriverMap({
    super.key,
    required this.company,
    required this.focus,
    required this.onFocus,
    required this.interactive,
  });

  final Partner company;

  /// The driver the camera stays with, `null` for a free view.
  final String? focus;
  final ValueChanged<String?> onFocus;
  final bool interactive;

  @override
  State<DriverMap> createState() => _DriverMapState();
}

class _DriverMapState extends State<DriverMap> {
  final _map = MapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final now = store.now();
    final drivers = store.driversOf(widget.company.id).where((d) => d.online).toList();
    return Stack(
      fit: StackFit.expand,
      children: [
        GryffMap(
          controller: _map,
          dark: true,
          interactive: widget.interactive,
          fit: [
            for (final d in drivers) ...[d.positionAt(now), if (d.ride != null) d.ride!.route.points.last],
          ],
          fitPadding: const EdgeInsets.fromLTRB(52, 92, 52, 56),
          onMove: (_, byHand) {
            if (byHand && widget.focus != null) widget.onFocus(null);
          },
          layers: [
            _LiveDrivers(
              drivers: drivers,
              focus: widget.focus,
              map: _map,
              targets: [
                for (final order in store.jobsFor(widget.company.id))
                  if (order.courierState == CourierState.toCustomer ||
                      order.courierState == CourierState.atCustomer)
                    doorPin(order.place.position, size: 36)
                  else
                    restaurantPin(store.restaurant(order.restaurantId), size: 40),
              ],
            ),
          ],
        ),
        Positioned(
          top: GSpace.m,
          left: GSpace.m,
          child: MapPill(
            context.tr('${drivers.length} on duty', '${drivers.length} im Dienst'),
            icon: Icons.group_rounded,
          ),
        ),
      ],
    );
  }
}

/// Moves the drivers and the camera, without building the whole map again.
class _LiveDrivers extends StatefulWidget {
  const _LiveDrivers({required this.drivers, required this.focus, required this.map, required this.targets});

  final List<Courier> drivers;
  final String? focus;
  final MapController map;

  /// Where they are going.
  final List<MapPin> targets;

  @override
  State<_LiveDrivers> createState() => _LiveDriversState();
}

class _LiveDriversState extends State<_LiveDrivers> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _step());

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _step() {
    final focused = widget.drivers.where((d) => d.id == widget.focus).firstOrNull;
    if (focused != null) {
      final camera = widget.map.camera;
      final from = camera.center, to = focused.positionAt(GryffScope.read(context).now());
      final lat = to.latitude - from.latitude, lng = to.longitude - from.longitude;
      final share = MediaQuery.disableAnimationsOf(context) ? 1.0 : 0.12;
      if (lat.abs() + lng.abs() > 1e-6) {
        widget.map.move(
          LatLng(from.latitude + lat * share, from.longitude + lng * share),
          math.max(camera.zoom, 15),
        );
      }
    }
    if (widget.drivers.any((d) => d.ride != null)) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final now = GryffScope.read(context).now();
    return Stack(
      children: [
        for (final d in widget.drivers)
          if (d.ride != null)
            RouteLayer(points: d.ride!.pathLeft(now), dark: true, faded: d.id != widget.focus),
        PinLayer(
          pins: [
            ...widget.targets,
            for (final d in widget.drivers)
              MapPin(
                point: d.positionAt(now),
                size: const Size(120, 88),
                alignment: Alignment.center,
                child: _Driver(driver: d, heading: d.ride?.headingAt(now) ?? 0),
              ),
          ],
        ),
      ],
    );
  }
}

/// The vehicle with a name that stays upright.
class _Driver extends StatelessWidget {
  const _Driver({required this.driver, required this.heading});

  final Courier driver;
  final double heading;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Transform.rotate(angle: heading * math.pi / 180, child: VehicleSprite(driver.vehicle, size: 44)),
      Positioned(
        bottom: 0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: driver.free ? GColors.paper : GColors.cobalt,
            borderRadius: BorderRadius.circular(GRadius.round),
          ),
          child: Text(
            driver.name,
            textScaler: TextScaler.noScaling,
            style: GText.label.copyWith(color: driver.free ? GColors.ink : GColors.paper),
          ),
        ),
      ),
    ],
  );
}
