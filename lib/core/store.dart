import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import 'format.dart';
import 'geo/basel_geo.dart';
import 'geo/ride.dart';
import 'models.dart';
import 'pricing.dart';
import 'seed.dart';

/// Fees and times for the basket or for a restaurant card.
class Quote {
  const Quote({
    required this.subtotal,
    required this.deliveryFee,
    required this.smallOrderFee,
    required this.meters,
    required this.minutes,
  });

  final double subtotal;
  final double deliveryFee;
  final double smallOrderFee;
  final double meters;

  /// Cooking plus ride.
  final int minutes;

  double get total => subtotal + deliveryFee + smallOrderFee;

  /// "25 to 35" style range, rounded to five minutes.
  (int, int) get range {
    final low = (minutes / 5).round() * 5;
    return (low, low + 10);
  }
}

/// What the customer has chosen for the next order, kept while they go back
/// and forth between the menu, the basket and the checkout.
class CheckoutDraft {
  bool pickup = false;
  bool leaveAtDoor = false;
  double tip = 0;
  String kitchenNote = '';
  String courierNote = '';
}

/// Why somebody in the "Who delivers?" list cannot be asked right now.
enum Hurdle {
  /// Not working, or no vehicle on the road.
  offDuty,

  /// On another delivery.
  busy,

  /// Said no to this order already.
  declined,

  /// Motor vehicles may not enter the car-free inner city at this hour.
  carFreeZone,
}

/// One line in the "Who delivers?" list: either somebody from the own team or
/// a partner company, never a single driver of that company.
class DispatchOption {
  const DispatchOption({this.courier, this.partner, required this.eta, required this.price, this.hurdle})
    : assert((courier == null) != (partner == null), 'either a courier or a partner');

  final Courier? courier;
  final Partner? partner;

  /// Estimate until somebody is at the restaurant.
  final Duration eta;

  /// What the restaurant pays for this delivery. Zero for its own team.
  final double price;

  /// `null` when it can be asked.
  final Hurdle? hurdle;

  String get id => courier?.id ?? partner!.id;
  String get name => courier?.name ?? partner!.name;
}

class DaySales {
  const DaySales({required this.day, required this.sales, required this.orders, required this.byPartners});

  final DateTime day;
  final double sales;
  final int orders;
  final int byPartners;
}

/// The whole state of the mock. Later each method becomes a call to the real backend.
class GryffStore extends ChangeNotifier {
  GryffStore({required this.restaurants, required this.geo, DateTime Function()? clock, int seed = 61})
    : now = clock ?? DateTime.now,
      _random = math.Random(seed) {
    _begin();
  }

  final List<Restaurant> restaurants;
  final BaselGeo geo;
  final DateTime Function() now;
  final math.Random _random;

  /// How long a courier has to answer an offer.
  static const offerTime = Duration(seconds: 45);

  /// When nobody is left to ask, those who said no can be asked again after this.
  static const askAgainAfter = Duration(seconds: 30);

  void _begin() {
    places
      ..clear()
      ..addAll(Seed.places(geo));
    address = places.first;
    couriers
      ..clear()
      ..addAll(Seed.couriers(restaurants, now()));
    orders.clear();
    basket.clear();
    basketRestaurantId = null;
    draft = CheckoutDraft();
    thanked.clear();
    marketing = false;
    favourites.clear();
    closed.clear();
    soldOut.clear();
    busyMinutes.clear();
    _prices.clear();
    _catalogDishes
      ..values.forEach(_replaceDish)
      ..clear();
    _boards.clear();
    favouritePartners
      ..clear()
      ..add('citycars');
    operatorRestaurantId = Seed.defaultRestaurant;
    meId = Seed.defaultCourier;
    dispatcherFor = null;
    _nextNumber = 412;
  }

  /// Back to the first screen with fresh demo data.
  void reset() {
    _begin();
    role = null;
    notifyListeners();
  }

  // -------------------------------------------------------------- session

  AppRole? role;
  Lang lang = Lang.en;

  /// The roles nobody is playing act by themselves.
  bool autopilot = true;

  /// Cooking and riding run this many times faster than the minutes on screen.
  double demoSpeed = 12;
  bool stripVisible = true;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void enter(AppRole value) {
    role = value;
    if (value == AppRole.restaurant) _fillBoard(operatorRestaurantId);
    if (value == AppRole.courier) _becomeRelevantCourier();
    notifyListeners();
  }

  /// Number on the demo strip: things that wait for this role.
  int waitingFor(AppRole value) => switch (value) {
    AppRole.customer => 0,
    AppRole.restaurant =>
      ordersOf(operatorRestaurantId)
          .where((o) => o.active && (o.kitchen == KitchenState.waiting || o.needsCourier))
          .length,
    AppRole.courier =>
      orders
          .where(
            (o) =>
                o.courierState == CourierState.offered &&
                (!autopilot || o.courierId == meId || (dispatcherFor != null && o.partnerId == dispatcherFor)),
          )
          .length,
  };

