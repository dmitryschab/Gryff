import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/geo/ride.dart';
import 'package:latlong2/latlong.dart';

import 'disk_bundle.dart';

void main() {
  final start = DateTime(2026, 5, 1, 12);
  DateTime at(double seconds) => start.add(Duration(microseconds: (seconds * 1e6).round()));

  Ride ride(RoutePath route, {int seconds = 60}) => Ride(
    route: route,
    startedAt: start,
    duration: Duration(seconds: seconds),
    nominal: const Duration(minutes: 12),
  );

  late RoutePath real;
  setUpAll(() async {
    final geo = await BaselGeo.load(DiskBundle());
    real = geo.route(const LatLng(47.56894, 7.60171), const LatLng(47.5546, 7.5896), car: false);
  });

  test('starts, eases and ends', () {
    final r = ride(real);
    expect(r.progressAt(at(-5)), 0);
    expect(r.progressAt(at(0)), 0);
    expect(r.progressAt(at(30)), closeTo(0.5, 1e-9));
    expect(r.progressAt(at(60)), 1);
    expect(r.progressAt(at(99)), 1);
    expect(r.positionAt(at(0)), real.points.first);
    expect(r.positionAt(at(60)), real.points.last);
    final slow = r.progressAt(at(0.5)), fast = r.progressAt(at(30.5)) - r.progressAt(at(30));
    expect(slow, lessThan(fast / 3));
    expect(r.isDoneAt(at(59.9)), isFalse);
    expect(r.isDoneAt(at(60)), isTrue);
  });

  test('moves without jumps and turns without snapping', () {
    final r = ride(real);
    var before = r.positionAt(at(0)), heading = r.headingAt(at(0)), progress = 0.0;
    for (var t = 1 / 60; t < 60; t += 1 / 60) {
      final p = r.positionAt(at(t)), h = r.headingAt(at(t)), s = r.progressAt(at(t));
      expect(s, greaterThanOrEqualTo(progress));
      expect(metersBetween(before, p), lessThan(real.meters / 60 / 60 * 1.2));
      expect(((h - heading + 540) % 360 - 180).abs(), lessThan(20), reason: 'at $t s');
      expect(h, inInclusiveRange(0, 360));
      (before, heading, progress) = (p, h, s);
    }
  });

  test('is at the same place whatever the pace', () {
    final slow = ride(real, seconds: 600), fast = ride(real, seconds: 20);
    for (var share = 0.0; share <= 1; share += 0.01) {
      expect(slow.progressAt(at(600 * share)), closeTo(fast.progressAt(at(20 * share)), 1e-6));
    }
  });

  test('what is left', () {
    final r = ride(real);
    expect(r.nominalLeft(at(0)), const Duration(minutes: 12));
    expect(r.nominalLeft(at(30)), const Duration(minutes: 6));
    expect(r.nominalLeft(at(70)), Duration.zero);
    expect(r.metersLeft(at(0)), real.meters);
    expect(r.metersLeft(at(60)), 0);
    expect(r.pathLeft(at(0)), hasLength(real.points.length));
    final left = r.pathLeft(at(40));
    expect(left.first, r.positionAt(at(40)));
    expect(left.last, real.points.last);
    var sum = 0.0;
    for (var i = 1; i < left.length; i++) {
      sum += metersBetween(left[i - 1], left[i]);
    }
    expect(sum, closeTo(r.metersLeft(at(40)), 0.5));
  });

  test('steps follow each other', () {
    final r = ride(real);
    expect(r.stepAt(at(0)), same(real.steps.first));
    expect(r.nextStepAt(at(0)), same(real.steps[1]));
    expect(r.metersToNextStep(at(0)), closeTo(real.steps.first.meters, 0.01));
    var index = 0;
    for (var t = 0.0; t <= 60; t += 0.1) {
      final now = real.steps.indexOf(r.stepAt(at(t))!);
      expect(now, inInclusiveRange(index, index + 1));
      index = now;
    }
    expect(index, real.steps.length - 1);
    expect(r.nextStepAt(at(60)), isNull);
    expect(r.metersToNextStep(at(60)), 0);
  });

  test('heading is a compass direction', () {
    const a = LatLng(47.56, 7.59);
    for (final (b, degrees) in [
      (const LatLng(47.57, 7.59), 0.0),
      (const LatLng(47.56, 7.60), 90.0),
      (const LatLng(47.55, 7.59), 180.0),
      (const LatLng(47.56, 7.58), 270.0),
    ]) {
      final r = ride(RoutePath(points: [a, b], meters: metersBetween(a, b), steps: const []));
      expect(r.headingAt(at(30)), closeTo(degrees, 0.01));
      expect(r.stepAt(at(30)), isNull);
      expect(r.nextStepAt(at(30)), isNull);
    }
  });

  test('a ride to where it already is', () {
    const a = LatLng(47.56, 7.59);
    for (final points in [[a, a], [a]]) {
      final r = ride(RoutePath(points: points, meters: 0, steps: const []), seconds: 0);
      expect(r.progressAt(at(0)), 1);
      expect(r.positionAt(at(0)), a);
      expect(r.headingAt(at(0)), 0);
      expect(r.isDoneAt(at(0)), isTrue);
      expect(r.pathLeft(at(0)).last, a);
      expect(r.metersToNextStep(at(0)), 0);
    }
  });
}
