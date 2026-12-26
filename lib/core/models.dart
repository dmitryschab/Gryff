import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import 'format.dart';
import 'geo/ride.dart';
import 'pricing.dart';

enum AppRole { customer, restaurant, courier }

/// Names match the sprite files in assets/sprites/.
enum Vehicle {
  bike(15),
  ebike(19),
  cargo(16),
  scooter(23),
  car(21);

  const Vehicle(this.kmh);

  /// Average speed through the city, stops included.
  final double kmh;

  bool get isCar => this == car;
  String get asset => 'assets/sprites/$name.webp';

  String label(BuildContext context) => switch (this) {
    bike => context.tr('Bike', 'Velo'),
    ebike => context.tr('E-bike', 'E-Bike'),
    cargo => context.tr('Cargo bike', 'Cargovelo'),
    scooter => context.tr('Scooter', 'Roller'),
    car => context.tr('Car', 'Auto'),
  };
}

// ---------------------------------------------------------------- catalog

class Choice {
  const Choice({required this.id, required this.name, required this.price});

  final String id;
  final Txt name;
  final double price;
}

class OptionGroup {
  const OptionGroup({
    required this.id,
    required this.name,
    required this.min,
    required this.max,
    required this.choices,
  });

  final String id;
  final Txt name;
  final int min;
  final int max;
  final List<Choice> choices;

  bool get required => min > 0;
  bool get single => max == 1;
}

class Dish {
  const Dish({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.desc,
    required this.price,
    this.image,
    this.popular = false,
    this.tags = const [],
    this.allergens,
    this.origin,
    this.alcohol = 0,
    this.options = const [],
  });

  final String id;
  final String restaurantId;
  final Txt name;
  final Txt desc;
  final double price;

  /// File name in assets/plates/ without the ending.
  final String? image;
  final bool popular;
  final List<String> tags;

  /// `null` means the restaurant has not stated them yet.
  final List<String>? allergens;
  final Txt? origin;

  /// Minimum age: 0, 16 or 18.
  final int alcohol;
  final List<OptionGroup> options;
}

class MenuSection {
  const MenuSection({required this.id, required this.name, required this.dishes});

  final String id;
  final Txt name;
  final List<Dish> dishes;
}

class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    required this.real,
    required this.cuisine,
    required this.categories,
    required this.blurb,
    required this.address,
    required this.district,
    required this.position,
    required this.carFreeZone,
    required this.color,
    required this.rating,
    required this.ratingCount,
    required this.priceLevel,
    required this.prepMinutes,
    required this.minOrder,
    required this.hours,
    required this.heroPlates,
    required this.menu,
  });

  final String id;
  final String name;

  /// False for the made-up placeholder restaurants.
  final bool real;
  final Txt cuisine;
  final List<String> categories;
  final Txt blurb;
  final String address;
  final String district;
  final LatLng position;

  /// Inside the car-free inner city: cars cannot drive to the door.
  final bool carFreeZone;

  /// Plate colour, the restaurant's own colour in the app.
  final Color color;
  final double rating;
  final int ratingCount;
  final int priceLevel;
  final int prepMinutes;
  final double minOrder;
  final String? hours;
  final List<String> heroPlates;
  final List<MenuSection> menu;

  Iterable<Dish> get dishes => menu.expand((s) => s.dishes);
}

// ------------------------------------------------------- basket and places

/// One dish with its options, in the basket or in an order.
class Line {
  const Line({
    required this.dish,
    required this.unitPrice,
    this.picks = const [],
    this.quantity = 1,
    this.note = '',
  });

  final Dish dish;

  /// Dish plus options at the time it was added.
  final double unitPrice;
  final List<Choice> picks;
  final int quantity;
  final String note;

  double get total => unitPrice * quantity;

  bool sameAs(Line other) =>
      dish.id == other.dish.id &&
      note == other.note &&
      picks.map((p) => p.id).join(',') == other.picks.map((p) => p.id).join(',');

