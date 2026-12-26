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

/// One line in the "Who delivers?" list.
class CourierOption {
  const CourierOption({
    required this.courier,
    required this.eta,
    required this.meters,
    required this.price,
    required this.available,
    required this.declined,
  });

  final Courier courier;

  /// Time until the courier reaches the restaurant.
  final Duration eta;
  final double meters;

  /// What the restaurant pays for this delivery. Zero for its own team.
  final double price;
  final bool available;

  /// Already said no to this order.
  final bool declined;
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

  void _begin() {
    places
      ..clear()
      ..addAll(Seed.places(geo));
    address = places.first;
    couriers
      ..clear()
      ..addAll(Seed.couriers(restaurants));
    orders.clear();
    basket.clear();
    basketRestaurantId = null;
    favourites.clear();
    closed.clear();
    soldOut.clear();
    busyMinutes.clear();
    _prices.clear();
    _boards.clear();
    favouritePartners
      ..clear()
      ..addAll({'p-arben', 'p-timo'});
    operatorRestaurantId = Seed.defaultRestaurant;
    meId = Seed.defaultCourier;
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
      orders.where((o) => o.courierState == CourierState.offered && (o.courierId == meId || !autopilot)).length,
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

  void rate(Order order, {int? food, int? courier}) => update(() {
    order.foodStars = food ?? order.foodStars;
    order.courierStars = courier ?? order.courierStars;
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

  void _log(Order order, OrderEventKind kind, [Courier? courier]) =>
      order.events.add(OrderEvent(kind, now(), courier: courier?.name));

  /// An order from a made-up customer.
  Order spawnOrder(String restaurantId, {DateTime? placedAt}) {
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
    final order = _newOrder(
      r,
      lines: lines,
      customer: Seed.customers[_random.nextInt(Seed.customers.length)],
      place: Seed.randomPlace(geo, _random),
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

  /// Oldest first.
  List<Order> ordersOf(String restaurantId) =>
      orders.where((o) => o.restaurantId == restaurantId).toList();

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

  /// Everybody who could deliver this order, own team first, quickest first.
  List<CourierOption> courierOptions(Order order) {
    final r = restaurant(order.restaurantId);
    final t = now();
    final list = [
      for (final c in couriers)
        if (c.isPartner || c.restaurantId == r.id)
          () {
            final meters = metersBetween(c.positionAt(t), r.position);
            return CourierOption(
              courier: c,
              eta: _rideTime(meters, c.vehicle),
              meters: meters,
              price: c.isPartner ? Pricing.partnerPrice(order.meters) : 0,
              available: c.free,
              declined: order.declinedBy.contains(c.id),
            );
          }(),
    ];
    int rank(CourierOption o) => (o.courier.isPartner ? 4 : 0) + (o.available ? 0 : 2) + (o.declined ? 1 : 0);
    list.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.eta.compareTo(b.eta));
    return list;
  }

  /// Asks one courier. They accept or decline.
  bool offer(Order order, Courier courier) {
    if (!order.needsCourier || order.kitchen == KitchenState.waiting || !courier.free) return false;
    order
      ..courierId = courier.id
      ..courierState = CourierState.offered
      ..offeredAt = now()
      ..offerUntil = now().add(offerTime);
    courier.orderId = order.id;
    _log(order, OrderEventKind.offered, courier);
    notifyListeners();
    return true;
  }

  /// Takes the job back while the food is still in the restaurant.
  void releaseCourier(Order order) {
    final c = courierOf(order);
    if (c == null || order.kitchen == KitchenState.handedOver) return;
    _free(c);
    order
      ..courierId = null
      ..courierState = CourierState.none;
    notifyListeners();
  }

  void toggleFavouritePartner(String courierId) => update(
    () => favouritePartners.contains(courierId)
        ? favouritePartners.remove(courierId)
        : favouritePartners.add(courierId),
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
        sales: done.fold<double>(0, (sum, o) => sum + o.subtotal),
        byPartners: done.where((o) => courierOf(o)?.isPartner ?? false).length,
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
      final c = (minutes.isEven ? partners : team(restaurantId)).firstOrNull;
      o
        ..kitchen = KitchenState.handedOver
        ..courierState = CourierState.delivered
        ..courierId = c?.id
        ..acceptedAt = ago(minutes - 1)
        ..readyAt = ago(minutes - 19)
        ..deliveredAt = ago(minutes - 31);
      o.events
        ..add(OrderEvent(OrderEventKind.accepted, ago(minutes - 1)))
        ..add(OrderEvent(OrderEventKind.ready, ago(minutes - 19)))
        ..add(OrderEvent(OrderEventKind.pickedUp, ago(minutes - 21), courier: c?.name))
        ..add(OrderEvent(OrderEventKind.delivered, ago(minutes - 31), courier: c?.name));
    }
    void send(Order o, String courierId) {
      final c = courier(courierId);
      if (c != null && c.free) {
        offer(o, c);
        acceptOffer(o);
      }
    }

    final riding = spawnOrder(restaurantId, placedAt: ago(26));
    accept(riding, 18);
    markReady(riding);
    send(riding, 'p-aylin');
    if (riding.courierState == CourierState.toRestaurant) {
      arriveAtRestaurant(riding);
      confirmPickup(riding);
    }
    accept(spawnOrder(restaurantId, placedAt: ago(4)), 20);
    final fetched = spawnOrder(restaurantId, placedAt: ago(9));
    accept(fetched, 15);
    send(fetched, 'p-yusuf');
    spawnOrder(restaurantId);
  }

  // ------------------------------------------------------------- couriers

  final List<Courier> couriers = [];
  String meId = Seed.defaultCourier;

  Courier? courier(String? id) => couriers.where((c) => c.id == id).firstOrNull;
  Courier get me => courier(meId) ?? couriers.first;

  List<Courier> team(String restaurantId) =>
      couriers.where((c) => !c.isPartner && c.restaurantId == restaurantId).toList();
  List<Courier> get partners => couriers.where((c) => c.isPartner).toList();

  void beCourier(String id) => update(() => meId = id);

  void setOnline(Courier courier, bool online) => update(() => courier.online = online);

  Courier addToTeam(String restaurantId, {required String name, required Vehicle vehicle, String phone = ''}) {
    final r = restaurant(restaurantId);
    final c = Courier(
      id: 'o-$restaurantId-${couriers.length}',
      name: name,
      vehicle: vehicle,
      team: CourierTeam.own,
      restaurantId: restaurantId,
      position: r.position,
      color: r.color,
      phone: phone,
      rating: 5,
    );
    couriers.add(c);
    notifyListeners();
    return c;
  }

  void removeFromTeam(Courier courier) {
    if (courier.isPartner || courier.orderId != null) return;
    update(() => couriers.remove(courier));
  }

  /// The order the courier was offered or is working on.
  Order? jobOf(Courier courier) => order(courier.orderId);

  void acceptOffer(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.offered) return;
    order.courierState = CourierState.toRestaurant;
    c.ride = _ride(c, restaurant(order.restaurantId).position);
    _log(order, OrderEventKind.courierAccepted, c);
    notifyListeners();
  }

  void declineOffer(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.offered) return;
    _free(c);
    order
      ..declinedBy.add(c.id)
      ..courierId = null
      ..courierState = CourierState.none;
    _log(order, OrderEventKind.courierDeclined, c);
    notifyListeners();
  }

  void arriveAtRestaurant(Order order) {
    final c = courierOf(order);
    if (c == null || order.courierState != CourierState.toRestaurant) return;
    c
      ..position = restaurant(order.restaurantId).position
      ..ride = null;
    order.courierState = CourierState.atRestaurant;
    _log(order, OrderEventKind.courierAtRestaurant, c);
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
    _log(order, OrderEventKind.pickedUp, c);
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
    _log(order, OrderEventKind.arrived, c);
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
      ..earnings.add(
        Earning(
          at: now(),
          pay: c.isPartner ? Pricing.partnerPay(order.meters) : 0,
          tip: order.tip,
          restaurant: restaurant(order.restaurantId).name,
          meters: order.meters,
        ),
      );
    _free(c);
    _log(order, OrderEventKind.delivered, c);
    notifyListeners();
  }

  /// What the courier earned on the last seven days, today last.
  List<double> weekPay(Courier c) {
    final random = math.Random(c.id.codeUnits.fold<int>(3, (a, b) => a * 31 + b & 0xFFFFFF));
    return [
      for (var i = 0; i < 6; i++) random.nextInt(6) == 0 ? 0 : 60.0 + random.nextInt(90),
      c.earnings.fold<double>(0, (sum, e) => sum + e.pay + e.tip),
    ];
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
    final open = orders.where((o) => o.active && o.courierId != null).toList().reversed;
    final job =
        open.where((o) => o.mine).firstOrNull ??
        open.where((o) => o.courierState == CourierState.offered).firstOrNull;
    if (job != null) meId = job.courierId!;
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
      if (o.courierState == CourierState.offered && t.isAfter(o.offerUntil!)) declineOffer(o);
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
