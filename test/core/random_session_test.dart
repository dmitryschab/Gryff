import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/demo_director.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/pricing.dart';
import 'package:gryff/core/store.dart';
import 'package:latlong2/latlong.dart';

import 'fake_geo.dart';

/// Somebody plays with the demo for hours: every role, every button, in any
/// order. After each half second the state has to make sense.
void main() {
  final starts = [
    DateTime(2026, 12, 26, 19), // a Saturday evening
    DateTime(2026, 12, 28, 4, 40), // before the inner city opens for motors
    DateTime(2026, 12, 28, 10, 40), // before it closes again
    DateTime(2026, 12, 27, 23, 40), // midnight
  ];
  for (var seed = 1; seed <= 16; seed++) {
    test('random session $seed', () => _Session(seed, starts[seed % starts.length]).play(5000));
  }
}

/// The centre is car-free, as in the real town.
class _Town extends FakeGeo {
  @override
  bool inCarFreeZone(LatLng p) =>
      p.latitude > 47.5530 && p.latitude < 47.5595 && p.longitude > 7.5840 && p.longitude < 7.5925;
}

class _Session {
  _Session(int seed, this.time) : random = math.Random(seed) {
    store = GryffStore(
      restaurants: parseCatalog(File('assets/data/catalog.json').readAsStringSync()),
      geo: _Town(),
      clock: () => time,
      seed: seed,
    );
    director = DemoDirector(store);
  }

  final math.Random random;
  DateTime time;
  late final GryffStore store;
  late final DemoDirector director;
  final log = <String>[];

  /// For each order what it looked like, how many looks ago something last
  /// happened, and the minutes left.
  final _last = <Order, (String, int, Duration)>{};

  bool chance(int oneIn) => random.nextInt(oneIn) == 0;
  T? any<T>(Iterable<T> from) => from.isEmpty ? null : from.elementAt(random.nextInt(from.length));

  void play(int steps) {
    for (var i = 0; i < steps; i++) {
      try {
        if (chance(6)) act();
        time = time.add(const Duration(milliseconds: 500));
        director.step();
        check();
      } catch (e, trace) {
        final where = trace.toString().split('\n').take(12).join('\n');
        fail('$e\n$where\nBefore that:\n${log.reversed.take(25).join('\n')}');
      }
    }
  }

  void did(String what) => log.add('${clock(time)}:${time.second} $what');

  void act() {
    if (store.role == null || chance(60)) {
      final role = any(AppRole.values)!;
      did('enter ${role.name}');
      return store.enter(role);
    }
    if (chance(150)) {
      final speed = any(const [1.0, 12.0, 30.0])!;
      did('speed $speed');
      return store.setDemoSpeed(speed);
    }
    if (chance(700)) {
      did('reset');
      _last.clear();
      return store.reset();
    }
    // The phone was locked for a while.
    if (chance(300)) {
      did('locked');
      time = time.add(Duration(seconds: random.nextInt(400)));
      return;
    }
    switch (store.role!) {
      case AppRole.customer:
        customer();
      case AppRole.restaurant:
        restaurant();
      case AppRole.courier:
        store.dispatcherFor == null ? courier() : dispatcher();
    }
  }

  void customer() {
    final live = store.myOrders.where((o) => o.active);
    if (live.isNotEmpty && chance(20)) {
      final o = any(live)!;
      did('cancel ${o.id}: ${store.cancel(o)}');
    }
    if (live.length > 2 || !chance(5)) return;
    final r = any(store.restaurants.where((r) => store.isOpen(r.id)));
    if (r == null) return;
    for (var i = 0; i < 1 + random.nextInt(4); i++) {
      final dish = any(r.dishes.where((d) => !store.soldOut.contains(d.id)));
      if (dish == null) return;
      final picks = [for (final g in dish.options.where((g) => g.required)) any(g.choices)!];
      final price = store.priceOf(dish) + picks.fold<double>(0, (sum, p) => sum + p.price);
      store.addToBasket(Line(dish: dish, unitPrice: price, picks: picks, quantity: 1 + random.nextInt(4)));
    }
    if (chance(3)) store.setAddress(any(store.places)!);
    final o = store.placeOrder(pickup: chance(4), tip: any(Pricing.tips)!);
    did('order ${o.id} at ${r.id}${o.pickup ? ', pickup' : ''}');
  }

