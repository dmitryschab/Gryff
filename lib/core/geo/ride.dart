import 'dart:math' as math;
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import 'basel_geo.dart';

/// A vehicle moving along a route. Where it is depends only on the time that
/// is passed in, so nothing has to be updated while it rides.
class Ride {
  Ride({
    required this.route,
    required this.startedAt,
    required this.duration,
    required this.nominal,
  }) : _along = Float64List(math.max(route.points.length, 1)) {
    for (var i = 1; i < route.points.length; i++) {
      _along[i] =
          _along[i - 1] + metersBetween(route.points[i - 1], route.points[i]);
    }
    final seconds = math.max(duration.inMilliseconds / 1000, 0.001);
    // From the route and not from the time: when the pace of the demo changes,
    // the vehicle stays where it is.
    _ramp = (100 / math.max(_length, 1)).clamp(0.04, 0.3);
    _look = (_length / seconds * 0.25).clamp(7.0, 35.0);
  }

  final RoutePath route;
  final DateTime startedAt;

  /// How long the ride takes on the clock of the phone.
  final Duration duration;

  /// How long it takes on the screen; the demo runs faster than that.
  final Duration nominal;

  /// Metres from the start to each point of the route.
  final Float64List _along;

  /// The part of the time spent speeding up, and again slowing down.
  late final double _ramp;

  /// Metres the vehicle looks back and ahead to find its heading. A fast ride
  /// begins to turn earlier.
  late final double _look;

  double get _length => _along.last;

  /// 0..1, even in time.
  double _timeAt(DateTime now) {
    if (duration <= Duration.zero) return 1;
    final gone = now.difference(startedAt).inMicroseconds;
    return (gone / duration.inMicroseconds).clamp(0.0, 1.0);
  }

  /// 0..1, eased at both ends.
  double progressAt(DateTime now) {
    final t = _timeAt(now);
    final r = _ramp;
    if (t < r) return t * t / (2 * r * (1 - r));
    if (t > 1 - r) return 1 - (1 - t) * (1 - t) / (2 * r * (1 - r));
    return (t - r / 2) / (1 - r);
  }

  double _metersAt(DateTime now) => progressAt(now) * _length;

  LatLng positionAt(DateTime now) =>
      pointAlong(route.points, _along, _metersAt(now));

  /// Degrees, 0 is north, clockwise, smoothed over corners.
  double headingAt(DateTime now) {
    if (_length == 0) return 0;
    final d = _metersAt(now);
    final a = math.max(0.0, d - _look), b = math.min(_length, d + _look);
    final from = pointAlong(route.points, _along, a);
    final to = pointAlong(route.points, _along, b);
    if (metersBetween(from, to) > (b - a) * 0.1) return headingBetween(from, to);
    // Turning back on the spot: follow the street itself.
    var i = segmentAlong(_along, d);
    while (i > 0 && _along[i + 1] == _along[i]) {
      i--;
    }
    return headingBetween(route.points[i], route.points[i + 1]);
  }

  /// The minutes people see.
  Duration nominalLeft(DateTime now) => nominal * (1 - _timeAt(now));

  double metersLeft(DateTime now) => route.meters * (1 - progressAt(now));

  bool isDoneAt(DateTime now) => !now.isBefore(startedAt.add(duration));

  /// From the vehicle to the end.
  List<LatLng> pathLeft(DateTime now) {
    if (route.points.length < 2) return [...route.points];
    final d = _metersAt(now);
    return [
      pointAlong(route.points, _along, d),
      ...route.points.skip(segmentAlong(_along, d) + 1),
    ];
  }

  int _stepIndexAt(DateTime now) {
    if (route.points.length < 2) return route.steps.length - 1;
    final point = segmentAlong(_along, _metersAt(now));
    return route.steps.lastIndexWhere((s) => s.firstPoint <= point);
  }

  RouteStep? stepAt(DateTime now) {
    final i = _stepIndexAt(now);
    return i < 0 ? null : route.steps[i];
  }

  /// The step after this one, null on the last street.
  RouteStep? nextStepAt(DateTime now) {
    final i = _stepIndexAt(now) + 1;
    return i < route.steps.length ? route.steps[i] : null;
  }

  /// Metres to the next turn, or to the end on the last street.
  double metersToNextStep(DateTime now) {
    final next = nextStepAt(now);
    final end = next == null ? _length : _along[next.firstPoint];
    return math.max(0, end - _metersAt(now));
  }
}