  Line copyWith({int? quantity}) => Line(
    dish: dish,
    unitPrice: unitPrice,
    picks: picks,
    quantity: quantity ?? this.quantity,
    note: note,
  );
}

/// A delivery address.
class Place {
  const Place({
    required this.line,
    required this.postcode,
    required this.position,
    this.label,
    this.hint = '',
  });

  /// Street and number.
  final String line;
  final String postcode;
  final LatLng position;

  /// "Home", "Work" ...
  final Txt? label;

  /// Floor, door code, name on the bell.
  final String hint;

  Place copyWith({Txt? label, String? hint}) => Place(
    line: line,
    postcode: postcode,
    position: position,
    label: label ?? this.label,
    hint: hint ?? this.hint,
  );
}

// ---------------------------------------------------------------- couriers

enum CourierTeam { own, partner }

class Earning {
  const Earning({
    required this.at,
    required this.pay,
    required this.tip,
    required this.restaurant,
    required this.meters,
  });

  final DateTime at;
  final double pay;
  final double tip;
  final String restaurant;
  final double meters;
}

class Courier {
  Courier({
    required this.id,
    required this.name,
    required this.vehicle,
    required this.team,
    required this.position,
    required this.color,
    this.restaurantId,
    this.fleet,
    this.phone = '',
    this.rating = 4.8,
    this.jobs = 0,
    this.online = true,
  });

  final String id;
  String name;
  Vehicle vehicle;
  final CourierTeam team;

  /// Only for [CourierTeam.own].
  final String? restaurantId;

  /// Company the partner drives for, `null` for an independent one.
  final String? fleet;
  String phone;
  double rating;
  int jobs;
  bool online;
  final Color color;

  /// Last known place when not riding.
  LatLng position;
  Ride? ride;

  /// The order this courier was offered or is working on.
  String? orderId;
  final List<Earning> earnings = [];

  bool get isPartner => team == CourierTeam.partner;
  bool get free => online && orderId == null;
  String get initials => name.isEmpty ? '?' : name.characters.first;

  LatLng positionAt(DateTime now) => ride?.positionAt(now) ?? position;
}

// ------------------------------------------------------------------ orders

enum KitchenState { waiting, cooking, ready, handedOver }

enum CourierState { none, offered, toRestaurant, atRestaurant, toCustomer, atCustomer, delivered }

enum OrderEnd { open, declined, cancelled }

/// What the customer sees.
enum OrderPhase {
  placed,
  preparing,
  onTheWay,
  arrived,
  delivered,
  readyForPickup,
  pickedUp,
  declined,
  cancelled,
}

enum PayWith {
  twint,
  card,
  applePay,
  googlePay,
  cash;

  String label(BuildContext context) => switch (this) {
    twint => 'TWINT',
    card => context.tr('Card', 'Karte'),
    applePay => 'Apple Pay',
    googlePay => 'Google Pay',
    cash => context.tr('Cash', 'Bar'),
  };
}

enum OrderEventKind {
  placed,
  accepted,
  offered,
  courierAccepted,
  courierDeclined,
  ready,
  courierAtRestaurant,
  pickedUp,
  arrived,
  delivered,
  declined,
  cancelled,
}

class OrderEvent {
  const OrderEvent(this.kind, this.at, {this.courier});

  final OrderEventKind kind;
  final DateTime at;

  /// Name of the courier it is about.
  final String? courier;
}

class Order {
  Order({
    required this.id,
    required this.number,
    required this.restaurantId,
    required this.lines,
    required this.customer,
    required this.place,
    required this.placedAt,
    required this.prepMinutes,
    required this.rideGuess,
    required this.meters,
    this.phone = '+41 79 000 00 00',
    this.mine = false,
    this.pickup = false,
    this.deliveryFee = 0,
    this.smallOrderFee = 0,
    this.tip = 0,
    this.pay = PayWith.twint,
    this.leaveAtDoor = false,
    this.kitchenNote = '',
    this.courierNote = '',
  });

  final String id;