  Duration real(Duration nominal) =>
      Duration(microseconds: (nominal.inMicroseconds / demoSpeed).round());

  /// Changes the pace. Rides and pots that are already going keep their place.
  void setDemoSpeed(double value) {
    final t = now();
    final factor = demoSpeed / value;
    for (final c in couriers) {
      final ride = c.ride;
      if (ride == null) continue;
      c.ride = Ride(
        route: ride.route,
        startedAt: t.subtract(t.difference(ride.startedAt) * factor),
        duration: ride.duration * factor,
        nominal: ride.nominal,
      );
    }
    for (final o in orders.where((o) => o.kitchen == KitchenState.cooking)) {
      final total = o.readyDue!.difference(o.acceptedAt!) * factor;
      o.acceptedAt = t.subtract(t.difference(o.acceptedAt!) * factor);
      o.readyDue = o.acceptedAt!.add(total);
    }
    demoSpeed = value;
    notifyListeners();
  }

  // -------------------------------------------------------------- catalog

  Restaurant restaurant(String id) => restaurants.firstWhere((r) => r.id == id);

  final Set<String> closed = {};
  final Set<String> soldOut = {};
  final Map<String, int> busyMinutes = {};
  final Map<String, double> _prices = {};

  bool isOpen(String restaurantId) => !closed.contains(restaurantId);

  void setOpen(String restaurantId, bool open) =>
      update(() => open ? closed.remove(restaurantId) : closed.add(restaurantId));

  void setSoldOut(String dishId, bool value) =>
      update(() => value ? soldOut.add(dishId) : soldOut.remove(dishId));

  double priceOf(Dish dish) => _prices[dish.id] ?? dish.price;

  void setPrice(Dish dish, double price) => update(() => _prices[dish.id] = price);

  /// Dishes as they were in the catalog, before the restaurant stated their facts.
  final Map<String, Dish> _catalogDishes = {};

  /// The restaurant states the allergens of a dish and where its meat and fish
  /// come from. Customers see it at once.
  void stateFacts(Dish dish, {required List<String> allergens, Txt? origin}) => update(() {
    _catalogDishes.putIfAbsent(dish.id, () => dish);
    _replaceDish(
      Dish(
        id: dish.id,
        restaurantId: dish.restaurantId,
        name: dish.name,
        desc: dish.desc,
        price: dish.price,
        image: dish.image,
        popular: dish.popular,
        tags: dish.tags,
        allergens: allergens,
        origin: origin,
        alcohol: dish.alcohol,
        options: dish.options,
      ),
    );
  });

  void _replaceDish(Dish dish) {
    for (final section in restaurant(dish.restaurantId).menu) {
      final i = section.dishes.indexWhere((d) => d.id == dish.id);
      if (i >= 0) section.dishes[i] = dish;
    }
  }

  /// Extra cooking time while the kitchen is busy.
  void setBusy(String restaurantId, int minutes) => update(() => busyMinutes[restaurantId] = minutes);

  int prepMinutesOf(Restaurant r) => r.prepMinutes + (busyMinutes[r.id] ?? 0);

  // ------------------------------------------------------------- customer

  final List<Place> places = [];
  late Place address;
  final List<Line> basket = [];
  String? basketRestaurantId;
  final Set<String> favourites = {};
  PayWith payWith = PayWith.twint;
  CheckoutDraft draft = CheckoutDraft();

  /// Delivered orders whose thank-you the customer has seen.
  final Set<String> thanked = {};

  /// News by mail. Off until the customer switches it on.
  bool marketing = false;

  void setAddress(Place place) => update(() {
    address = place;
    if (!places.any((p) => p.line == place.line)) places.add(place);
  });

  void toggleFavourite(String restaurantId) => update(
    () => favourites.contains(restaurantId) ? favourites.remove(restaurantId) : favourites.add(restaurantId),
  );

  int get basketCount => basket.fold(0, (sum, l) => sum + l.quantity);
  double get basketSubtotal => basket.fold(0, (sum, l) => sum + l.total);

  /// False when the basket already holds dishes from another restaurant.
  bool basketFits(String restaurantId) => basket.isEmpty || basketRestaurantId == restaurantId;

  /// Adds a line. A basket from another restaurant is emptied first, so ask before.
  void addToBasket(Line line) => update(() {
    if (!basketFits(line.dish.restaurantId)) basket.clear();
    basketRestaurantId = line.dish.restaurantId;
    final i = basket.indexWhere((l) => l.sameAs(line));
    if (i < 0) {
      basket.add(line);
    } else {
      basket[i] = basket[i].copyWith(quantity: basket[i].quantity + line.quantity);
    }
  });

