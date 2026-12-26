# Gryff architecture (MVP mock)

One Flutter app for Android and iOS. No backend yet: everything runs on the phone in `GryffStore`.
The store is the seam. When a real backend comes, its methods become API calls and the screens stay.

Pure Dart packages only (`flutter_map`, `latlong2`), so the iOS build needs no pods. Do not add packages.

## Folders

```
lib/
  main.dart                 start, loads catalog and map data, shows AppShell
  core/
    models.dart             Restaurant, Dish, Basket, Order, Courier ...
    catalog.dart            parses assets/data/catalog.json
    store.dart              GryffStore (ChangeNotifier) and GryffScope (InheritedNotifier)
    demo_director.dart      plays the roles the user is not in, moves time faster
    pricing.dart            fees, VAT, courier pay (placeholder numbers in one place)
    seed.dart               couriers, sample orders, addresses
    geo/basel_geo.dart      street graph, routing, address search
    geo/ride.dart           a vehicle moving along a route
  ui/
    theme.dart              colours, text styles, spacing
    kit.dart                exports every shared widget in ui/kit/
    map/gryff_map.dart      the map widget and its layers
  features/
    shell/                  role picker, demo strip, role switching
    client/  restaurant/  courier/
assets/  plates/ sprites/ map/ data/ brand/ fonts/
tool/    scripts that made the assets (not shipped)
```

A feature folder never imports another feature folder.

## Order life cycle

Two tracks run side by side.

- Kitchen: `waiting` (new, restaurant has not answered) -> `cooking` -> `ready` -> `handedOver`
- Courier: `none` -> `offered` -> `toRestaurant` -> `atRestaurant` -> `toCustomer` -> `atCustomer` -> `delivered`

`Order.phase` folds both into what the customer sees:
`placed, preparing, onTheWay, arrived, delivered, readyForPickup, pickedUp, declined, cancelled`.

The restaurant operator decides by hand who delivers: they **offer** the job to one courier
(own team or partner) and that courier accepts or declines. Nobody is assigned without accepting.

## Demo mode

The person holding the phone plays one role at a time. `DemoDirector` plays the other two after short delays
(switch: `store.autopilot`). Cooking and riding run `store.demoSpeed` times faster than the minutes on screen (default 12).

## Catalog format (`assets/data/catalog.json`)

```json
{"restaurants": [{
  "id": "kiatoria", "name": "Kiatoria", "real": true,
  "cuisine": {"en": "Sushi and sushi burgers", "de": "Sushi und Sushi-Burger"},
  "categories": ["sushi", "burger"],
  "blurb": {"en": "One sentence.", "de": "Ein Satz."},
  "address": "Flughafenstrasse 31, 4056 Basel", "district": "St. Johann",
  "lat": 47.0, "lng": 7.0, "carFreeZone": false,
  "color": "#FF9C8A",
  "rating": 4.8, "ratingCount": 172, "priceLevel": 2, "prepMinutes": 20,
  "minOrder": 20.0, "hours": "11:30-14:00, 17:30-22:00",
  "heroPlates": ["kiatoria_a", "kiatoria_b", "kiatoria_c"],
  "menu": [{
    "id": "rolls", "name": {"en": "Rolls", "de": "Rollen"},
    "items": [{
      "id": "kiatoria_a", "name": {"en": "", "de": ""}, "desc": {"en": "", "de": ""},
      "price": 16.5, "image": "kiatoria_a", "popular": true,
      "tags": ["vegetarian", "vegan", "spicy", "new"],
      "allergens": ["fish", "soy"],
      "origin": {"en": "Salmon: Norway", "de": "Lachs: Norwegen"},
      "alcohol": 0,
      "options": [{"id": "size", "name": {"en": "Size", "de": "Grösse"}, "min": 1, "max": 1,
                   "choices": [{"id": "6", "name": {"en": "6 pieces", "de": "6 Stück"}, "price": 0}]}]
    }]
  }]
}]}
```

