import '../../../core/geo/basel_geo.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../widgets/pins.dart';

/// Restaurant, customer and the way between them. Once somebody has accepted
/// the job it also shows where they ride, until the food is delivered.
class WayMap extends StatefulWidget {
  const WayMap(
    this.order, {
    super.key,
    this.live = false,
    this.interactive = false,
    this.fitPadding,
    this.pinSize = 44,
  });

  final Order order;

  /// Shows the courier of this order. Never in the sheet "Who delivers?".
  final bool live;
  final bool interactive;
  final EdgeInsets? fitPadding;
  final double pinSize;

  @override
  State<WayMap> createState() => _WayMapState();
}

class _WayMapState extends State<WayMap> {
  RoutePath? _way;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final order = widget.order;
    final r = store.restaurant(order.restaurantId);
    final to = order.place.position;
    final way = _way ??= store.geo.route(r.position, to, car: false);
    final courier = widget.live && _shared(order) ? store.courierOf(order) : null;
    final ride = courier == null ? null : store.rideOf(order);
    final toCustomer = order.courierState == CourierState.toCustomer;
    return GryffMap(
      // A new leg of the ride deserves a new view.
      key: ValueKey((order.id, ride == null ? null : order.courierState)),
      interactive: widget.interactive,
      fit: [...way.points, ...?ride?.route.points],
      fitPadding: widget.fitPadding ?? const EdgeInsets.fromLTRB(40, 32, 40, 32),
      layers: [
        if (ride == null || !toCustomer) RouteLayer(points: way.points, faded: ride != null),
        // The way lies below the pins, the vehicle above them.
        if (ride != null) RideLayer(ride: ride, vehicleAsset: courier!.vehicle.asset, vehicleSize: 0),
        PinLayer(
          pins: [
            customerPin(to, size: widget.pinSize),
            restaurantPin(r, size: widget.pinSize),
          ],
        ),
        if (ride != null) RideLayer(ride: ride, vehicleAsset: courier!.vehicle.asset, showPath: false),
      ],
    );
  }

  static bool _shared(Order order) => const {
    CourierState.toRestaurant,
    CourierState.atRestaurant,
    CourierState.toCustomer,
    CourierState.atCustomer,
  }.contains(order.courierState);
}