  /// Short number people say out loud, e.g. "418".
  final String number;
  final String restaurantId;
  final List<Line> lines;
  final String customer;
  final String phone;
  final Place place;
  final DateTime placedAt;

  /// Placed by the person holding the phone.
  final bool mine;

  /// The customer collects it at the restaurant.
  final bool pickup;
  final double deliveryFee;
  final double smallOrderFee;
  final double tip;
  final PayWith pay;
  final bool leaveAtDoor;
  final String kitchenNote;
  final String courierNote;

  /// Street distance from the restaurant to the customer.
  final double meters;

  /// Expected ride from the restaurant to the customer.
  final Duration rideGuess;

  KitchenState kitchen = KitchenState.waiting;
  CourierState courierState = CourierState.none;
  OrderEnd end = OrderEnd.open;
  Txt? endReason;

  int prepMinutes;
  DateTime? acceptedAt;

  /// When cooking should be finished, on the demo clock.
  DateTime? readyDue;
  DateTime? readyAt;
  DateTime? deliveredAt;

  String? courierId;
  DateTime? offeredAt;
  DateTime? offerUntil;
  final Set<String> declinedBy = {};
  final List<OrderEvent> events = [];

  int? foodStars;
  int? courierStars;

  double get subtotal => lines.fold(0, (sum, l) => sum + l.total);
  double get total => subtotal + deliveryFee + smallOrderFee + tip;
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);

  /// Highest minimum age of all lines: 0, 16 or 18.
  int get minAge => lines.fold(0, (age, l) => l.dish.alcohol > age ? l.dish.alcohol : age);

  /// VAT that is already inside the prices, per rate.
  Map<double, double> get vatIncluded => Pricing.vatIncluded(this);

  OrderPhase get phase {
    if (end == OrderEnd.declined) return OrderPhase.declined;
    if (end == OrderEnd.cancelled) return OrderPhase.cancelled;
    if (deliveredAt != null) return pickup ? OrderPhase.pickedUp : OrderPhase.delivered;
    if (kitchen == KitchenState.waiting) return OrderPhase.placed;
    if (pickup) {
      return kitchen == KitchenState.ready ? OrderPhase.readyForPickup : OrderPhase.preparing;
    }
    return switch (courierState) {
      CourierState.toCustomer => OrderPhase.onTheWay,
      CourierState.atCustomer => OrderPhase.arrived,
      _ => OrderPhase.preparing,
    };
  }

  /// Still needs somebody to do something.
  bool get active => end == OrderEnd.open && deliveredAt == null;
  bool get needsCourier => active && !pickup && courierState == CourierState.none;

  /// 0 to 1 while cooking.
  double cookedAt(DateTime now) {
    final from = acceptedAt, to = readyDue;
    if (kitchen == KitchenState.waiting || from == null || to == null) return 0;
    if (kitchen != KitchenState.cooking) return 1;
    final all = to.difference(from).inMilliseconds;
    if (all <= 0) return 1;
    return (now.difference(from).inMilliseconds / all).clamp(0.0, 1.0);
  }

  /// Cooking time left in the minutes people see.
  Duration cookLeftAt(DateTime now) =>
      Duration(seconds: (prepMinutes * 60 * (1 - cookedAt(now))).round());

  /// Time until the food is with the customer, in the minutes people see.
  Duration etaAt(DateTime now, {Ride? ride}) {
    switch (phase) {
      case OrderPhase.placed:
      case OrderPhase.preparing:
        final cook = cookLeftAt(now);
        if (pickup) return cook;
        final coming = switch (courierState) {
          CourierState.toRestaurant => ride?.nominalLeft(now) ?? Duration.zero,
          CourierState.atRestaurant => Duration.zero,
          _ => const Duration(minutes: 3),
        };
        return (cook > coming ? cook : coming) + rideGuess;
      case OrderPhase.onTheWay:
        return ride?.nominalLeft(now) ?? rideGuess;
      default:
        return Duration.zero;
    }
  }
}
