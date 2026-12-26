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

  static const kitchenNotes = ['', '', '', 'No wasabi, please', 'Extra napkins', ''];
  static const courierNotes = ['', '', 'Ring twice', 'Second courtyard', 'Please call, the bell is broken', ''];

  /// Company name shown for the partner car drivers.
  static const fleet = 'City Cars';

  static List<Courier> couriers(List<Restaurant> restaurants) => [
    // Kiatoria's own team.
    Courier(
      id: 'o-luca',
      name: 'Luca',
      vehicle: Vehicle.ebike,
      team: CourierTeam.own,
      restaurantId: defaultRestaurant,
      position: const LatLng(47.5655, 7.5690),
      color: const Color(0xFFA9CCFF),
      phone: '+41 79 000 00 11',
      rating: 4.9,
      jobs: 214,
    ),
    Courier(
      id: 'o-mina',
      name: 'Mina',
      vehicle: Vehicle.scooter,
      team: CourierTeam.own,
      restaurantId: defaultRestaurant,
      position: const LatLng(47.5630, 7.5770),
      color: const Color(0xFFFFB3CC),
      phone: '+41 79 000 00 12',
      rating: 4.8,
      jobs: 131,
    ),
    Courier(
      id: 'o-jonas',
      name: 'Jonas',
      vehicle: Vehicle.bike,
      team: CourierTeam.own,
      restaurantId: defaultRestaurant,
      position: const LatLng(47.5661, 7.5665),
      color: const Color(0xFFC5DB7A),
      phone: '+41 79 000 00 13',
      rating: 4.7,
      jobs: 58,
      online: false,
    ),
    // Partner drivers with cars.
    _partner('p-arben', 'Arben', Vehicle.car, 47.5650, 7.5740, 0xFFF7C548, 4.9, 312, fleet: fleet),
    _partner('p-selin', 'Selin', Vehicle.car, 47.5689, 7.5968, 0xFFCDB7FF, 4.8, 188, fleet: fleet),
    _partner('p-marco', 'Marco', Vehicle.car, 47.5478, 7.5880, 0xFF9BE3E6, 4.7, 241, fleet: fleet),
    _partner('p-elena', 'Elena', Vehicle.car, 47.5560, 7.6060, 0xFFFFC49B, 5.0, 96, fleet: fleet),
    _partner('p-yusuf', 'Yusuf', Vehicle.car, 47.5590, 7.5690, 0xFFA8E6CF, 4.6, 154, fleet: fleet),
    _partner('p-nadia', 'Nadia', Vehicle.car, 47.5735, 7.5890, 0xFFFF9C8A, 4.9, 77, fleet: fleet, online: false),
    // Independent partners on two wheels.
    _partner('p-timo', 'Timo', Vehicle.ebike, 47.5612, 7.5925, 0xFFC5DB7A, 4.9, 420),
    _partner('p-aylin', 'Aylin', Vehicle.ebike, 47.5665, 7.5830, 0xFFFFE08A, 4.8, 265),
    _partner('p-noe', 'Noé', Vehicle.bike, 47.5538, 7.5890, 0xFFA9CCFF, 4.7, 133),
    _partner('p-ravi', 'Ravi', Vehicle.cargo, 47.5580, 7.5985, 0xFFE8B79A, 4.9, 89),
    _partner('p-sofia', 'Sofia', Vehicle.scooter, 47.5700, 7.5800, 0xFFFFB3CC, 4.8, 201),
    // One own rider for every other restaurant.
    for (final (i, r) in restaurants.where((r) => r.id != defaultRestaurant).indexed)
      Courier(
        id: 'o-${r.id}',
        name: const ['Nina', 'Beat', 'Alma', 'Reto', 'Ida', 'Kaan', 'Lea'][i % 7],
        vehicle: const [Vehicle.ebike, Vehicle.bike, Vehicle.scooter][i % 3],
        team: CourierTeam.own,
        restaurantId: r.id,
        position: LatLng(r.position.latitude + 0.0012, r.position.longitude - 0.0015),
        color: r.color,
        phone: '+41 79 000 01 ${(10 + i).toString()}',
        rating: 4.6 + (i % 4) / 10,
        jobs: 40 + i * 13,
      ),
  ];

  static Courier _partner(
    String id,
    String name,
    Vehicle vehicle,
    double lat,
    double lng,
    int color,
    double rating,
    int jobs, {
    String? fleet,
    bool online = true,
  }) => Courier(
    id: id,
    name: name,
    vehicle: vehicle,
    team: CourierTeam.partner,
    fleet: fleet,
    position: LatLng(lat, lng),
    color: Color(color),
    phone: '+41 79 000 02 ${(id.codeUnits.fold(0, (a, b) => a + b) % 90 + 10)}',
    rating: rating,
    jobs: jobs,
    online: online,
  );
}