  void restaurant() {
    final id = store.operatorRestaurantId;
    if (chance(40)) {
      final r = any(store.restaurants)!;
      did('operate ${r.id}');
      return store.operate(r.id);
    }
    if (chance(60)) {
      did('open $id: ${!store.isOpen(id)}');
      return store.setOpen(id, !store.isOpen(id));
    }
    if (chance(10)) {
      final dish = any(store.restaurant(id).dishes)!;
      store.setSoldOut(dish.id, !store.soldOut.contains(dish.id));
      store.setPrice(dish, (100 + random.nextInt(9000)) / 100);
      return;
    }
    if (chance(40)) return store.setBusy(id, any(const [0, 10, 20])!);
    if (chance(40)) {
      did('hire at $id');
      store.addToTeam(id, name: 'Neu', vehicle: any(Vehicle.values)!);
      return;
    }
    if (chance(40)) {
      final c = any(store.team(id).where((c) => c.orderId == null));
      if (c == null) return;
      did('remove ${c.id}');
      return store.removeFromTeam(c);
    }
    if (chance(40)) {
      final c = any(store.team(id));
      if (c != null) store.update(() => c.vehicle = any(Vehicle.values)!);
      return;
    }
    final o = any(store.ordersOf(id).where((o) => o.active));
    if (o == null) return;
    switch (o.kitchen) {
      case KitchenState.waiting:
        did('answer ${o.id}');
        return chance(5) ? store.decline(o, const Txt('No', 'Nein')) : store.accept(o, 5 + random.nextInt(40));
      case KitchenState.cooking when chance(3):
        return store.addKitchenTime(o, 5);
      case KitchenState.cooking when chance(2) || o.cookedAt(time) == 1:
        return store.markReady(o);
      case KitchenState.ready when o.pickup:
        return store.handOver(o);
      default:
    }
    if (o.needsCourier) {
      final option = any(store.dispatchOptions(o).where((d) => d.hurdle == null));
      if (option == null) return;
      did('ask ${option.id} for ${o.id}');
      final sent = option.partner == null ? store.offer(o, option.courier!) : store.request(o, option.partner!);
      expect(sent, isTrue, reason: 'the list said that ${option.id} can be asked');
    } else if (chance(12)) {
      did('take back ${o.id}');
      store.releaseCourier(o);
    }
  }

  void someoneElse() {
    if (chance(4)) {
      final company = any(store.partners)!;
      did('be the desk of ${company.id}');
      return store.beDispatcher(company.id);
    }
    final teams = {store.operatorRestaurantId, 'kiatoria'}.expand(store.team);
    final c = any([...teams, ...store.couriers.where((c) => c.isPartner)])!;
    did('be ${c.id}');
    store.beCourier(c.id);
  }

  void courier() {
    final me = store.me;
    if (chance(40)) return someoneElse();
    if (chance(me.online ? 60 : 4)) {
      did('${me.id} on duty: ${!me.online}');
      return store.setOnline(me, !me.online);
    }
    final o = store.jobOf(me);
    switch (o?.courierState) {
      case CourierState.offered:
        final yes = !chance(3);
        did('${me.id} answers ${o!.id}: $yes');
        yes ? store.acceptOffer(o) : store.declineOffer(o);
      case CourierState.toRestaurant || CourierState.atRestaurant when chance(15):
        did('${me.id} gives back ${o!.id}');
        store.giveBack(o);
      case CourierState.atRestaurant when o!.kitchen == KitchenState.ready:
        store.confirmPickup(o);
      case CourierState.atCustomer:
        if (chance(2)) store.keepAlcohol(o!);
        store.confirmDelivered(o!);
      default:
    }
  }

