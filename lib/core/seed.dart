import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:latlong2/latlong.dart';

import 'format.dart';
import 'geo/basel_geo.dart';
import 'models.dart';

/// Made-up people and places that fill the demo. Nobody here is real.
abstract final class Seed {
  static const customerName = 'Sam Meier';
  static const defaultRestaurant = 'kiatoria';
  static const defaultCourier = 'p-arben';

  static List<Place> places(BaselGeo geo) => [
    _at(geo, 47.5672, 7.5935).copyWith(label: const Txt('Home', 'Zuhause'), hint: '3rd floor, bell "Meier"'),
    _at(geo, 47.5486, 7.5905).copyWith(label: const Txt('Work', 'Arbeit'), hint: 'Reception'),
    _at(geo, 47.5575, 7.6005).copyWith(label: const Txt('Friends', 'Freunde')),
  ];

  static const _spots = [
    (47.5601, 7.5806),
    (47.5634, 7.5722),
    (47.5563, 7.5735),
    (47.5519, 7.5862),
    (47.5541, 7.5979),
    (47.5622, 7.6031),
    (47.5668, 7.6000),
    (47.5702, 7.5921),
    (47.5709, 7.5752),
    (47.5589, 7.5870),
    (47.5472, 7.5760),
    (47.5439, 7.5919),
    (47.5607, 7.6118),
    (47.5658, 7.5831),
  ];

  static Place randomPlace(BaselGeo geo, math.Random random) {
    final (lat, lng) = _spots[random.nextInt(_spots.length)];
    return _at(geo, lat, lng);
  }

  static Place _at(BaselGeo geo, double lat, double lng) {
    final hit = geo.nearestAddress(LatLng(lat, lng));
    return Place(line: hit.line, postcode: hit.postcode, position: hit.position);
  }

  static const customers = [
    'Anna B.',
    'Lukas W.',
    'Meret S.',
    'David O.',
    'Chiara F.',
    'Noah G.',
    'Zoé L.',
    'Emre T.',
    'Laura K.',
    'Simon H.',
    'Priya N.',
    'Jan R.',
  ];

  /// What customers write, in the language they write it in.
  static const kitchenNotes = ['', '', '', 'Bitte ohne Sesam', 'Extra napkins, please', ''];
  static const courierNotes = ['', '', 'Bitte zweimal klingeln', 'Second courtyard', 'Bitte anrufen, Klingel defekt', ''];

  /// Made-up delivery companies. A restaurant books the company, not a driver.
  static const partners = [
    Partner(
      id: 'citycars',
      name: 'City Cars',
      about: Txt('Cars, for long distances and big orders', 'Autos, für weite Wege und grosse Bestellungen'),
      color: Color(0xFFF7C548),
      phone: '+41 61 000 00 20',
    ),
    Partner(
      id: 'rhyvelo',
      name: 'Rhy Velo',
      about: Txt('Bikes, also in the car-free inner city', 'Velos, auch in der autofreien Innenstadt'),
      color: Color(0xFFC5DB7A),
      phone: '+41 61 000 00 30',
    ),
  ];

  static List<Courier> couriers(List<Restaurant> restaurants, DateTime now) => [
    // Kiatoria's own team.
    _own('o-luca', 'Luca', Vehicle.ebike, 47.5655, 7.5690, 0xFFA9CCFF, 214, now),
    _own('o-mina', 'Mina', Vehicle.scooter, 47.5630, 7.5770, 0xFFFFB3CC, 131, now),
    _own('o-jonas', 'Jonas', Vehicle.bike, 47.5661, 7.5665, 0xFFC5DB7A, 58, now, online: false),
    _driver('citycars', 'p-arben', 'Arben', Vehicle.car, 47.5650, 7.5740, 0xFFF7C548, 312, now),
    _driver('citycars', 'p-selin', 'Selin', Vehicle.car, 47.5689, 7.5968, 0xFFCDB7FF, 188, now),
    _driver('citycars', 'p-marco', 'Marco', Vehicle.car, 47.5478, 7.5880, 0xFF9BE3E6, 241, now),
    _driver('citycars', 'p-elena', 'Elena', Vehicle.car, 47.5537, 7.6042, 0xFFFFC49B, 96, now),
    _driver('citycars', 'p-yusuf', 'Yusuf', Vehicle.car, 47.5590, 7.5690, 0xFFA8E6CF, 154, now),
    _driver('citycars', 'p-nadia', 'Nadia', Vehicle.car, 47.5735, 7.5890, 0xFFFF9C8A, 77, now, online: false),
    _driver('rhyvelo', 'p-timo', 'Timo', Vehicle.ebike, 47.5612, 7.5925, 0xFFC5DB7A, 420, now),
    _driver('rhyvelo', 'p-aylin', 'Aylin', Vehicle.ebike, 47.5665, 7.5830, 0xFFFFE08A, 265, now),
    _driver('rhyvelo', 'p-noe', 'Noé', Vehicle.bike, 47.5538, 7.5890, 0xFFA9CCFF, 133, now),
    _driver('rhyvelo', 'p-ravi', 'Ravi', Vehicle.cargo, 47.5580, 7.5985, 0xFFE8B79A, 89, now),
    _driver('rhyvelo', 'p-sofia', 'Sofia', Vehicle.ebike, 47.5700, 7.5800, 0xFFFFB3CC, 201, now, online: false),
    // One rider for every other restaurant.
    for (final (i, r) in restaurants.where((r) => r.id != defaultRestaurant).indexed)
      Courier(
        id: 'o-${r.id}',
        name: const ['Nina', 'Beat', 'Alma', 'Reto', 'Ida', 'Kaan', 'Lea'][i % 7],
        vehicle: const [Vehicle.ebike, Vehicle.bike, Vehicle.ebike][i % 3],
        restaurantId: r.id,
        position: LatLng(r.position.latitude + 0.0012, r.position.longitude - 0.0015),
        color: r.color,
        phone: '+41 79 000 01 ${10 + i}',
        jobs: 40 + i * 13,
        workedBefore: Duration(minutes: 60 + i * 11),
      )..onlineSince = now,
  ];

  static Courier _own(
    String id,
    String name,
    Vehicle vehicle,
    double lat,
    double lng,
    int color,
    int jobs,
    DateTime now, {
    bool online = true,
  }) => _courier(id, name, vehicle, lat, lng, color, jobs, now, online, restaurantId: defaultRestaurant);

  static Courier _driver(
    String partnerId,
    String id,
    String name,
    Vehicle vehicle,
    double lat,
    double lng,
    int color,
    int jobs,
    DateTime now, {
    bool online = true,
  }) => _courier(id, name, vehicle, lat, lng, color, jobs, now, online, partnerId: partnerId);

  static Courier _courier(
    String id,
    String name,
    Vehicle vehicle,
    double lat,
    double lng,
    int color,
    int jobs,
    DateTime now,
    bool online, {
    String? restaurantId,
    String? partnerId,
  }) => Courier(
    id: id,
    name: name,
    vehicle: vehicle,
    restaurantId: restaurantId,
    partnerId: partnerId,
    position: LatLng(lat, lng),
    color: Color(color),
    phone: '+41 79 000 02 ${10 + jobs % 90}',
    jobs: jobs,
    online: online,
    // Between one and about four hours on duty already.
    workedBefore: Duration(minutes: online ? 65 + jobs * 7 % 190 : 0),
  )..onlineSince = online ? now : null;
}