- `categories` come from: sushi, pizza, burger, kebab, curry, thai, vietnamese, bowl, swiss, mexican, mezze, pasta, ramen, vegan, sweet.
- `allergens` codes: gluten, crustaceans, egg, fish, peanuts, soy, milk, nuts, celery, mustard, sesame, sulphites, lupin, molluscs. `null` means the restaurant has not stated them, `[]` means none.
- `alcohol` is the minimum age: 0, 16 or 18.
- `image` is the file name in `assets/plates/` without `.webp`, or `null`.
- `heroPlates`: three image names for the card.

## Plates and sprites

`assets/plates/<image>.webp`: 720 x 720, transparent, one round plate seen from straight above, touching the edges.
`assets/sprites/<vehicle>.webp`: seen from above, nose pointing up (north), transparent, 240 px on the long side:
`bike`, `ebike`, `cargo`, `scooter`, `car`. Plus `role_customer`, `role_restaurant`, `role_courier` (720 px) for the role picker.

## Map

`assets/map/light/{z}_{x}_{y}.webp` and `assets/map/dark/...`: zoom 12 to 16, 768 px for a 256 px tile.
Bounding box: west 7.545, south 47.528, east 7.640, north 47.592.

```dart
// lib/core/geo/basel_geo.dart
class BaselGeo {
  static const LatLng center = LatLng(47.5596, 7.5922);
  static final LatLngBounds bounds;
  static Future<BaselGeo> load(AssetBundle bundle);
  RoutePath route(LatLng from, LatLng to, {required bool car}); // never throws; straight line as last resort
  List<AddressHit> searchAddress(String query, {int limit = 8});
  AddressHit nearestAddress(LatLng point);
  bool inCarFreeZone(LatLng point);
}
class RoutePath { final List<LatLng> points; final double meters; final List<RouteStep> steps; }
class RouteStep { final String street; final double meters; final int firstPoint; final double turn; } // turn in degrees, + is right
class AddressHit { final String street; final String number; final String postcode; final LatLng position; String get line; }

// lib/core/geo/ride.dart: a vehicle moving along a route, position is a pure function of time
class Ride {
  Ride({required RoutePath route, required DateTime startedAt, required Duration duration, required Duration nominal});
  final RoutePath route; final DateTime startedAt; final Duration duration; final Duration nominal;
  double progressAt(DateTime now);        // 0..1, eased at both ends
  LatLng positionAt(DateTime now);
  double headingAt(DateTime now);         // degrees, 0 is north, clockwise, smoothed over corners
  Duration nominalLeft(DateTime now);     // the minutes people see
  double metersLeft(DateTime now);
  bool isDoneAt(DateTime now);
  List<LatLng> pathLeft(DateTime now);
  RouteStep? stepAt(DateTime now); RouteStep? nextStepAt(DateTime now); double metersToNextStep(DateTime now);
}

// lib/ui/map/gryff_map.dart
class GryffMap extends StatelessWidget {
  const GryffMap({super.key, this.controller, this.dark = false, this.center, this.zoom = 14.5,
    this.fit, this.fitPadding = const EdgeInsets.all(48), this.interactive = true,
    this.layers = const [], this.onTap, this.onMove, this.onReady, this.attributionPadding = EdgeInsets.zero});
}
class RouteLayer extends StatelessWidget { const RouteLayer({super.key, required this.points, this.dark = false, this.faded = false}); }
class RideLayer extends StatefulWidget { // own Ticker: draws the path left and the gliding, turning vehicle
  const RideLayer({super.key, required this.ride, required this.vehicleAsset, this.dark = false, this.vehicleSize = 56, this.showPath = true});
}
class PinLayer extends StatelessWidget { const PinLayer({super.key, required this.pins}); }
class MapPin { const MapPin({required this.point, required this.child, this.size = const Size(48, 56), this.alignment = Alignment.topCenter}); }
```