  void dispatcher() {
    if (chance(40)) return someoneElse();
    final company = store.dispatcherFor!;
    final o = any(store.requestsFor(company));
    if (o == null) return;
    final driver = any(store.driversFor(o, company).where((d) => d.hurdle == null))?.courier;
    if (driver == null || chance(4)) {
      did('$company declines ${o.id}');
      return store.declineRequest(o);
    }
    did('$company sends ${driver.id} for ${o.id}');
    expect(store.dispatch(o, driver), isTrue);
  }

  void check() {
    expect({for (final c in store.couriers) c.id}.length, store.couriers.length, reason: 'two couriers, one id');
    expect({for (final o in store.orders) o.id}.length, store.orders.length, reason: 'two orders, one id');
    expect(store.courier(store.meId), isNotNull, reason: 'the person I play is gone');
    for (final c in store.couriers) {
      final job = store.jobOf(c);
      if (c.orderId != null) {
        expect(job, isNotNull, reason: '${c.id} works on an order that is gone');
        expect(job!.courierId, c.id, reason: '${c.id} works on ${job.id}, which is not theirs');
        expect(job.active, isTrue, reason: '${c.id} works on the finished ${job.id}');
      }
      final rides = const {CourierState.toRestaurant, CourierState.toCustomer}.contains(job?.courierState);
      expect(c.ride != null, rides, reason: '${c.id} rides without a reason, or not at all');
    }
    for (final o in store.orders) {
      final c = store.courierOf(o);
      if (!o.active) continue;
      if (o.courierId != null) expect(c?.orderId, o.id, reason: '${o.id}: ${o.courierId} does not know');
      if (o.courierState == CourierState.none) expect((o.courierId, o.partnerId), (null, null));
      if (o.courierState.index > CourierState.offered.index) expect(c, isNotNull, reason: '${o.id} without courier');
      if (o.pickup) expect(o.courierState, CourierState.none);
      final gone = o.courierState.index >= CourierState.toCustomer.index;
      expect(o.kitchen == KitchenState.handedOver, gone, reason: '${o.id}: the food is somewhere else');
      _progress(o);
    }
    if (chance(20)) store.orders.reversed.take(10).forEach(_money);
  }

  void _progress(Order o) {
    final now = '${o.kitchen} ${o.courierState} ${o.courierId} ${o.partnerId} ${o.prepMinutes} ${store.demoSpeed}';
    final eta = store.etaOf(o);
    expect(eta.isNegative, isFalse, reason: '${o.id}: negative time');
    final before = _last[o];
    if (before == null || before.$1 != now) {
      _last[o] = (now, 0, eta);
      return;
    }
    expect(eta, lessThanOrEqualTo(before.$3 + const Duration(seconds: 1)), reason: '${o.id}: more minutes than before');
    final busy = (o.kitchen == KitchenState.cooking && o.cookedAt(time) < 1) || store.rideOf(o) != null;
    final still = busy ? 0 : before.$2 + 1;
    _last[o] = (now, still, eta);
    // Twelve minutes, long enough for a delivery at the real pace.
    expect(still, lessThan(12 * 60 * 2), reason: '${o.id} is stuck: $now, no from ${o.declinedBy}');
  }

  int _cents(double value) => (value * 100).round();

  void _money(Order o) {
    final parts = [...o.lines.map((l) => l.total), o.deliveryFee, o.smallOrderFee, o.tip];
    expect(parts.fold<int>(0, (sum, p) => sum + _cents(p)), _cents(o.total), reason: '${o.id}: the total is off');
    expect(o.smallOrderFee == 0 || _cents(o.smallOrderFee) > 0, isTrue, reason: '${o.id}: a fee of nothing');
    expect(o.refund, lessThanOrEqualTo(o.subtotal));
    final gross = o.vatIncluded.entries.fold<double>(0, (sum, e) => sum + e.value * (1 + e.key) / e.key);
    expect(gross, closeTo(o.total - o.tip - o.refund, 0.001), reason: '${o.id}: VAT is not on what was paid');
  }
}
