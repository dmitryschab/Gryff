import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:latlong2/latlong.dart';

import 'disk_bundle.dart';

const barfuesserplatz = LatLng(47.5546, 7.5896);
const centralbahnplatz = LatLng(47.5478, 7.5898);
const wettsteinplatz = LatLng(47.5594, 7.6000);
const kannenfeldplatz = LatLng(47.5652, 7.5700);

void main() {
  late BaselGeo geo;
  late LatLng kiatoria;

  setUpAll(() async {
    geo = await BaselGeo.load(DiskBundle());
    kiatoria = geo.searchAddress('Erlenstrasse 59').first.position;
  });

  group('routes from Kiatoria', () {
    // Metres on the street: the shortest and longest that make sense.
    const places = {
      'Barfüsserplatz': (barfuesserplatz, 2200, 3200),
      'Centralbahnplatz': (centralbahnplatz, 2900, 3900),
      'Wettsteinplatz': (wettsteinplatz, 1200, 2000),
      'Kannenfeldplatz': (kannenfeldplatz, 2700, 3600),
    };
    for (final MapEntry(key: name, value: (place, low, high)) in places.entries) {
      for (final car in [false, true]) {
        test('$name by ${car ? 'car' : 'bike'}', () {
          final r = geo.route(kiatoria, place, car: car);
          expect(r.meters, inInclusiveRange(low, high));
          expect(r.points.first, kiatoria);
          expect(r.points.last, place);
          var sum = 0.0;
          for (var i = 1; i < r.points.length; i++) {
            final piece = metersBetween(r.points[i - 1], r.points[i]);
            expect(piece, lessThan(400), reason: 'no jumps');
            sum += piece;
          }
          expect(sum, closeTo(r.meters, 0.01));
          expect(r.steps.fold(0.0, (s, e) => s + e.meters), closeTo(r.meters, 0.01));
          expect(r.steps.first.street, 'Erlenstrasse');
          expect(r.steps.first.firstPoint, 0);
          for (final step in r.steps) {
            expect(step.turn, inInclusiveRange(-180, 180));
          }
        });
      }
    }

    test('crosses the Rhine on a bridge', () {
      final streets = geo.route(kiatoria, barfuesserplatz, car: true).steps.map((s) => s.street);
      expect(streets, contains('Wettsteinbrücke'));
    });

    test('takes less than 40 ms across the town', () {
      geo.route(kiatoria, kannenfeldplatz, car: true);
      final watch = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        geo.route(const LatLng(47.590, 7.590), const LatLng(47.530, 7.585), car: i.isEven);
      }
      expect(watch.elapsedMilliseconds / 10, lessThan(40));
    });
  });

  test('cars follow a one-way street, bikes may be allowed against it', () {
    // Rheinfelderstrasse runs north, "bicycles excepted".
    const south = LatLng(47.5592, 7.5999), north = LatLng(47.5605, 7.5988);
    final straight = metersBetween(south, north);
    expect(geo.route(south, north, car: true).meters, lessThan(straight * 1.2));
    expect(geo.route(north, south, car: true).meters, greaterThan(straight * 1.8));
    expect(geo.route(north, south, car: false).meters, lessThan(straight * 1.2));
  });

  test('cars stay out of the car-free inner city, bikes ride through', () {
    const rheingasse = LatLng(47.5605, 7.5915), spalenberg = LatLng(47.5572, 7.5853);
    final car = geo.route(rheingasse, spalenberg, car: true);
    final bike = geo.route(rheingasse, spalenberg, car: false);
    expect(car.points.skip(2).take(car.points.length - 4).where(geo.inCarFreeZone).length,
        lessThan(car.points.length * 0.1));
    expect(bike.meters, lessThan(car.meters));
  });

  test('turns are positive to the right', () {
    final r = geo.route(kiatoria, wettsteinplatz, car: false);
    final left = r.steps.firstWhere((s) => s.street == 'Mattenstrasse');
    final right = r.steps.firstWhere((s) => s.street == 'Wettsteinallee');
    expect(left.turn, closeTo(-90, 25));
    expect(right.turn, closeTo(90, 25));
  });

  test('never throws', () {
    final far = geo.route(kiatoria, const LatLng(47, 7), car: true);
    expect(far.points, [kiatoria, const LatLng(47, 7)]);
    expect(far.steps, hasLength(1));
    for (final car in [false, true]) {
      final none = geo.route(kiatoria, kiatoria, car: car);
      expect(none.points.length, greaterThanOrEqualTo(2));
      final near = geo.route(kiatoria, LatLng(kiatoria.latitude, kiatoria.longitude + 0.0003), car: car);
      expect(near.meters, lessThan(120));
    }
  });

  test('every corner of the box has a way to the centre', () {
    for (var lat = 47.530; lat < 47.592; lat += 0.006) {
      for (var lng = 7.547; lng < 7.640; lng += 0.009) {
        for (final car in [false, true]) {
          final p = LatLng(lat, lng);
          expect(geo.route(BaselGeo.center, p, car: car).points.length, greaterThan(2));
          expect(geo.route(p, BaselGeo.center, car: car).points.length, greaterThan(2));
        }
      }
    }
  });

  group('addresses', () {
    String first(String query) {
      final hits = geo.searchAddress(query);
      return hits.isEmpty ? '' : '${hits.first.line}, ${hits.first.postcode} ${hits.first.town}';
    }

    test('finds Kiatoria however it is typed', () {
      for (final q in [
        'Erlenstrasse 59',
        'erlenstr. 59',
        'ERLENSTR 59',
        'erlenstr59',
        'Erlenstrasse 59, 4058 Basel',
        '  erlenstraße   59',
        'erlenstrase 59',
      ]) {
        expect(first(q), 'Erlenstrasse 59, 4058 Basel', reason: q);
      }
    });

    test('umlauts', () {
      for (final q in ['Güterstrasse 100', 'gueterstr 100', 'guterstr. 100', 'GÜTERSTRASSE 100']) {
        expect(first(q), 'Güterstrasse 100, 4053 Basel', reason: q);
      }
    });

    test('starts with the second letter', () {
      expect(geo.searchAddress(''), isEmpty);
      expect(geo.searchAddress('e'), isEmpty);
      expect(geo.searchAddress('er'), hasLength(8));
      expect(geo.searchAddress('er', limit: 3), hasLength(3));
      expect(geo.searchAddress('johanns').first.street, startsWith('St. Johanns'));
    });

    test('a house that does not exist gives its neighbours', () {
      final hits = geo.searchAddress('Erlenstrasse 999');
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.street == 'Erlenstrasse'), isTrue);
    });

    test('odd input', () {
      for (final q in ['4058', '12', '....', '\u{1F600}\u{1F600}', 'xqzwv', '(*[', 'str.']) {
        expect(() => geo.searchAddress(q), returnsNormally, reason: q);
      }
    });

    test('nearest', () {
      expect(geo.nearestAddress(kiatoria).line, 'Erlenstrasse 59');
    });
  });

  test('car-free inner city', () {
    expect(geo.inCarFreeZone(barfuesserplatz), isTrue);
    expect(geo.inCarFreeZone(const LatLng(47.5581, 7.5879)), isTrue, reason: 'Marktplatz');
    for (final p in [kiatoria, centralbahnplatz, wettsteinplatz, kannenfeldplatz]) {
      expect(geo.inCarFreeZone(p), isFalse);
    }
  });
}
