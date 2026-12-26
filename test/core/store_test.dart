import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/demo_director.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/pricing.dart';
import 'package:gryff/core/store.dart';
import 'package:latlong2/latlong.dart';

import 'fake_geo.dart';

Dish _dish(String id, String restaurant, double price, {int alcohol = 0}) => Dish(
  id: id,
  restaurantId: restaurant,
  name: Txt(id, id),
  desc: const Txt('', ''),
  price: price,
  popular: true,
  alcohol: alcohol,
);

Restaurant _restaurant(String id, double lat, double lng, {bool carFree = false}) => Restaurant(
  id: id,
  name: id,
  real: false,
  cuisine: const Txt('Sushi', 'Sushi'),
  categories: const ['sushi'],
  blurb: const Txt('', ''),
  address: 'Teststrasse 2',
  district: 'Test',
  position: LatLng(lat, lng),
  carFreeZone: carFree,
  color: const Color(0xFFFF9C8A),
  rating: 4.8,
  ratingCount: 10,
  priceLevel: 2,
  prepMinutes: 20,
  minOrder: 20,
  hours: null,
  heroPlates: const [],
  menu: [
    MenuSection(
      id: 'all',
      name: const Txt('All', 'Alles'),
      dishes: [_dish('$id-roll', id, 18.5), _dish('$id-beer', id, 6, alcohol: 16)],
    ),
  ],
);