  void setQuantity(Line line, int quantity) => update(() {
    final i = basket.indexWhere((l) => l.sameAs(line));
    if (i < 0) return;
    if (quantity <= 0) {
      basket.removeAt(i);
    } else {
      basket[i] = basket[i].copyWith(quantity: quantity);
    }
    if (basket.isEmpty) basketRestaurantId = null;
  });

  void clearBasket() => update(() {
    basket.clear();
    basketRestaurantId = null;
  });

  /// Street distance estimate that is cheap enough for long lists.
  double metersBetween(LatLng a, LatLng b) => const Distance().as(LengthUnit.Meter, a, b) * 1.3;

  Quote quote(Restaurant r, {double subtotal = 0, bool pickup = false, Place? to}) {
    final meters = metersBetween(r.position, (to ?? address).position);
    final ride = pickup ? 0 : _rideTime(meters, Vehicle.ebike).inMinutes;
    return Quote(
      subtotal: subtotal,
      deliveryFee: pickup ? 0 : Pricing.deliveryFee(meters),
      smallOrderFee: pickup ? 0 : Pricing.smallOrderFee(subtotal, r.minOrder),
      meters: meters,
      minutes: prepMinutesOf(r) + ride,
    );
  }

  Order placeOrder({
    bool pickup = false,
    double tip = 0,
    bool leaveAtDoor = false,
    String kitchenNote = '',
    String courierNote = '',
  }) {
    final r = restaurant(basketRestaurantId!);
    final order = _newOrder(
      r,
      lines: List.of(basket),
      customer: Seed.customerName,
      place: address,
      mine: true,
      pickup: pickup,
      tip: tip,
      pay: payWith,
      leaveAtDoor: leaveAtDoor,
      kitchenNote: kitchenNote,
      courierNote: courierNote,
    );
    basket.clear();
    basketRestaurantId = null;
    operatorRestaurantId = r.id;
    notifyListeners();
    return order;
  }

  /// Newest first.
  List<Order> get myOrders => orders.where((o) => o.mine).toList().reversed.toList();
  Order? get myLiveOrder => myOrders.where((o) => o.active).firstOrNull;

  void rate(Order order, {int? food, int? delivery}) => update(() {
    order.foodStars = food ?? order.foodStars;
    order.deliveryStars = delivery ?? order.deliveryStars;
  });

