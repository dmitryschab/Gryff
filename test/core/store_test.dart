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

Restaurant _restaurant(String id, double lat, double lng) => Restaurant(
  id: id,
  name: id,
  real: false,
  cuisine: const Txt('Sushi', 'Sushi'),
  categories: const ['sushi'],
  blurb: const Txt('', ''),
  address: 'Teststrasse 2',
  district: 'Test',
  position: LatLng(lat, lng),
  carFreeZone: false,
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
  late GryffStore store;
  late DemoDirector director;

  setUp(() {
    time = DateTime(2026, 12, 26, 19);
    store = GryffStore(
      restaurants: [_restaurant('kiatoria', 47.5660, 7.5660), _restaurant('other', 47.5560, 7.5890)],
      geo: FakeGeo(),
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

  test('restaurant by hand: accept, offer, declined, offer again, ready, delivered', () {
    store.enter(AppRole.customer);
    final o = order();
    store.enter(AppRole.restaurant);
    run(() => store.now().second == 40);
    expect(o.kitchen, KitchenState.waiting, reason: 'nobody answers for the operator');
    expect(store.waitingFor(AppRole.restaurant), greaterThan(0));

    store.accept(o, 15);
    final luca = store.courier('o-luca')!, arben = store.courier('p-arben')!;
    expect(store.offer(o, luca), isTrue);
    expect(store.offer(o, arben), isFalse, reason: 'one offer at a time');
    store.declineOffer(o);
    expect(o.needsCourier, isTrue);
    expect(luca.free, isTrue);
    expect(store.courierOptions(o).firstWhere((c) => c.courier == luca).declined, isTrue);

    expect(store.offer(o, arben), isTrue);
    run(() => o.courierState == CourierState.atRestaurant);
    expect(store.confirmPickup(o), isFalse, reason: 'the food is not ready');
    store.markReady(o);
    run(() => !o.active);
    expect(o.phase, OrderPhase.delivered);
    expect(arben.earnings.single.tip, 2);
  });

  test('courier by hand: nothing moves on without the courier', () {
    store.enter(AppRole.courier);
    run(() => store.jobOf(store.me)?.courierState == CourierState.offered, seconds: 30);
    final o = store.jobOf(store.me)!;
    store.acceptOffer(o);
    run(() => o.courierState == CourierState.atRestaurant && o.kitchen == KitchenState.ready);
    run(() => store.now().second == 30);
    expect(o.courierState, CourierState.atRestaurant);
    expect(store.confirmPickup(o), isTrue);
    run(() => o.courierState == CourierState.atCustomer);
    store.confirmDelivered(o);
    expect(o.phase, OrderPhase.delivered);
    expect(store.weekPay(store.me).last, greaterThan(5));
  });

  test('an unanswered offer runs out and the courier is free again', () {
    store.enter(AppRole.courier);
    store.autopilot = false;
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
    store.offer(o, store.courier('p-elena')!);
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

  test('money looks Swiss', () {
    expect(chf(24.5), 'CHF 24.50');
    expect(chf(1234567.05), 'CHF 1’234’567.05');
    expect(chf(-3.9), 'CHF -3.90'.replaceFirst('CHF -', '-CHF '));
  });
}