void main() {
  late DateTime time;
  late FakeGeo geo;
  late GryffStore store;
  late DemoDirector director;

  setUp(() {
    time = DateTime(2026, 12, 26, 19);
    store = GryffStore(
      restaurants: [_restaurant('kiatoria', 47.5660, 7.5660), _restaurant('other', 47.5560, 7.5890)],
      geo: geo = FakeGeo(),
      clock: () => time,
    );
    director = DemoDirector(store);
  });

  /// Lets the demo run in half-second steps until [done], at most [seconds].
  int run(bool Function() done, {int seconds = 400}) {
    for (var i = 0; i < seconds * 2; i++) {
      if (done()) return i ~/ 2;
      time = time.add(const Duration(milliseconds: 500));
      director.step();
    }
    fail('Not reached within $seconds seconds');
  }

  Order order({bool pickup = false}) {
    final dish = store.restaurant('kiatoria').dishes.first;
    store.addToBasket(Line(dish: dish, unitPrice: dish.price, quantity: 2));
    return store.placeOrder(pickup: pickup, tip: 2);
  }

  test('customer alone: the order is cooked, collected and delivered', () {
    store.enter(AppRole.customer);
    final o = order();
    expect(store.basket, isEmpty);
    expect(o.phase, OrderPhase.placed);
    final seen = <OrderPhase>{};
    final took = run(() {
      seen.add(o.phase);
      return !o.active;
    });
    expect(o.phase, OrderPhase.delivered);
    expect(seen, containsAll([OrderPhase.placed, OrderPhase.preparing, OrderPhase.onTheWay, OrderPhase.arrived]));
    expect(took, inInclusiveRange(60, 240), reason: 'a demo order should take one to four minutes');
    expect(store.courierOf(o)!.free, isTrue);
  });

  test('restaurant by hand: own courier declines, partner company delivers', () {
    store.enter(AppRole.customer);
    final o = order();
    store.enter(AppRole.restaurant);
    run(() => store.now().second == 40);
    expect(o.kitchen, KitchenState.waiting, reason: 'nobody answers for the operator');
    expect(store.waitingFor(AppRole.restaurant), greaterThan(0));

    store.accept(o, 15);
    final luca = store.courier('o-luca')!, cars = store.partner('citycars')!;
    expect(store.offer(o, store.courier('p-arben')!), isFalse, reason: 'a partner driver is never booked by name');
    expect(store.offer(o, luca), isTrue);
    expect(store.request(o, cars), isFalse, reason: 'one question at a time');
    store.declineOffer(o);
    expect(o.needsCourier, isTrue);
    expect(luca.free, isTrue);
    expect(store.dispatchOptions(o).firstWhere((d) => d.courier == luca).hurdle, Hurdle.declined);

    expect(store.request(o, cars), isTrue);
    expect(o.courierId, isNull, reason: 'the company decides who goes');
    run(() => o.courierState == CourierState.atRestaurant);
    expect(store.courierOf(o)!.partnerId, 'citycars');
    expect(o.events.map((e) => e.who), contains('City Cars'));
    expect(store.confirmPickup(o), isFalse, reason: 'the food is not ready');
    store.markReady(o);
    run(() => !o.active);
    expect(o.phase, OrderPhase.delivered);
    expect(store.courierOf(o)!.done.single.tip, 2);
  });

  test('partner dispatcher by hand: picks, driver declines, picks again', () {
    store.enter(AppRole.courier);
    store.beDispatcher('citycars');
    run(() => store.requestsFor('citycars').isNotEmpty, seconds: 60);
    final o = store.requestsFor('citycars').first;
    run(() => store.now().second % 20 == 5);
    expect(o.courierId, isNull, reason: 'nobody decides for the dispatcher');
    expect(store.waitingFor(AppRole.courier), greaterThan(0));

    expect(store.dispatch(o, store.courier('p-timo')!), isFalse, reason: 'works for another company');
    final first = store.driversFor(o, 'citycars').first.courier!;
    expect(store.dispatch(o, first), isTrue);
    store.declineOffer(o);
    expect(store.requestsFor('citycars'), contains(o), reason: 'the question goes back to the company');
    expect(first.free, isTrue);

    final second = store.driversFor(o, 'citycars').first;
    expect(second.hurdle, isNull);
    expect(second.courier, isNot(first));
    store.dispatch(o, second.courier!);
    run(() => o.phase == OrderPhase.delivered);
    expect(o.courierId, second.id);
  });

  test('a company that declines or stays silent frees the order', () {
    store.enter(AppRole.restaurant);
    store.autopilot = false;
    final o = store.spawnOrder('kiatoria');
    store.accept(o, 10);
    final cars = store.partner('citycars')!, bikes = store.partner('rhyvelo')!;
    store.request(o, cars);
    store.declineRequest(o);
    expect(o.needsCourier, isTrue);
    expect(store.request(o, cars), isFalse);
    expect(store.request(o, bikes), isTrue);
    time = time.add(GryffStore.offerTime + const Duration(seconds: 1));
    director.step();
    expect(o.needsCourier, isTrue);
    expect(o.partnerId, isNull);
  });

  test('cars and scooters stay out of the car-free inner city, except in the morning', () {
    geo.zone = true;
    store.enter(AppRole.restaurant);
    final o = store.spawnOrder('kiatoria');
    store.accept(o, 10);
    Hurdle? hurdle(String id) => store.dispatchOptions(o).firstWhere((d) => d.id == id).hurdle;
    expect(hurdle('citycars'), Hurdle.carFreeZone);
    expect(hurdle('o-mina'), Hurdle.carFreeZone);
    expect(hurdle('o-luca'), isNull);
    expect(hurdle('rhyvelo'), isNull);
    expect(store.offer(o, store.courier('o-mina')!), isFalse);
    time = DateTime(2026, 12, 28, 9); // a Monday
    expect(hurdle('o-mina'), isNull);
    time = DateTime(2026, 12, 27, 9); // a Sunday
    expect(hurdle('o-mina'), Hurdle.carFreeZone);
  });

  test('courier by hand: nothing moves on without the courier', () {
    store.enter(AppRole.courier);
    run(() => store.jobOf(store.me)?.courierState == CourierState.offered, seconds: 40);
    final o = store.jobOf(store.me)!;
    store.acceptOffer(o);
    run(() => o.courierState == CourierState.atRestaurant && o.kitchen == KitchenState.ready);
    run(() => store.now().second == 30);
    expect(o.courierState, CourierState.atRestaurant);
    expect(store.confirmPickup(o), isTrue);
    run(() => o.courierState == CourierState.atCustomer);
    store.confirmDelivered(o);
    expect(o.phase, OrderPhase.delivered);
    expect(store.workWeek(store.me).last.jobs, 1);
    expect(store.workWeek(store.me).last.wage, greaterThan(20));
  });

  test('alcohol stays with the courier when the age check fails', () {
    store.enter(AppRole.courier);
    final beer = store.restaurant('kiatoria').dishes.last, roll = store.restaurant('kiatoria').dishes.first;
    store.addToBasket(Line(dish: roll, unitPrice: 18.5));
    store.addToBasket(Line(dish: beer, unitPrice: 6, quantity: 2));
    final o = store.placeOrder();
    store.accept(o, 5);
    store.offer(o, store.courier('o-luca')!);
    store.keepAlcohol(o);
    expect(o.alcoholKept, isFalse, reason: 'only at the door');
    store.beCourier('o-luca');
    store.acceptOffer(o);
    store.markReady(o);
    store.arriveAtRestaurant(o);
    store.confirmPickup(o);
    store.arriveAtCustomer(o);
    store.keepAlcohol(o);
    store.confirmDelivered(o);
    expect(o.refund, 12);
    expect(o.phase, OrderPhase.delivered);
  });

  test('an unanswered offer runs out and the courier is free again', () {
    store.enter(AppRole.courier);
    store.autopilot = false;
    store.beCourier('o-luca');
    final o = store.spawnOrder('kiatoria');
    store.accept(o, 10);
    store.offer(o, store.me);
    time = time.add(GryffStore.offerTime + const Duration(seconds: 1));
    director.step();
    expect(o.needsCourier, isTrue);
    expect(store.me.free, isTrue);
  });

  test('pickup orders need no courier', () {
    store.enter(AppRole.customer);
    final o = order(pickup: true);
    expect(o.deliveryFee, 0);
    run(() => !o.active);
    expect(o.phase, OrderPhase.pickedUp);
    expect(o.courierId, isNull);
  });

  test('basket holds one restaurant and merges equal lines', () {
    final a = store.restaurant('kiatoria').dishes.first, b = store.restaurant('other').dishes.first;
    store.addToBasket(Line(dish: a, unitPrice: a.price));
    store.addToBasket(Line(dish: a, unitPrice: a.price));
    expect(store.basket.single.quantity, 2);
    expect(store.basketFits('other'), isFalse);
    store.addToBasket(Line(dish: b, unitPrice: b.price));
    expect(store.basket.single.dish.restaurantId, 'other');
  });

  test('cancel only before the restaurant accepted', () {
    store.enter(AppRole.customer);
    final first = order();
    expect(store.cancel(first), isTrue);
    final second = order();
    store.accept(second, 10);
    expect(store.cancel(second), isFalse);
  });

  test('restaurant board starts with orders in every stage', () {
    store.enter(AppRole.restaurant);
    final board = store.ordersOf('kiatoria');
    expect(board.where((o) => o.active && o.kitchen == KitchenState.waiting), isNotEmpty);
    expect(board.where((o) => o.active && o.kitchen == KitchenState.cooking), isNotEmpty);
    expect(board.where((o) => o.courierState == CourierState.toCustomer), isNotEmpty);
    expect(board.where((o) => o.deliveredAt != null).length, 5);
    expect(store.week('kiatoria').last.orders, 5);
  });

  test('VAT: the delivery fee follows the dishes, split by value', () {
    final dishes = store.restaurant('kiatoria').dishes.toList();
    store.addToBasket(Line(dish: dishes[0], unitPrice: 75));
    store.addToBasket(Line(dish: dishes[1], unitPrice: 25));
    final o = store.placeOrder();
    final fee = o.deliveryFee;
    expect(fee, greaterThan(0));
    expect(o.vatIncluded[Pricing.vatFood], closeTo((75 + fee * 0.75) * 0.026 / 1.026, 0.001));
    expect(o.vatIncluded[Pricing.vatStandard], closeTo((25 + fee * 0.25) * 0.081 / 1.081, 0.001));
  });

  test('VAT: alcohol at the standard rate, the rest reduced', () {
    final dishes = store.restaurant('kiatoria').dishes.toList();
    store.addToBasket(Line(dish: dishes[0], unitPrice: 100));
    store.addToBasket(Line(dish: dishes[1], unitPrice: 10.81));
    final o = store.placeOrder(pickup: true);
    expect(o.vatIncluded[Pricing.vatStandard], closeTo(0.81, 0.001));
    expect(o.vatIncluded[Pricing.vatFood], closeTo(100 - 100 / 1.026, 0.001));
    expect(o.minAge, 16);
  });

  test('changing the pace does not make rides or pots jump', () {
    store.enter(AppRole.customer);
    final o = order();
    store.accept(o, 20);
    store.request(o, store.partner('citycars')!);
    store.dispatch(o, store.courier('p-elena')!);
    store.acceptOffer(o);
    time = time.add(const Duration(seconds: 7));
    final ride = store.rideOf(o)!.progressAt(time), pot = o.cookedAt(time), eta = store.etaOf(o);
    store.setDemoSpeed(1);
    expect(store.rideOf(o)!.progressAt(time), closeTo(ride, 0.001));
    expect(o.cookedAt(time), closeTo(pot, 0.001));
    expect(store.etaOf(o).inSeconds, closeTo(eta.inSeconds, 2));
    time = time.add(const Duration(minutes: 1));
    expect(eta - store.etaOf(o), greaterThan(const Duration(seconds: 50)));
    expect(eta - store.etaOf(o), lessThan(const Duration(seconds: 70)));
  });

  test('after a reset the demo takes its time again', () {
    store.enter(AppRole.customer);
    order();
    run(() => store.myOrders.every((o) => o.kitchen != KitchenState.waiting));
    store.reset();
    director.step();
    store.enter(AppRole.customer);
    final o = order();
    expect(o.number, '412');
    expect(run(() => o.kitchen != KitchenState.waiting), greaterThanOrEqualTo(11), reason: 'time to cancel');
  });

  test('taken back and asked again: the answer takes as long as the first time', () {
    store.enter(AppRole.restaurant);
    final o = store.spawnOrder('kiatoria'), luca = store.courier('o-luca')!;
    store.accept(o, 40);
    store.offer(o, luca);
    run(() => store.now().second == 2);
    store.releaseCourier(o);
    run(() => store.now().second == 10);
    store.offer(o, luca);
    expect(run(() => o.courierState != CourierState.offered), greaterThanOrEqualTo(2));
  });

  test('a closed or sold out restaurant gets no made-up orders', () {
    store.enter(AppRole.courier);
    store.beCourier('o-luca');
    store.setOpen('kiatoria', false);
    void wait() {
      for (var i = 0; i < 60; i++) {
        time = time.add(const Duration(milliseconds: 500));
        director.step();
      }
    }

    wait();
    expect(store.orders, isEmpty, reason: 'the own restaurant is closed');
    store.setOpen('other', false);
    store.beCourier('p-timo');
    wait();
    expect(store.orders, isEmpty, reason: 'everything is closed');
    store.beDispatcher('rhyvelo');
    wait();
    expect(store.orders, isEmpty, reason: 'also at the desk');
    for (final r in store.restaurants) {
      store.setOpen(r.id, true);
      for (final d in r.dishes) {
        store.setSoldOut(d.id, true);
      }
    }
    wait();
    store.beCourier('o-luca');
    wait();
    expect(store.orders, isEmpty, reason: 'nothing left to eat');
    store.setSoldOut('kiatoria-roll', false);
    run(() => store.jobOf(store.me) != null, seconds: 20);
  });

  test('a rider who may not reach the customers does not cause a flood of orders', () {
    store = GryffStore(
      restaurants: [_restaurant('kiatoria', 47.5560, 7.5890, carFree: true)],
      geo: geo,
      clock: () => time,
    );
    director = DemoDirector(store);
    store.enter(AppRole.courier);
    store.beCourier('o-mina'); // on a scooter
    for (var i = 0; i < 600; i++) {
      time = time.add(const Duration(milliseconds: 500));
      director.step();
    }
    expect(store.orders.length, lessThan(3));
  });

  test('five minutes more, also when the kitchen is late already', () {
    store.enter(AppRole.restaurant);
    final o = store.spawnOrder('kiatoria');
    store.accept(o, 10);
    store.addKitchenTime(o, 5);
    expect(o.cookLeftAt(time).inMinutes, 15);
    time = time.add(const Duration(minutes: 3));
    expect(o.cookLeftAt(time), Duration.zero);
    store.addKitchenTime(o, 5);
    expect(o.cookLeftAt(time).inSeconds, closeTo(300, 1));
    time = time.add(const Duration(seconds: 10));
    expect(o.cookLeftAt(time).inSeconds, closeTo(180, 1));
  });

  test('a company says why it cannot come, whoever of its drivers is nearest', () {
    store.enter(AppRole.restaurant);
    store.autopilot = false;
    final o = store.spawnOrder('kiatoria');
    store.accept(o, 10);
    Hurdle? cars() => store.dispatchOptions(o).firstWhere((d) => d.id == 'citycars').hurdle;
    store.courier('p-nadia')!.position = store.restaurant('kiatoria').position; // off duty
    geo.zone = true;
    expect(cars(), Hurdle.carFreeZone);
    geo.zone = false;
    expect(cars(), isNull);
    for (final c in store.driversOf('citycars').where((c) => c.online)) {
      final other = store.spawnOrder('kiatoria');
      store.accept(other, 10);
      store.request(other, store.partner('citycars')!);
      store.dispatch(other, c);
    }
    expect(cars(), Hurdle.busy);
    for (final c in store.driversOf('citycars')) {
      store.setOnline(c, false);
    }
    expect(cars(), Hurdle.offDuty);
  });

  test('when everybody has said no, they can be asked again after a while', () {
    store.enter(AppRole.restaurant);
    store.autopilot = false;
    final o = store.spawnOrder('other');
    store.accept(o, 10);
    store.offer(o, store.courier('o-other')!);
    store.declineOffer(o);
    for (final p in store.partners) {
      store.request(o, p);
      store.declineRequest(o);
    }
    director.step();
    expect(store.dispatchOptions(o).every((d) => d.hurdle == Hurdle.declined), isTrue);
    run(() => store.dispatchOptions(o).every((d) => d.hurdle == null), seconds: 60);
  });

  test('people come and go: nobody shares an id, and I am always somebody', () {
    store.enter(AppRole.courier);
    final a = store.addToTeam('kiatoria', name: 'A', vehicle: Vehicle.bike);
    final b = store.addToTeam('kiatoria', name: 'B', vehicle: Vehicle.bike);
    store.beCourier(a.id);
    store.removeFromTeam(a);
    expect(store.me.id, store.meId);
    final c = store.addToTeam('kiatoria', name: 'C', vehicle: Vehicle.bike);
    expect({a.id, b.id, c.id}, hasLength(3));
  });

  test('alcohol that went back is neither taxed nor sold', () {
    final dishes = store.restaurant('kiatoria').dishes.toList();
    store.addToBasket(Line(dish: dishes[0], unitPrice: 75));
    store.addToBasket(Line(dish: dishes[1], unitPrice: 25));
    final o = store.placeOrder(tip: 2);
    o.alcoholKept = true;
    final gross = o.vatIncluded.entries.fold<double>(0, (sum, e) => sum + e.value * (1 + e.key) / e.key);
    expect(gross, closeTo(o.total - o.tip - 25, 0.001));
    o.deliveredAt = time;
    expect(store.week('kiatoria').last.sales, 75);
  });

  test('motors in the inner city: from five sharp until eleven sharp', () {
    bool open(int day, int hour, [int minute = 0, int second = 0]) =>
        GryffStore.motorsAllowedInCentre(DateTime(2026, 12, day, hour, minute, second));
    expect(open(28, 4, 59, 59), isFalse); // a Monday
    expect(open(28, 5), isTrue);
    expect(open(28, 10, 59, 59), isTrue);
    expect(open(28, 11), isFalse);
    expect(open(26, 5), isTrue, reason: 'Saturday');
    expect(open(27, 5), isFalse, reason: 'Sunday');
    expect(open(28, 0), isFalse);
  });

  test('money looks Swiss', () {
    expect(chf(24.5), 'CHF 24.50');
    expect(chf(3 * 16.35), 'CHF 49.05');
    expect(chf(-0.001), 'CHF 0.00');
    expect(chf(19.999), 'CHF 20.00');
    expect(chf(1234567.05), 'CHF 1’234’567.05');
    expect(chf(-3.9), 'CHF -3.90'.replaceFirst('CHF -', '-CHF '));
  });
}
