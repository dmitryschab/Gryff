import 'package:flutter/services.dart';

import '../../core/beat.dart';
import '../../core/format.dart';
import '../../core/geo/basel_geo.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import '../../ui/map/gryff_map.dart';
import 'hours_page.dart';
import 'parts/courier_page.dart';
import 'parts/road_layout.dart';
import 'parts/road_map.dart';
import 'parts/words.dart';
import 'profile/profile_page.dart';
import 'ride/done_panel.dart';
import 'ride/door_panel.dart';
import 'ride/duty_panel.dart';
import 'ride/help_sheets.dart';
import 'ride/offer_panel.dart';
import 'ride/pickup_panel.dart';
import 'ride/ride_panel.dart';

/// The one screen of a courier: a map, and below it the step of right now.
class CourierHome extends StatefulWidget {
  const CourierHome({super.key});

  @override
  State<CourierHome> createState() => _CourierHomeState();
}

class _CourierHomeState extends State<CourierHome> {
  /// The job as it was at the last look, to notice when it goes away.
  Order? _job;
  CourierState _state = CourierState.none;

  /// This person ended it with a button, so no explanation is needed.
  bool _byMe = false;

  /// Just delivered. Holds no data of the customer.
  DoneJob? _done;
  String? _bringBackTo;
  _Notice? _notice;

  (String, RoutePath)? _route;
  (String, RoutePath)? _approach;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = GryffScope.of(context);
    final me = store.me;
    final job = store.jobOf(me);
    final gone = _job;
    if (job != null && job.id != gone?.id) {
      _done = null;
      _notice = null;
      if (job.courierState == CourierState.offered && store.role == AppRole.courier) HapticFeedback.heavyImpact();
    }
    if (gone != null && job?.id != gone.id && !_byMe) {
      if (_state == CourierState.offered) {
        _notice = gone.declinedBy.contains(me.id) ? _Notice.ranOut : _Notice.withdrawn;
      } else if (gone.courierState != CourierState.delivered) {
        _notice = _Notice.withdrawn;
      }
    }
    // Help for a delivery that somebody else has ended or picked up makes no sense any more.
    final pickedUp = job?.courierState == CourierState.toCustomer && _state != CourierState.toCustomer;
    if (gone != null && _state != CourierState.offered && (job?.id != gone.id || pickedUp)) closePages(context);
    _byMe = false;
    _job = job;
    _state = job?.courierState ?? CourierState.none;
  }

  /// The way of the food, computed once per order.
  RoutePath _routeOf(GryffStore store, Order order, Courier me) {
    if (_route?.$1 != order.id) {
      final from = store.restaurant(order.restaurantId).position;
      _route = (order.id, store.geo.route(from, order.place.position, car: me.vehicle.isCar));
    }
    return _route!.$2;
  }

  RoutePath _approachOf(GryffStore store, Order order, Courier me) {
    if (_approach?.$1 != order.id) {
      final to = store.restaurant(order.restaurantId).position;
      _approach = (order.id, store.geo.route(me.position, to, car: me.vehicle.isCar));
    }
    return _approach!.$2;
  }

  void _end(void Function() change) {
    _byMe = true;
    change();
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final me = store.me;
    final order = _job;
    final sharing = order != null && _state != CourierState.offered;
    return Scaffold(
      body: Stack(
        children: [
          RoadLayout(
            // While riding the map is what counts.
            minMap: me.ride == null ? 150 : 270,
            map: _map(store, me, order),
            top: sharing
                ? _rideTop(store, me, order)
                : order == null
                ? _HomeTop(courier: me)
                : null,
            panel: RoadPanel(
              child: KeyedSubtree(
                key: ValueKey((order?.id, _state, _done != null)),
                child: _panel(store, me, order),
              ),
            ),
          ),
          if (_done != null) const Positioned.fill(child: RaeppliBurst()),
        ],
      ),
    );
  }

  Widget _map(GryffStore store, Courier me, Order? order) {
    if (order == null) {
      return RoadMap(courier: me, zoom: 15.4, dimmed: !me.online, alive: me.online && _done == null);
    }
    final restaurant = store.restaurant(order.restaurantId);
    switch (_state) {
      case CourierState.offered:
        final way = withoutEnd(_routeOf(store, order, me).points);
        final approach = _approachOf(store, order, me).points;
        return RoadMap(
          courier: me,
          zoom: 15,
          topInset: 44,
          fit: [...approach, ...way],
          layers: [
            RouteLayer(points: approach, dark: true, faded: true),
            RouteLayer(points: way, dark: true),
            PinLayer(pins: [areaPin(way.last), restaurantPin(restaurant)]),
          ],
        );
      case CourierState.toRestaurant || CourierState.atRestaurant:
        return _follow(me, restaurantPin(restaurant));
      default:
        return _follow(me, doorPin(order.place.position));
    }
  }

  Widget _follow(Courier me, MapPin target) => RoadMap(
    courier: me,
    zoom: 16.4,
    // The banner with the turn and the sign below it.
    topInset: me.ride == null ? 72 : 60 + MediaQuery.textScalerOf(context).scale(100),
    // Arrived: the own vehicle stands there, one mark is enough.
    target: me.ride == null ? null : target,
  );

  Widget _rideTop(GryffStore store, Courier me, Order order) {
    final ride = me.ride;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ride != null) ...[
          TurnBanner(
            ride: ride,
            target: _state == CourierState.toRestaurant
                ? store.restaurant(order.restaurantId).name
                : doorOf(order.place),
          ),
          const SizedBox(height: GSpace.s),
        ],
        const SharedSign(),
      ],
    );
  }

  Widget _panel(GryffStore store, Courier me, Order? order) {
    if (order == null) {
      final done = _done;
      if (done != null) {
        return DonePanel(
          courier: me,
          job: done,
          bringBackTo: _bringBackTo,
          onClose: () => setState(() => _done = null),
        );
      }
      return DutyPanel(
        courier: me,
        notice: _notice?.text(context),
        onDuty: (on) {
          _notice = null;
          store.setOnline(me, on);
        },
      );
    }
    void problem() => showProblemSheet(context, order, onGiveBack: () => _end(() => store.giveBack(order)));
    final restaurant = store.restaurant(order.restaurantId);
    return switch (_state) {
      CourierState.offered => OfferPanel(
        order: order,
        courier: me,
        onAccept: () => store.acceptOffer(order),
        onDecline: () => _end(() => store.declineOffer(order)),
      ),
      CourierState.toRestaurant => RidePanel(
        ride: me.ride,
        target: restaurant.name,
        address: restaurant.address.split(',').first,
        onHere: () => store.arriveAtRestaurant(order),
        onProblem: problem,
      ),
      CourierState.atRestaurant => PickupPanel(
        order: order,
        onPickedUp: () => store.confirmPickup(order),
        onProblem: problem,
      ),
      CourierState.toCustomer => RidePanel(
        ride: me.ride,
        target: doorOf(order.place),
        address: [townOf(order.place), if (order.place.hint.isNotEmpty) hintOf(context, order.place)].join(', '),
        note: order.courierNote,
        onHere: () => store.arriveAtCustomer(order),
        onProblem: problem,
      ),
      _ => DoorPanel(
        order: order,
        onCall: () => showCallSheet(context, order.customer, hidden: true),
        onProblem: problem,
        onDelivered: () => _end(() {
          store.confirmDelivered(order);
          setState(() {
            _done = me.done.last;
            _bringBackTo = order.alcoholKept ? restaurant.name : null;
          });
        }),
      ),
    };
  }
}