  /// The customer can cancel until the restaurant has accepted.
  bool cancel(Order order) {
    if (order.kitchen != KitchenState.waiting || !order.active) return false;
    order.end = OrderEnd.cancelled;
    _log(order, OrderEventKind.cancelled);
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------------ all orders

  final List<Order> orders = [];
  int _nextNumber = 412;

  Order? order(String? id) => orders.where((o) => o.id == id).firstOrNull;

  Courier? courierOf(Order order) => courier(order.courierId);
  Partner? partnerOf(Order order) => partner(order.partnerId);

  Ride? rideOf(Order order) {
    final c = courierOf(order);
    return c?.orderId == order.id ? c!.ride : null;
  }

  Duration etaOf(Order order) => order.etaAt(now(), ride: rideOf(order));

  Order _newOrder(
    Restaurant r, {
    required List<Line> lines,
    required String customer,
    required Place place,
    bool mine = false,
    bool pickup = false,
    double tip = 0,
    PayWith pay = PayWith.twint,
    bool leaveAtDoor = false,
    String kitchenNote = '',
    String courierNote = '',
    DateTime? placedAt,
  }) {
    final subtotal = lines.fold<double>(0, (sum, l) => sum + l.total);
    final q = quote(r, subtotal: subtotal, pickup: pickup, to: place);
    final number = '${_nextNumber++}';
    final order = Order(
      id: 'order-$number',
      number: number,
      restaurantId: r.id,
      lines: lines,
      customer: customer,
      place: place,
      placedAt: placedAt ?? now(),
      prepMinutes: prepMinutesOf(r),
      rideGuess: _rideTime(q.meters, Vehicle.ebike),
      meters: q.meters,
      mine: mine,
      pickup: pickup,
      deliveryFee: q.deliveryFee,
      smallOrderFee: q.smallOrderFee,
      tip: pickup ? 0 : tip,
      pay: pay,
      leaveAtDoor: leaveAtDoor,
      kitchenNote: kitchenNote,
      courierNote: courierNote,
    );
    orders.add(order);
    order.events.add(OrderEvent(OrderEventKind.placed, order.placedAt));
    return order;
  }

  void _log(Order order, OrderEventKind kind, [String? who]) =>
      order.events.add(OrderEvent(kind, now(), who: who));

  /// An order from a made-up customer, at an address the [vehicle] may reach.
  Order spawnOrder(String restaurantId, {DateTime? placedAt, Vehicle? vehicle}) {
    final r = restaurant(restaurantId);
    final dishes = r.dishes.where((d) => !soldOut.contains(d.id)).toList();
    final popular = dishes.where((d) => d.popular).toList();
    final lines = <Line>[];
    for (var i = 0; i < 1 + _random.nextInt(3); i++) {
      final from = i == 0 && popular.isNotEmpty ? popular : dishes;
      final dish = from[_random.nextInt(from.length)];
      if (lines.any((l) => l.dish.id == dish.id)) continue;
      final picks = [for (final g in dish.options.where((g) => g.required)) g.choices.first];
      lines.add(
        Line(
          dish: dish,
          picks: picks,
          unitPrice: priceOf(dish) + picks.fold<double>(0, (sum, p) => sum + p.price),
          quantity: _random.nextInt(4) == 0 ? 2 : 1,
        ),
      );
    }
    var place = Seed.randomPlace(geo, _random);
    for (var i = 0; i < 20 && (vehicle?.isMotor ?? false) && geo.inCarFreeZone(place.position); i++) {
      place = Seed.randomPlace(geo, _random);
    }
    final order = _newOrder(
      r,
      lines: lines,
      customer: Seed.customers[_random.nextInt(Seed.customers.length)],
      place: place,
      tip: Pricing.tips[_random.nextInt(Pricing.tips.length)],
      pay: PayWith.values[_random.nextInt(3)],
      leaveAtDoor: _random.nextInt(3) == 0,
      kitchenNote: Seed.kitchenNotes[_random.nextInt(Seed.kitchenNotes.length)],
      courierNote: Seed.courierNotes[_random.nextInt(Seed.courierNotes.length)],
      placedAt: placedAt,
    );
    notifyListeners();
    return order;
  }

  // ----------------------------------------------------------- restaurant

  String operatorRestaurantId = Seed.defaultRestaurant;
  final Set<String> _boards = {};
  final Set<String> favouritePartners = {};

  void operate(String restaurantId) => update(() {
    operatorRestaurantId = restaurantId;
    _fillBoard(restaurantId);
  });

  /// The board of today, oldest first. What ended on another day is not on it.
  List<Order> ordersOf(String restaurantId) => orders
      .where((o) => o.restaurantId == restaurantId)
      .where((o) => o.active || now().difference(o.placedAt) < const Duration(days: 1))
      .toList();

  void accept(Order order, int minutes) {
    if (order.kitchen != KitchenState.waiting || !order.active) return;
    order
      ..kitchen = KitchenState.cooking
      ..prepMinutes = minutes
      ..acceptedAt = now()
      ..readyDue = now().add(real(Duration(minutes: minutes)));
    _log(order, OrderEventKind.accepted);
    notifyListeners();
  }

  void decline(Order order, Txt reason) {
    if (order.kitchen != KitchenState.waiting || !order.active) return;
    order
      ..end = OrderEnd.declined
      ..endReason = reason;
    _log(order, OrderEventKind.declined);
    notifyListeners();
  }

  void addKitchenTime(Order order, int minutes) {
    if (order.kitchen != KitchenState.cooking) return;
    // When the kitchen is late already, the new minutes count from now.
    final late = now().difference(order.readyDue!);
    if (late > Duration.zero) {
      order
        ..acceptedAt = order.acceptedAt!.add(late)
        ..readyDue = now();
    }
    order
      ..prepMinutes += minutes
      ..readyDue = order.readyDue!.add(real(Duration(minutes: minutes)));
    notifyListeners();
  }

  void markReady(Order order) {
    if (order.kitchen != KitchenState.cooking) return;
    order
      ..kitchen = KitchenState.ready
      ..readyAt = now();
    _log(order, OrderEventKind.ready);
    notifyListeners();
  }

  /// The customer collected a pickup order.
  void handOver(Order order) {
    if (!order.pickup || order.kitchen != KitchenState.ready) return;
    order
      ..kitchen = KitchenState.handedOver
      ..deliveredAt = now();
    _log(order, OrderEventKind.pickedUp);
    notifyListeners();
  }

  /// Cars and scooters may enter the inner city from Monday to Saturday, 5 to 11.
  static bool motorsAllowedInCentre(DateTime t) => t.weekday != DateTime.sunday && t.hour >= 5 && t.hour < 11;

  /// The restaurant or the customer lies in the car-free inner city.
  bool touchesCarFreeZone(Order order) =>
      restaurant(order.restaurantId).carFreeZone || geo.inCarFreeZone(order.place.position);

  bool _barred(Order order, Vehicle vehicle) =>
      vehicle.isMotor && touchesCarFreeZone(order) && !motorsAllowedInCentre(now());

  Hurdle? _hurdle(Order order, Courier c) {
    if (!c.online) return Hurdle.offDuty;
    if (_barred(order, c.vehicle)) return Hurdle.carFreeZone;
    if (order.declinedBy.contains(c.id)) return Hurdle.declined;
    return c.free ? null : Hurdle.busy;
  }

  Duration rideToRestaurant(Order order, Courier c) =>
      _rideTime(metersBetween(c.positionAt(now()), restaurant(order.restaurantId).position), c.vehicle);

  /// The drivers of a partner company for its dispatcher, best choice first.
  List<DispatchOption> driversFor(Order order, String partnerId) => _sorted([
    for (final c in driversOf(partnerId))
      DispatchOption(courier: c, eta: rideToRestaurant(order, c), price: 0, hurdle: _hurdle(order, c)),
  ]);

  /// Everybody the restaurant can ask: its own people and the partner companies.
  List<DispatchOption> dispatchOptions(Order order) {
    final own = [
      for (final c in team(order.restaurantId))
        DispatchOption(courier: c, eta: rideToRestaurant(order, c), price: 0, hurdle: _hurdle(order, c)),
    ];
    final companies = [
      for (final p in partners)
        () {
          final drivers = driversFor(order, p.id);
          final best = drivers.first;
          return DispatchOption(
            partner: p,
            // The company needs a moment to decide.
            eta: best.eta + const Duration(minutes: 2),
            price: Pricing.partnerPrice(order.meters),
            hurdle: order.declinedBy.contains(p.id)
                ? Hurdle.declined
                : best.hurdle == null
                ? null
                // Not the reason of the nearest driver, but the one that holds for the company.
                : const [
                    Hurdle.busy,
                    Hurdle.carFreeZone,
                    Hurdle.declined,
                    Hurdle.offDuty,
                  ].firstWhere((h) => drivers.any((d) => d.hurdle == h)),
          );
        }(),
    ];
    return [..._sorted(own), ..._sorted(companies)];
  }

  List<DispatchOption> _sorted(List<DispatchOption> list) => list
    ..sort((a, b) {
      if ((a.hurdle == null) != (b.hurdle == null)) return a.hurdle == null ? -1 : 1;
      return a.eta.compareTo(b.eta);
    });

  bool _canAsk(Order order) => order.needsCourier && order.kitchen != KitchenState.waiting;

  void _ask(Order order) => order
    ..courierState = CourierState.offered
    ..offeredAt = now()
    ..offerUntil = now().add(offerTime);

  /// Asks somebody from the own team. They accept or decline.
  bool offer(Order order, Courier courier) {
    if (!_canAsk(order) || courier.restaurantId != order.restaurantId || _hurdle(order, courier) != null) {
      return false;
    }
    _ask(order);
    order.courierId = courier.id;
    courier.orderId = order.id;
    _log(order, OrderEventKind.offered, courier.name);
    notifyListeners();
    return true;
  }

  /// Asks a partner company. It accepts or declines and decides who goes.
  bool request(Order order, Partner partner) {
    if (!_canAsk(order) || order.declinedBy.contains(partner.id)) return false;
    _ask(order);
    order.partnerId = partner.id;
    _log(order, OrderEventKind.offered, partner.name);
    notifyListeners();
    return true;
  }

  /// Takes the job back while the food is still in the restaurant.
  void releaseCourier(Order order) {
    if (order.courierState == CourierState.none || order.kitchen == KitchenState.handedOver) return;
    _dropCourier(order);
    notifyListeners();
  }

  void _dropCourier(Order order) {
    final c = courierOf(order);
    if (c != null) _free(c);
    order
      ..courierId = null
      ..partnerId = null
      ..courierState = CourierState.none;
  }

  void toggleFavouritePartner(String partnerId) => update(
    () => favouritePartners.contains(partnerId)
        ? favouritePartners.remove(partnerId)
        : favouritePartners.add(partnerId),
  );

  /// Last seven days, today last.
  List<DaySales> week(String restaurantId) {
    final random = math.Random(restaurantId.codeUnits.fold<int>(7, (a, b) => a * 31 + b & 0xFFFFFF));
    final today = now();
    final done = ordersOf(restaurantId).where((o) => o.deliveredAt != null).toList();
    return [
      for (var i = 6; i >= 1; i--)
        () {
          final day = today.subtract(Duration(days: i));
          final count = 14 + random.nextInt(12) + (day.weekday >= DateTime.friday ? 11 : 0);
          return DaySales(
            day: day,
            orders: count,
            sales: count * (36 + random.nextInt(9)).toDouble(),
            byPartners: (count * (0.35 + random.nextDouble() * 0.25)).round(),
          );
        }(),
      DaySales(
        day: today,
        orders: done.length,
        sales: done.fold<double>(0, (sum, o) => sum + o.subtotal - o.refund),
        byPartners: done.where((o) => o.partnerId != null).length,
      ),
    ];
  }

  /// First look at a board: orders in every stage, so nothing is empty.
  void _fillBoard(String restaurantId) {
    if (!_boards.add(restaurantId)) return;
    final t = now();
    DateTime ago(int minutes) => t.subtract(Duration(minutes: minutes));
    for (final minutes in [168, 141, 117, 96, 73]) {
      final o = spawnOrder(restaurantId, placedAt: ago(minutes));
      final c = (minutes.isEven ? driversOf('citycars') : team(restaurantId)).firstOrNull;
      o
        ..kitchen = KitchenState.handedOver
        ..courierState = CourierState.delivered
        ..courierId = c?.id
        ..partnerId = c?.partnerId
        ..acceptedAt = ago(minutes - 1)
        ..readyAt = ago(minutes - 19)
        ..deliveredAt = ago(minutes - 31);
      o.events
        ..add(OrderEvent(OrderEventKind.accepted, ago(minutes - 1)))
        ..add(OrderEvent(OrderEventKind.ready, ago(minutes - 19)))
        ..add(OrderEvent(OrderEventKind.pickedUp, ago(minutes - 21), who: c?.name))
        ..add(OrderEvent(OrderEventKind.delivered, ago(minutes - 31), who: c?.name));
    }
    void send(Order o, String driverId) {
      final driver = courier(driverId)!;
      if (request(o, partner(driver.partnerId)!) && dispatch(o, driver)) acceptOffer(o);
    }

    final riding = spawnOrder(restaurantId, placedAt: ago(26));
    accept(riding, 18);
    markReady(riding);
    send(riding, 'p-aylin');
    if (riding.courierState == CourierState.toRestaurant) {
      arriveAtRestaurant(riding);
      confirmPickup(riding);
    }
    _dateBack(riding, [26, 25, 8, 8, 7, 2, 0]);
    accept(spawnOrder(restaurantId, placedAt: ago(4)), 20);
    _dateBack(orders.last, [4, 3]);
    final fetched = spawnOrder(restaurantId, placedAt: ago(9), vehicle: Vehicle.car);
    accept(fetched, 15);
    send(fetched, 'p-yusuf');
    _dateBack(fetched, [9, 8, 1, 0]);
    spawnOrder(restaurantId);
  }

  /// Gives the history of a sample order times that make sense, in minutes ago.
  void _dateBack(Order order, List<int> minutes) {
    for (var i = 0; i < math.min(minutes.length, order.events.length); i++) {
      final e = order.events[i];
      order.events[i] = OrderEvent(e.kind, now().subtract(Duration(minutes: minutes[i])), who: e.who);
    }
  }

  // ------------------------------------------------------------- couriers

  final List<Courier> couriers = [];
  List<Partner> get partners => Seed.partners;

  /// Which courier the person holding the phone plays.
  String meId = Seed.defaultCourier;

  /// Set while that person plays the dispatcher of a partner company instead.
  String? dispatcherFor;

  /// Everybody who was ever added gets an own number.
  int _added = 0;

  Courier? courier(String? id) => couriers.where((c) => c.id == id).firstOrNull;
  Partner? partner(String? id) => partners.where((p) => p.id == id).firstOrNull;
  Courier get me => courier(meId) ?? couriers.first;

  List<Courier> team(String restaurantId) => couriers.where((c) => c.restaurantId == restaurantId).toList();
  List<Courier> driversOf(String partnerId) => couriers.where((c) => c.partnerId == partnerId).toList();

  /// Name of the restaurant or the company the courier works for.
  String employerOf(Courier c) => partner(c.partnerId)?.name ?? restaurant(c.restaurantId!).name;

  void beCourier(String id) => update(() {
    meId = id;
    dispatcherFor = null;
  });

  void beDispatcher(String partnerId) => update(() => dispatcherFor = partnerId);

  void setOnline(Courier courier, bool online) => update(() {
    if (courier.online == online) return;
    courier
      ..workedBefore = courier.workedAt(now())
      ..online = online
      ..onlineSince = online ? now() : null;
  });

  Courier addToTeam(String restaurantId, {required String name, required Vehicle vehicle, String phone = ''}) {
    final r = restaurant(restaurantId);
    final c = Courier(
      id: 'o-$restaurantId-${_added++}',
      name: name,
      vehicle: vehicle,
      restaurantId: restaurantId,
      position: r.position,
      color: r.color,
      phone: phone,
    )..onlineSince = now();
    couriers.add(c);
    notifyListeners();
    return c;
  }

  void removeFromTeam(Courier courier) {
    if (courier.isPartner || courier.orderId != null) return;
    update(() {
      couriers.remove(courier);
      if (courier.id == meId) meId = Seed.defaultCourier;
    });
  }

  /// The order the courier was offered or is working on.
  Order? jobOf(Courier courier) => order(courier.orderId);

  /// Open questions to a partner company that its dispatcher has to answer.
  List<Order> requestsFor(String partnerId) => orders
      .where((o) => o.partnerId == partnerId && o.courierId == null && o.courierState == CourierState.offered)
      .toList();

  /// Running jobs of a partner company.
  List<Order> jobsFor(String partnerId) =>
      orders.where((o) => o.active && o.partnerId == partnerId && o.courierId != null).toList();

  /// The partner company accepts and picks its driver, who then confirms.
  bool dispatch(Order order, Courier driver) {
    if (order.partnerId == null ||
        order.partnerId != driver.partnerId ||
        order.courierId != null ||
        order.courierState != CourierState.offered ||
        _hurdle(order, driver) != null) {
      return false;
    }
    _ask(order);
    order.courierId = driver.id;
    driver.orderId = order.id;
    notifyListeners();
    return true;
  }

  /// The partner company does not want this order.
  void declineRequest(Order order) {
    final company = partnerOf(order);
    if (company == null || order.courierState != CourierState.offered) return;
    _dropCourier(order);
    order.declinedBy.add(company.id);
    _log(order, OrderEventKind.courierDeclined, company.name);
    notifyListeners();
  }

  void acceptOffer(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.offered) return;
    order.courierState = CourierState.toRestaurant;
    c.ride = _ride(c, restaurant(order.restaurantId).position);
    _log(order, OrderEventKind.courierAccepted, partnerOf(order)?.name ?? c.name);
    notifyListeners();
  }