## Conventions

- Strings: `context.tr('English', 'Deutsch')`. Catalog texts: `item.name.of(context)`.
- State: read with `GryffScope.of(context)`, act by calling a store method. No other global state.
- Money and minutes: `chf(24.5)`, `minutesLabel(context, d)`, `metersLabel(m)` from `core/format.dart`.
- Tests: `flutter test`. Screens are checked by eye with `test/shots/` (see its README), which writes PNG files to `build/shots/`.
- Run `flutter analyze` before you finish. Zero warnings.

## Shell

`lib/main.dart` loads the catalog and the map data while the splash screen is up, starts the `DemoDirector`
and shows `AppShell`. The shell gives every role its own theme and its own `Navigator`, keeps opened roles
alive, and lies a slim strip on top to change sides.

- Entry widgets: `ClientApp`, `RestaurantApp`, `CourierApp` in `lib/features/<role>/<role>_app.dart`.
- `openDemoSettings(context)` in `lib/features/shell/demo_settings.dart` opens the demo settings from anywhere.
  Every role's profile has a row for it, so that a hidden strip can come back.

## Time in the demo

Minutes on screen are nominal, time itself runs `demoSpeed` times faster. So show **minutes left**
(`store.etaOf`, `order.cookLeftAt`), never a clock time in the future: the phone's clock does not run faster.
Times in the past (`order.events`) are fine. Offers to couriers count in real seconds.

## Who decides who delivers

The operator chooses by hand, for every order, between two very different things:

| | Own courier | Partner company |
|---|---|---|
| The operator picks | a person | a company, never one of its drivers |
| Store | `offer(order, courier)` | `request(order, partner)` |
| Then | the courier accepts or declines | the company's dispatcher accepts and picks a driver with `dispatch(order, driver)`, or uses `declineRequest(order)`; the driver confirms with `acceptOffer` |
| If the driver says no | the order is free again | the question goes back to the company, the restaurant notices nothing |
| Costs | nothing extra | a fixed price per zone, `Pricing.partnerPrice` |

This is not a matter of taste. Swiss courts have treated firms whose staff worked through somebody else's
app as staff leasing that needs a permit, so a partner has to act as an independent transport company.
Do not add automatic assignment, ratings of people, or counters for declined jobs.

`dispatchOptions(order)` returns everybody who can be asked, with time, price and a `Hurdle` when it is not
possible right now: off duty, busy, declined, or a motor vehicle in the car-free inner city outside
Monday to Saturday, 5 to 11. When nobody is left to ask, those who said no can be asked again after 30 seconds
(`GryffStore.askAgainAfter`), so that no order is stuck.

A person in the courier role plays a courier (`beCourier`) or the dispatcher of a partner company
(`beDispatcher`). `DemoDirector` plays everybody else.

## Before real use: partner companies get their own app

**Precondition for production, not for the demo.** The demo stays one app that holds all roles. Before a partner
company makes its first real, paid delivery, both of these must be true:

1. The partner's dispatcher and drivers work in the partner's own app, which the partner orders, pays for and runs.
   Its drivers never open Gryff.
2. The labour office of Basel-Stadt (AWA) has confirmed the setup in writing, live map included, and has said
   what the federal rules of summer 2026 on staff leasing to taxi and food platforms require.

| Crosses between the two apps | Never crosses |
|---|---|
| to the partner: pick-up, drop-off, time the food is ready, agreed price | orders from Gryff to a driver |
| to Gryff: accepted or declined, the partner's own times, picked up, delivered, problem | the driver's name, chat, calls, ratings |
| to Gryff: the car's position, only from pick-up to drop-off, never stored | the route driven, positions before or after |

The demo does not follow this yet. For partner deliveries it still has the driver's screens inside Gryff, shows the
driver's first name, offers chat and call buttons, asks for delivery stars, shows the restaurant the car before
pick-up, and works out the minutes itself. Own couriers of a restaurant are not affected.