enum _Notice {
  ranOut,
  withdrawn;

  String text(BuildContext context) => switch (this) {
    ranOut => context.tr(
      'The time for that one ran out. No problem, another one will come.',
      'Die Zeit für diese Anfrage ist abgelaufen. Kein Problem, es kommt wieder eine.',
    ),
    withdrawn => context.tr(
      'That delivery is no longer needed from you.',
      'Diese Lieferung brauchst du nicht mehr zu machen.',
    ),
  };
}

/// Hours today and the way to the profile, over the map.
class _HomeTop extends StatelessWidget {
  const _HomeTop({required this.courier});

  final Courier courier;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Beat(
              builder: (context, now) {
                final hours = hoursLabel(context, courier.workedAt(now));
                final text = context.tr('$hours today', 'Heute $hours');
                return GTap(
                  onTap: () => open(const HoursPage()),
                  label: context.tr('$text, hours and tips', '$text, Stunden und Trinkgeld'),
                  shrink: true,
                  focusRadius: BorderRadius.circular(GRadius.round),
                  builder: (context, pressed) => Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: pressedShade(p.surface, pressed),
                      borderRadius: BorderRadius.circular(GRadius.round),
                      boxShadow: GShadow.float,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 22, color: p.secondary),
                        const SizedBox(width: GSpace.s),
                        Flexible(child: Text(text, style: GText.number)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: GSpace.s),
        GTap(
          onTap: () => open(const ProfilePage()),
          label: context.tr('Profile of ${courier.name}', 'Profil von ${courier.name}'),
          shrink: true,
          focusRadius: BorderRadius.circular(GRadius.round),
          builder: (context, _) => Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle, boxShadow: GShadow.float),
            child: PersonBadge(courier.name, color: courier.color),
          ),
        ),
      ],
    );
  }
}
