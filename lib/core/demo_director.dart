import 'dart:async';

import 'models.dart';
import 'store.dart';

/// Plays the roles the person holding the phone is not in.
///
/// Demo only: with a real backend, real people do all of this.
class DemoDirector {
  DemoDirector(this.store);

  final GryffStore store;
  final Map<String, DateTime> _seen = {};
  Timer? _timer;
  DateTime? _lastSpawn;

  void start() => _timer ??= Timer.periodic(const Duration(milliseconds: 500), (_) => step());

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void step() {
    store.tick();
    if (store.role == null) {
      // After a reset the order numbers begin again, and so does the waiting.
      _seen.clear();
      _lastSpawn = null;
    }
    if (!store.autopilot || store.role == null) return;
    for (final order in store.orders.where((o) => o.active).toList()) {
      _play(order);
    }
    if (store.role == AppRole.restaurant) _keepOrdersComing();
    if (store.role == AppRole.courier) _keepJobsComing();
  }

  bool _iAmTheRestaurant(Order o) =>
      store.role == AppRole.restaurant && o.restaurantId == store.operatorRestaurantId;

  bool get _iRide => store.role == AppRole.courier && store.dispatcherFor == null;
  bool _iAmTheCourier(Order o) => _iRide && o.courierId == store.meId;
  bool _iAmTheDispatcher(Order o) => store.role == AppRole.courier && store.dispatcherFor == o.partnerId;

  /// True once the order has been in this step for the given seconds.
  bool _waited(String key, int seconds) {
    final since = _seen.putIfAbsent(key, store.now);
    return store.now().difference(since).inSeconds >= seconds;
  }

  void _play(Order o) {
    if (!_iAmTheRestaurant(o)) {
      if (o.kitchen == KitchenState.waiting && _waited('${o.id}/accept', o.mine ? 12 : 6)) {
        store.accept(o, o.prepMinutes);
      }
      if (o.kitchen == KitchenState.cooking && o.cookedAt(store.now()) >= 1) store.markReady(o);
      if (o.kitchen != KitchenState.waiting && o.needsCourier) {
        // The key counts refusals, so every new try waits again.
        if (_waited('${o.id}/offer${o.declinedBy.length}', 4)) _offerToBest(o);
      }
      if (o.pickup && o.kitchen == KitchenState.ready && _waited('${o.id}/collect', 14)) store.handOver(o);
    }
    if (o.courierState == CourierState.offered && o.courierId == null) {
      if (!_iAmTheDispatcher(o) && _waited('${o.id}/company/${o.offeredAt}', 3)) _decideForCompany(o);
      return;
    }
    if (o.courierId == null || _iAmTheCourier(o)) return;
    switch (o.courierState) {
      case CourierState.offered:
        if (_waited('${o.id}/answer/${o.offeredAt}', 3)) store.acceptOffer(o);
      case CourierState.atRestaurant:
        if (o.kitchen == KitchenState.ready && _waited('${o.id}/pickup', 3)) store.confirmPickup(o);
      case CourierState.atCustomer:
        if (_waited('${o.id}/handover', 5)) store.confirmDelivered(o);
      default:
    }
  }

  /// The restaurant asks whoever is there first, or me if I am free.
  void _offerToBest(Order o) {
    final options = store.dispatchOptions(o).where((d) => d.hurdle == null).toList()
      ..sort((a, b) => a.eta.compareTo(b.eta));
    if (options.isEmpty) return;
    final me = store.me;
    final mine = _iRide && me.free ? options.where((d) => d.id == (me.partnerId ?? me.id)).firstOrNull : null;
    _send(o, mine ?? options.first);
  }

  void _send(Order o, DispatchOption option) =>
      option.partner == null ? store.offer(o, option.courier!) : store.request(o, option.partner!);

  /// The partner company's dispatcher sends the nearest free driver, or me.
  void _decideForCompany(Order o) {
    final drivers = store.driversFor(o, o.partnerId!).where((d) => d.hurdle == null).toList();
    if (drivers.isEmpty) return store.declineRequest(o);
    final me = _iRide ? drivers.where((d) => d.id == store.meId).firstOrNull : null;
    store.dispatch(o, (me ?? drivers.first).courier!);
  }

  /// New orders for the restaurant on screen, one at a time.
  void _keepOrdersComing() {
    final id = store.operatorRestaurantId;
    if (!_canOrderAt(store.restaurant(id))) return;
    final last = _lastSpawn ??= store.now();
    final waiting = store.ordersOf(id).where((o) => o.active && o.kitchen == KitchenState.waiting).length;
    if (waiting > 0 || store.now().difference(last).inSeconds < 50) return;
    _lastSpawn = store.now();
    store.spawnOrder(id);
  }

  /// A free courier who is online gets the next job after a few seconds.
  void _keepJobsComing() {
    final company = store.dispatcherFor;
    if (company != null) return _keepRequestsComing(company);
    final me = store.me;
    final refused = store.orders.where((o) => o.declinedBy.contains(me.id)).length;
    if (!me.free || !_waited('idle/${me.id}/${me.jobs}/$refused/${store.orders.length}', 6)) return;
    final open = store.orders.where(
      (o) =>
          o.needsCourier &&
          o.kitchen != KitchenState.waiting &&
          store.dispatchOptions(o).any((d) => d.hurdle == null && d.id == (me.partnerId ?? me.id)) &&
          !o.declinedBy.contains(me.id),
    );
    final Order job;
    if (open.isNotEmpty) {
      job = open.first;
    } else {
      final own = me.restaurantId;
      final from = own == null ? _nearby(me) : store.restaurant(own);
      if (from == null || !_canOrderAt(from, me.vehicle)) return;
      job = store.spawnOrder(from.id, vehicle: me.vehicle);
      store.accept(job, 6);
    }
    final asked = store.dispatchOptions(job).where((d) => d.id == (me.partnerId ?? me.id) && d.hurdle == null);
    if (asked.isNotEmpty) _send(job, asked.first);
  }

  /// Open, something left to eat, and the vehicle may go there.
  bool _canOrderAt(Restaurant r, [Vehicle? vehicle]) =>
      store.isOpen(r.id) &&
      r.dishes.any((d) => !store.soldOut.contains(d.id)) &&
      !((vehicle?.isMotor ?? false) && r.carFreeZone);

  /// One of the four nearest restaurants that the vehicle may reach.
  Restaurant? _nearby(Courier c) {
    final near = store.restaurants.where((r) => _canOrderAt(r, c.vehicle)).toList()
      ..sort(
        (a, b) =>
            store.metersBetween(c.position, a.position).compareTo(store.metersBetween(c.position, b.position)),
      );
    return near.isEmpty ? null : near[store.orders.length % near.length.clamp(1, 4)];
  }

  /// A dispatcher always has a question on the table.
  void _keepRequestsComing(String partnerId) {
    if (store.requestsFor(partnerId).isNotEmpty || !_waited('desk/$partnerId/${store.orders.length}', 6)) return;
    final driver = store.driversOf(partnerId).where((d) => d.free).firstOrNull;
    final from = driver == null ? null : _nearby(driver);
    if (driver == null || from == null) return;
    final job = store.spawnOrder(from.id, vehicle: driver.vehicle);
    store.accept(job, 8);
    final asked = store.dispatchOptions(job).where((d) => d.id == partnerId && d.hurdle == null);
    if (asked.isNotEmpty) _send(job, asked.first);
  }
}
