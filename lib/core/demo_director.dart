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
    if (!store.autopilot || store.role == null) return;
    for (final order in store.orders.where((o) => o.active).toList()) {
      _play(order);
    }
    if (store.role == AppRole.restaurant) _keepOrdersComing();
    if (store.role == AppRole.courier) _keepJobsComing();
  }

  bool _iAmTheRestaurant(Order o) =>
      store.role == AppRole.restaurant && o.restaurantId == store.operatorRestaurantId;

  bool _iAmTheCourier(Order o) => store.role == AppRole.courier && o.courierId == store.meId;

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
    if (o.courierId == null || _iAmTheCourier(o)) return;
    switch (o.courierState) {
      case CourierState.offered:
        if (_waited('${o.id}/answer/${o.courierId}', 3)) store.acceptOffer(o);
      case CourierState.atRestaurant:
        if (o.kitchen == KitchenState.ready && _waited('${o.id}/pickup', 3)) store.confirmPickup(o);
      case CourierState.atCustomer:
        if (_waited('${o.id}/handover', 5)) store.confirmDelivered(o);
      default:
    }
  }

  void _offerToBest(Order o) {
    final me = store.me;
    final canBeMe =
        store.role == AppRole.courier &&
        me.free &&
        !o.declinedBy.contains(me.id) &&
        (me.isPartner || me.restaurantId == o.restaurantId);
    if (canBeMe) {
      store.offer(o, me);
      return;
    }
    final options = store
        .courierOptions(o)
        .where((c) => c.available && !c.declined && !(store.role == AppRole.courier && c.courier.id == me.id))
        .toList();
    if (options.isEmpty) return;
    options.sort((a, b) => a.eta.compareTo(b.eta));
    store.offer(o, options.first.courier);
  }

  /// New orders for the restaurant on screen, one at a time.
  void _keepOrdersComing() {
    final id = store.operatorRestaurantId;
    if (!store.isOpen(id)) return;
    final last = _lastSpawn ??= store.now();
    final waiting = store.ordersOf(id).where((o) => o.active && o.kitchen == KitchenState.waiting).length;
    if (waiting > 0 || store.now().difference(last).inSeconds < 50) return;
    _lastSpawn = store.now();
    store.spawnOrder(id);
  }

  /// A free courier who is online gets the next job after a few seconds.
  void _keepJobsComing() {
    final me = store.me;
    final refused = store.orders.where((o) => o.declinedBy.contains(me.id)).length;
    if (!me.free || !_waited('idle/${me.id}/${me.jobs}/$refused', 6)) return;
    final open = store.orders.where(
      (o) =>
          o.needsCourier &&
          o.kitchen != KitchenState.waiting &&
          !o.declinedBy.contains(me.id) &&
          (me.isPartner || o.restaurantId == me.restaurantId),
    );
    final Order job;
    if (open.isNotEmpty) {
      job = open.first;
    } else {
      final near = store.restaurants.toList()
        ..sort(
          (a, b) => store
              .metersBetween(me.position, a.position)
              .compareTo(store.metersBetween(me.position, b.position)),
        );
      job = store.spawnOrder(me.isPartner ? near[store.orders.length % 4].id : me.restaurantId!);
      store.accept(job, 6);
    }
    store.offer(job, me);
  }
}
