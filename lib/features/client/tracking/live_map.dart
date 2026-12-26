import '../../../core/geo/ride.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../core/format.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../address/pins.dart';
import 'calm_camera.dart';

/// The city below the order. The vehicle appears once the food is on it and
/// not a moment earlier; before that the customer only sees both ends.
class LiveMap extends StatefulWidget {
  const LiveMap({super.key, required this.order, required this.covered});

  final Order order;

  /// Height of the panel over the lower part of the map.
  final double covered;

  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> with SingleTickerProviderStateMixin {
  late final _camera = CalmCamera(
    vsync: this,
    points: _points,
    padding: () => EdgeInsets.fromLTRB(
      56,
      MediaQuery.paddingOf(context).top + 84,
      56,
      widget.covered + 40,
    ),
    still: () => MediaQuery.disableAnimationsOf(context),
  );
  OrderPhase? _phase;
  List<LatLng>? _way;

  Order get _order => widget.order;
  GryffStore get _store => GryffScope.read(context);

  Ride? get _ride =>
      _order.phase == OrderPhase.onTheWay ? _store.rideOf(_order) : null;

  LatLng get _shop => _store.restaurant(_order.restaurantId).position;

  /// On foot to the restaurant, for orders the customer collects.
  List<LatLng> get _walk => _way ??= _store.geo
      .route(_order.place.position, _shop, car: false)
      .points;

  List<LatLng> _points() {
    final home = _order.place.position;
    final ride = _ride;
    if (ride != null) return ride.pathLeft(_store.now());
    if (_order.phase == OrderPhase.arrived) return [home];
    if (_order.pickup) return _walk;
    return [_shop, home];
  }

  @override
  void didUpdateWidget(LiveMap old) {
    super.didUpdateWidget(old);
    // A new step of the order is worth a look at once.
    if (_phase != null && _phase != _order.phase) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _camera.frame();
      });
    }
    _phase = _order.phase;
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _phase ??= _order.phase;
    final ride = _ride;
    final arrived = _order.phase == OrderPhase.arrived;
    final restaurant = _store.restaurant(_order.restaurantId);
    final vehicle = _store.courierOf(_order)?.vehicle;
    return Stack(
      children: [
        GryffMap(
          controller: _camera.map,
          fit: _points(),
          fitPadding: _camera.padding(),
          attributionPadding: EdgeInsets.only(bottom: widget.covered),
          onReady: _camera.start,
          onMove: (_, byHand) {
            if (byHand) _camera.release();
          },
          layers: [
            if (_order.pickup) RouteLayer(points: _walk),
            if (ride != null && vehicle != null)
              RideLayer(ride: ride, vehicleAsset: vehicle.asset),
            PinLayer(
              pins: [
                if (!arrived) restaurantPin(restaurant),
                homePin(_order.place.position),
              ],
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: widget.covered + 16,
          child: ValueListenableBuilder(
            valueListenable: _camera.following,
            builder: (context, following, _) => following
                ? const SizedBox.shrink()
                : GIconButton(
                    Icons.center_focus_strong_rounded,
                    kind: GIconButtonKind.floating,
                    label: context.tr('Follow again', 'Wieder folgen'),
                    onPressed: _camera.follow,
                  ),
          ),
        ),
      ],
    );
  }
}