  /// Own team: the restaurant asks somebody else. Partner: the question goes
  /// back to the company, and the restaurant notices nothing.
  void declineOffer(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.offered) return;
    order.declinedBy.add(c.id);
    if (c.isPartner) {
      _free(c);
      order.courierId = null;
      _ask(order);
    } else {
      _dropCourier(order);
      _log(order, OrderEventKind.courierDeclined, c.name);
    }
    notifyListeners();
  }

  /// The courier cannot do an accepted job after all. Works until the food is
  /// in the bag and has the same result as saying no to the offer.
  void giveBack(Order order) {
    final before =
        order.courierState == CourierState.toRestaurant || order.courierState == CourierState.atRestaurant;
    if (!before || order.kitchen == KitchenState.handedOver) return;
    order.courierState = CourierState.offered;
    declineOffer(order);
  }

  void arriveAtRestaurant(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.toRestaurant) return;
    c
      ..position = restaurant(order.restaurantId).position
      ..ride = null;
    order.courierState = CourierState.atRestaurant;
    _log(order, OrderEventKind.courierAtRestaurant, c.name);
    notifyListeners();
  }

  /// The courier has the food in the bag.
  bool confirmPickup(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.atRestaurant || order.kitchen != KitchenState.ready) {
      return false;
    }
    order
      ..kitchen = KitchenState.handedOver
      ..courierState = CourierState.toCustomer;
    c.ride = _ride(c, order.place.position);
    _log(order, OrderEventKind.pickedUp, c.name);
    notifyListeners();
    return true;
  }

  void arriveAtCustomer(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.toCustomer) return;
    c
      ..position = order.place.position
      ..ride = null;
    order.courierState = CourierState.atCustomer;
    _log(order, OrderEventKind.arrived, c.name);
    notifyListeners();
  }

  /// Too young or no document: the alcohol goes back and is refunded, the rest is handed over.
  void keepAlcohol(Order order) {
    if (order.minAge == 0 || order.alcoholKept || order.courierState != CourierState.atCustomer) return;
    order.alcoholKept = true;
    _log(order, OrderEventKind.alcoholKept, courierOf(order)?.name);
    notifyListeners();
  }

  void confirmDelivered(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.atCustomer) return;
    order
      ..courierState = CourierState.delivered
      ..deliveredAt = now();
    c
      ..jobs += 1
      ..done.add(
        DoneJob(
          at: now(),
          tip: order.tip,
          restaurant: restaurant(order.restaurantId).name,
          meters: order.meters,
        ),
      );
    _free(c);
    _log(order, OrderEventKind.delivered, c.name);
    notifyListeners();
  }

  /// The courier's last seven days, today last.
  List<DayWork> workWeek(Courier c) {
    final random = math.Random(c.id.codeUnits.fold<int>(3, (a, b) => a * 31 + b & 0xFFFFFF));
    final today = now();
    return [
      for (var i = 6; i >= 1; i--)
        () {
          final off = random.nextInt(5) == 0;
          final minutes = off ? 0 : 210 + random.nextInt(260);
          return DayWork(
            day: today.subtract(Duration(days: i)),
            worked: Duration(minutes: minutes),
            jobs: minutes ~/ 26,
            tips: (minutes ~/ 26) * 1.5,
          );
        }(),
      DayWork(
        day: today,
        worked: c.workedAt(today),
        jobs: c.done.length,
        tips: c.done.fold<double>(0, (sum, j) => sum + j.tip),
      ),
    ];
  }

  /// Sample deliveries for the hours before the demo began, so that nobody's
  /// day starts empty. Does nothing for a day that has deliveries already.
  void fillDays() {
    for (final c in couriers) {
      if (c.done.isNotEmpty || c.workedBefore.inMinutes < 30) continue;
      final random = math.Random(c.id.codeUnits.fold<int>(11, (a, b) => a * 31 + b & 0xFFFFFF));
      final from = c.restaurantId == null ? restaurants : [restaurant(c.restaurantId!)];
      for (var minutes = c.workedBefore.inMinutes - 24; minutes > 0; minutes -= 24 + random.nextInt(9)) {
        c.done.add(
          DoneJob(
            at: now().subtract(Duration(minutes: minutes)),
            tip: Pricing.tips[random.nextInt(Pricing.tips.length)],
            restaurant: from[random.nextInt(from.length)].name,
            meters: 900 + random.nextInt(2900).toDouble(),
          ),
        );
      }
    }
  }

  /// Whoever waits far from any house (sample positions can lie in the Rhine)
  /// waits at the nearest address instead.
  void parkCouriers() {
    for (final c in couriers.where((c) => c.ride == null)) {
      final house = geo.nearestAddress(c.position).position;
      if (const Distance().as(LengthUnit.Meter, c.position, house) > 60) c.position = house;
    }
  }

  void _free(Courier c) {
    c
      ..position = c.positionAt(now())
      ..ride = null
      ..orderId = null;
  }

  Duration _rideTime(double meters, Vehicle vehicle) =>
      Duration(seconds: 60 + (meters / 1000 / vehicle.kmh * 3600).round());

  Ride _ride(Courier c, LatLng to) {
    final route = geo.route(c.position, to, car: c.vehicle.isCar);
    final nominal = _rideTime(route.meters, c.vehicle);
    var wall = real(nominal);
    if (demoSpeed > 1 && wall < const Duration(seconds: 8)) wall = const Duration(seconds: 8);
    return Ride(route: route, startedAt: now(), duration: wall, nominal: nominal);
  }

  /// Whoever opens the courier role should land on the job that is going on.
  void _becomeRelevantCourier() {
    if (dispatcherFor != null) return;
    final open = orders.where((o) => o.active && o.courierState != CourierState.none).toList().reversed;
    final job =
        open.where((o) => o.mine).firstOrNull ??
        open.where((o) => o.courierState == CourierState.offered).firstOrNull;
    if (job == null) return;
    // A company that has not decided yet will send whoever is best.
    final id = job.courierId ?? driversFor(job, job.partnerId!).where((d) => d.hurdle == null).firstOrNull?.id;
    if (id != null) meId = id;
  }

  // ----------------------------------------------------------------- time

  /// Moves everything that time alone decides. Called twice a second.
  void tick() {
    final t = now();
    for (final c in couriers) {
      if (!(c.ride?.isDoneAt(t) ?? false)) continue;
      final job = jobOf(c);
      switch (job?.courierState) {
        case CourierState.toRestaurant:
          arriveAtRestaurant(job!);
        case CourierState.toCustomer:
          arriveAtCustomer(job!);
        default:
          c
            ..position = c.ride!.route.points.last
            ..ride = null;
      }
    }
    for (final o in orders) {
      if (o.courierState != CourierState.offered || !t.isAfter(o.offerUntil!)) continue;
      o.courierId == null ? declineRequest(o) : declineOffer(o);
    }
    for (final o in orders) {
      if (!o.needsCourier || o.declinedBy.isEmpty) continue;
      if (t.difference(o.events.last.at) < askAgainAfter) continue;
      if (dispatchOptions(o).any((d) => d.hurdle == null)) continue;
      update(o.declinedBy.clear);
    }
  }
}

/// Gives every widget below it the store and rebuilds them when it changes.
class GryffScope extends InheritedNotifier<GryffStore> {
  const GryffScope({super.key, required GryffStore store, required super.child}) : super(notifier: store);

  static GryffStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GryffScope>()!.notifier!;

  /// For callbacks: the store without listening to it.
  static GryffStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GryffScope>()!.notifier!;
}
