import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

const _meterPerLat = 111195.0;
const _meterPerLng = 75125.0; // at 47.56 degrees north

/// Distance on the flat map of Basel, exact to a few centimetres per kilometre.
double metersBetween(LatLng a, LatLng b) {
  final dx = (b.longitude - a.longitude) * _meterPerLng;
  final dy = (b.latitude - a.latitude) * _meterPerLat;
  return math.sqrt(dx * dx + dy * dy);
}

/// Compass direction from [a] to [b] in degrees: 0 is north, 90 is east.
double headingBetween(LatLng a, LatLng b) {
  final dx = (b.longitude - a.longitude) * _meterPerLng;
  final dy = (b.latitude - a.latitude) * _meterPerLat;
  return (math.atan2(dx, dy) * 180 / math.pi) % 360;
}

class RoutePath {
  const RoutePath({
    required this.points,
    required this.meters,
    required this.steps,
  });

  final List<LatLng> points;
  final double meters;
  final List<RouteStep> steps;
}

/// One stretch of a route on the same street.
class RouteStep {
  const RouteStep({
    required this.street,
    required this.meters,
    required this.firstPoint,
    required this.turn,
  });

  /// Empty on a path without a name.
  final String street;
  final double meters;

  /// Where the step begins in [RoutePath.points].
  final int firstPoint;

  /// How far to turn at the beginning, in degrees. Plus is right.
  final double turn;
}

class AddressHit {
  const AddressHit({
    required this.street,
    required this.number,
    required this.postcode,
    required this.position,
    this.town = 'Basel',
  });

  final String street;
  final String number;
  final String postcode;
  final String town;
  final LatLng position;

  /// Street and number.
  String get line => number.isEmpty ? street : '$street $number';
}

/// Streets and addresses of Basel, read from one file that ships with the app.
///
/// The file is made by `tool/map/streets.py`, which also describes the format.
class BaselGeo {
  BaselGeo._(ByteData data) {
    _read(_Reader(data));
  }

  static const LatLng center = LatLng(47.5596, 7.5922);
  static final LatLngBounds bounds = LatLngBounds(
    const LatLng(47.528, 7.545),
    const LatLng(47.592, 7.640),
  );

  static Future<BaselGeo> load(AssetBundle bundle) async =>
      BaselGeo._(await bundle.load('assets/map/basel.bin'));

  /// Further away from any street than this, a route is a straight line.
  static const _reach = 1500.0;

  // Every edge runs through the points _first[e] up to _first[e + 1], both
  // ends included. Positions are metres from the south-west corner.
  late final List<String> _names;
  late final Float64List _x, _y, _along;
  late final Int32List _first, _from, _to, _name;
  late final Uint8List _kind;
  late final List<_Kind> _kinds;

  // The edges at a node: _links[_linkStart[n]] up to _linkStart[n + 1].
  // Each is the edge number times two, plus one when the node is its far end.
  late final Int32List _linkStart, _links;
  late final Float64List _nodeX, _nodeY;

  late final List<_Street> _streets;
  late final List<String> _numbers;
  late final Float64List _addressX, _addressY;
  late final List<List<(double, double)>> _zones;

  static const _south = 47.528, _west = 7.545;
  static double _toX(double lng) => (lng - _west) * _meterPerLng;
  static double _toY(double lat) => (lat - _south) * _meterPerLat;
  static LatLng _toLatLng(double x, double y) =>
      LatLng(_south + y / _meterPerLat, _west + x / _meterPerLng);

  void _read(_Reader r) {
    _names = List.generate(r.count(), (_) => r.text(), growable: false);
    _kinds = List.generate(
      r.count(),
      (_) => _Kind(r.count(), r.count(), r.count()),
      growable: false,
    );

    final nodes = r.count();
    _nodeX = Float64List(nodes);
    _nodeY = Float64List(nodes);
    final nodeLat = Int32List(nodes), nodeLng = Int32List(nodes);
    for (var i = 0; i < nodes; i++) {
      r.move();
      nodeLat[i] = r.lat;
      nodeLng[i] = r.lng;
      _nodeX[i] = r.x;
      _nodeY[i] = r.y;
    }

    final edges = r.count();
    _from = Int32List(edges);
    _to = Int32List(edges);
    _name = Int32List(edges);
    _kind = Uint8List(edges);
    _first = Int32List(edges + 1);
    final xs = <double>[], ys = <double>[];
    var node = 0;
    for (var e = 0; e < edges; e++) {
      node += r.signed();
      _from[e] = node;
      _to[e] = node + r.signed();
      _kind[e] = r.count();
      _name[e] = r.count();
      _first[e] = xs.length;
      xs.add(_nodeX[node]);
      ys.add(_nodeY[node]);
      r.lat = nodeLat[node];
      r.lng = nodeLng[node];
      for (var n = r.count(); n > 0; n--) {
        r.move();
        xs.add(r.x);
        ys.add(r.y);
      }
      xs.add(_nodeX[_to[e]]);
      ys.add(_nodeY[_to[e]]);
    }
    _first[edges] = xs.length;
    _x = Float64List.fromList(xs);
    _y = Float64List.fromList(ys);
    _along = Float64List(_x.length);
    for (var e = 0; e < edges; e++) {
      for (var i = _first[e] + 1; i < _first[e + 1]; i++) {
        _along[i] = _along[i - 1] + _dist(_x[i] - _x[i - 1], _y[i] - _y[i - 1]);
      }
    }

    _linkStart = Int32List(nodes + 1);
    for (var e = 0; e < edges; e++) {
      _linkStart[_from[e] + 1]++;
      _linkStart[_to[e] + 1]++;
    }
    for (var n = 0; n < nodes; n++) {
      _linkStart[n + 1] += _linkStart[n];
    }
    final next = Int32List.fromList(_linkStart);
    _links = Int32List(edges * 2);
    for (var e = 0; e < edges; e++) {
      _links[next[_from[e]]++] = e * 2;
      _links[next[_to[e]]++] = e * 2 + 1;
    }

    final places = List.generate(
      r.count(),
      (_) => (code: _names[r.count()], town: _names[r.count()]),
      growable: false,
    );
    r.restart();
    final streets = r.count();
    final numbers = <String>[];
    xs.clear();
    ys.clear();
    _streets = List.generate(streets, (_) {
      final name = _names[r.count()];
      final place = places[r.count()];
      final size = r.count();
      final first = numbers.length;
      for (var i = 0; i < size; i++) {
        numbers.add(r.text());
        r.move();
        xs.add(r.x);
        ys.add(r.y);
      }
      return _Street(name, place.code, place.town, first, size);
    }, growable: false);
    _numbers = List.of(numbers, growable: false);
    _addressX = Float64List.fromList(xs);
    _addressY = Float64List.fromList(ys);

    _zones = List.generate(r.count(), (_) {
      return List.generate(r.count(), (_) {
        r.move();
        return (r.x, r.y);
      }, growable: false);
    }, growable: false);
  }

  static double _dist(double dx, double dy) => math.sqrt(dx * dx + dy * dy);

  // ---- routing ------------------------------------------------------------

  /// The quickest way by car or bike along the streets. Never throws: where
  /// no street leads, the route is a straight line.
  RoutePath route(LatLng from, LatLng to, {required bool car}) {
    final start = _snap(from, car);
    final end = _snap(to, car);
    final links = start == null || end == null
        ? null
        : _search(start, end, car);
    if (links == null) {
      final meters = metersBetween(from, to);
      return RoutePath(
        points: [from, to],
        meters: meters,
        steps: [RouteStep(street: '', meters: meters, firstPoint: 0, turn: 0)],
      );
    }
    return _path(from, to, start!, end!, links);
  }

  /// The nearest place on a street that this vehicle may use.
  _Snap? _snap(LatLng point, bool car) {
    final px = _toX(point.longitude), py = _toY(point.latitude);
    var best = _reach * _reach;
    _Snap? hit;
    for (var e = 0; e < _from.length; e++) {
      if (!_kinds[_kind[e]].canStop(car)) continue;
      for (var i = _first[e]; i < _first[e + 1] - 1; i++) {
        final ax = _x[i], ay = _y[i];
        final dx = _x[i + 1] - ax, dy = _y[i + 1] - ay;
        final n = dx * dx + dy * dy;
        final t = n == 0
            ? 0.0
            : (((px - ax) * dx + (py - ay) * dy) / n).clamp(0.0, 1.0);
        final x = ax + t * dx, y = ay + t * dy;
        final d = (px - x) * (px - x) + (py - y) * (py - y);
        if (d < best) {
          best = d;
          hit = _Snap(e, i, _along[i] + t * math.sqrt(n), x, y);
        }
      }
    }
    return hit;
  }

  double _length(int edge) => _along[_first[edge + 1] - 1];

  /// A* from one place on an edge to another. Returns the links to follow, in
  /// the form used by [_links], or null when there is no way.
  List<int>? _search(_Snap a, _Snap b, bool car) {
    // A second for every crossing keeps a route from zigzagging.
    const crossing = 1.0;
    final fastest = _kinds.fold(1.0, (v, k) => math.max(v, k.speed(car)));
    final ka = _kinds[_kind[a.edge]], kb = _kinds[_kind[b.edge]];

    var bestCost = double.infinity;
    var bestLast = -1; // the link that reaches b
    var bestNode = -1;
    if (a.edge == b.edge) {
      final forward = b.along >= a.along;
      if (ka.open(car, forward)) {
        bestCost = (b.along - a.along).abs() / ka.speed(car);
        bestLast = a.edge * 2 + (forward ? 0 : 1);
      }
    }

    final cost = Float64List(_nodeX.length)
      ..fillRange(0, _nodeX.length, double.infinity);
    final via = Int32List(_nodeX.length)..fillRange(0, _nodeX.length, -1);
    final done = Uint8List(_nodeX.length);
    final queue = _Queue();
    void reach(int node, double c, int link) {
      if (c >= cost[node]) return;
      cost[node] = c;
      via[node] = link;
      final rest = _dist(_nodeX[node] - b.x, _nodeY[node] - b.y) / fastest;
      queue.add(c + rest, node);
    }

    if (ka.open(car, true)) {
      reach(
        _to[a.edge],
        (_length(a.edge) - a.along) / ka.speed(car),
        a.edge * 2,
      );
    }
    if (ka.open(car, false)) {
      reach(_from[a.edge], a.along / ka.speed(car), a.edge * 2 + 1);
    }

    while (queue.isNotEmpty && queue.lowest < bestCost) {
      final node = queue.take();
      if (done[node] == 1) continue;
      done[node] = 1;
      final here = cost[node];
      if (node == _from[b.edge] && kb.open(car, true)) {
        final c = here + b.along / kb.speed(car);
        if (c < bestCost) {
          bestCost = c;
          bestLast = b.edge * 2;
          bestNode = node;
        }
      }
      if (node == _to[b.edge] && kb.open(car, false)) {
        final c = here + (_length(b.edge) - b.along) / kb.speed(car);
        if (c < bestCost) {
          bestCost = c;
          bestLast = b.edge * 2 + 1;
          bestNode = node;
        }
      }
      for (var i = _linkStart[node]; i < _linkStart[node + 1]; i++) {
        final link = _links[i], e = link >> 1, forward = link & 1 == 0;
        final kind = _kinds[_kind[e]];
        if (!kind.open(car, forward)) continue;
        reach(
          forward ? _to[e] : _from[e],
          here + _length(e) / kind.speed(car) + crossing,
          link,
        );
      }
    }
    if (bestLast < 0) return null;
    if (bestNode < 0) return [bestLast];

    final links = [bestLast];
    for (var node = bestNode; ;) {
      final link = via[node];
      links.add(link);
      // Starting half-way beats coming in over the whole edge, so a link on
      // a's own edge is always the first one.
      if (link >> 1 == a.edge) break;
      node = link & 1 == 0 ? _from[link >> 1] : _to[link >> 1];
    }
    return links.reversed.toList();
  }

  RoutePath _path(LatLng from, LatLng to, _Snap a, _Snap b, List<int> links) {
    final points = <LatLng>[from];
    final street = <int>[]; // the name of the piece that ends in points[i + 1]
    void add(double x, double y, int name) {
      final p = _toLatLng(x, y);
      if (metersBetween(points.last, p) < 0.3) return;
      points.add(p);
      street.add(name);
    }

    add(a.x, a.y, _name[a.edge]);
    for (var n = 0; n < links.length; n++) {
      final e = links[n] >> 1, forward = links[n] & 1 == 0;
      final name = _name[e];
      // The points of the edge that lie strictly between the two ends.
      final low = _first[e], high = _first[e + 1] - 1;
      var i = forward ? low : high, last = forward ? high : low;
      final dir = forward ? 1 : -1;
      if (n == 0) i = forward ? a.segment + 1 : a.segment;
      if (n == links.length - 1) last = forward ? b.segment : b.segment + 1;
      for (; forward ? i <= last : i >= last; i += dir) {
        add(_x[i], _y[i], name);
      }
    }
    final lastName = _name[b.edge];
    add(b.x, b.y, lastName);
    if (metersBetween(points.last, to) >= 0.3 || points.length == 1) {
      points.add(to);
      street.add(lastName);
    } else {
      points.last = to;
    }
    return _withSteps(points, street);
  }

  RoutePath _withSteps(List<LatLng> points, List<int> street) {
    final along = Float64List(points.length);
    for (var i = 1; i < points.length; i++) {
      along[i] = along[i - 1] + metersBetween(points[i - 1], points[i]);
    }
    final meters = along.last;

    final starts = <int>[0], names = <int>[street.first];
    for (var i = 1; i < street.length; i++) {
      if (street[i] == names.last) continue;
      starts.add(i);
      names.add(street[i]);
    }
    // A few metres without a name (a crossing, a short cut) are no step.
    for (var s = names.length - 1; s >= 0 && names.length > 1; s--) {
      final end = s + 1 < starts.length ? along[starts[s + 1]] : meters;
      final size = end - along[starts[s]];
      if (size >= (names[s] == 0 ? 60 : 25)) continue;
      names.removeAt(s);
      // The first step always begins at the first point.
      starts.removeAt(s == 0 ? 1 : s);
    }
    for (var s = names.length - 1; s > 0; s--) {
      if (names[s] != names[s - 1]) continue;
      names.removeAt(s);
      starts.removeAt(s);
    }

    LatLng at(double d) => pointAlong(points, along, d);
    double turnAt(int point) {
      final d = along[point];
      final before = headingBetween(at(d - 14), points[point]);
      final after = headingBetween(points[point], at(d + 14));
      return (after - before + 540) % 360 - 180;
    }

    return RoutePath(
      points: points,
      meters: meters,
      steps: [
        for (var s = 0; s < names.length; s++)
          RouteStep(
            street: _names[names[s]],
            meters:
                (s + 1 < starts.length ? along[starts[s + 1]] : meters) -
                along[starts[s]],
            firstPoint: starts[s],
            turn: s == 0 ? 0 : turnAt(starts[s]),
          ),
      ],
    );
  }

  // ---- addresses ----------------------------------------------------------

  /// Finds addresses while someone types, best first. Every hit is a real
  /// house. As long as no number is typed, each matching street comes with its
  /// first house, then the best street with more.
  ///
  /// `guterstr 1`, `Gueterstrasse 1` and `Güterstr. 1` mean the same.
  List<AddressHit> searchAddress(String query, {int limit = 8}) {
    final typed = _fold(query);
    final m = RegExp(
      r'^(.*?[a-z].*?)[ ,]*(?<![0-9])(\d{1,3})(?!\d) ?([a-z](?![a-z]))?(.*)$',
    ).firstMatch(typed);
    var words = m?[1] ?? typed;
    final number = m == null ? '' : '${m[2]}${m[3] ?? ''}';
    final code = RegExp(r'\d{4,5}').firstMatch(m?[4] ?? typed)?[0] ?? '';
    if (m == null) words = words.split(RegExp(r'\d')).first;
    final key = words.replaceAll(RegExp('[^a-z]'), '');
    if (key.length < 2 || limit < 1) return const [];

    final found = <(int, _Street)>[];
    void collect(int Function(_Street) rank) {
      for (final s in _streets) {
        final r = rank(s);
        if (r >= 0) found.add((r, s));
      }
    }

    collect((s) => s.match(key));
    if (found.isEmpty && key.length >= 4) {
      collect((s) => _typos(key, s.key) <= (key.length >= 8 ? 2 : 1) ? 9 : -1);
    }
    // The typed postcode, then good matches, then Basel itself, then size.
    List<int> order((int, _Street) hit) {
      final (rank, s) = hit;
      return [
        code.isNotEmpty && s.postcode.startsWith(code) ? 0 : 1,
        rank < 3 ? 0 : 1,
        s.postcode.startsWith('40') ? 0 : 1,
        rank,
        -s.size,
      ];
    }

    found.sort((a, b) {
      final x = order(a), y = order(b);
      for (var i = 0; i < x.length; i++) {
        if (x[i] != y[i]) return x[i] - y[i];
      }
      return 0;
    });
    final streets = [for (final (_, s) in found.take(60)) s];

    final hits = <int, _Street>{}; // the address and its street, in order
    void take(_Street s, bool Function(String) fits) {
      for (var i = s.first; i < s.first + s.size; i++) {
        if (hits.length >= limit) return;
        if (fits(_numbers[i])) hits[i] = s;
      }
    }

    if (number.isEmpty) {
      final seen = <String>{};
      for (final s in streets) {
        if (hits.length >= limit) break;
        if (seen.add('${s.name}|${s.town}')) hits[s.first] = s;
      }
      for (final s in streets.take(2)) {
        take(s, (_) => true);
      }
    } else {
      for (final s in streets) {
        take(s, (n) => n == number);
      }
      for (final s in streets.take(3)) {
        take(s, (n) => n.startsWith(number));
      }
      if (hits.isEmpty && streets.isNotEmpty) {
        // No such house: the nearest numbers in the best street.
        final s = streets.first, wanted = _digits(number);
        final all = [for (var i = 0; i < s.size; i++) s.first + i]
          ..sort((a, b) {
            final da = (_digits(_numbers[a]) - wanted).abs();
            final db = (_digits(_numbers[b]) - wanted).abs();
            return da != db ? da - db : a - b;
          });
        for (final i in all.take(math.min(limit, 3))) {
          hits[i] = s;
        }
      }
    }
    return [for (final MapEntry(:key, :value) in hits.entries) _hit(key, value)];
  }

  /// The address closest to a point.
  AddressHit nearestAddress(LatLng point) {
    final px = _toX(point.longitude), py = _toY(point.latitude);
    var best = double.infinity, at = 0;
    for (var i = 0; i < _addressX.length; i++) {
      final dx = _addressX[i] - px, dy = _addressY[i] - py;
      final d = dx * dx + dy * dy;
      if (d < best) {
        best = d;
        at = i;
      }
    }
    return _hit(at, _streets.lastWhere((s) => s.first <= at));
  }

  AddressHit _hit(int i, _Street s) => AddressHit(
    street: s.name,
    number: _numbers[i],
    postcode: s.postcode,
    town: s.town,
    position: _toLatLng(_addressX[i], _addressY[i]),
  );

  static int _digits(String number) =>
      int.tryParse(RegExp(r'\d+').stringMatch(number) ?? '') ?? 0;

  /// True in the part of the inner city that is closed to cars and scooters
  /// ("Kernzone" of the Basel-Stadt traffic plan).
  bool inCarFreeZone(LatLng point) {
    final x = _toX(point.longitude), y = _toY(point.latitude);
    for (final ring in _zones) {
      var inside = false;
      var (x1, y1) = ring.last;
      for (final (x2, y2) in ring) {
        if ((y1 > y) != (y2 > y) &&
            x < (x2 - x1) * (y - y1) / (y2 - y1) + x1) {
          inside = !inside;
        }
        x1 = x2;
        y1 = y2;
      }
      if (inside) return true;
    }
    return false;
  }
}

/// The point after [d] metres on a line; [along] holds the metres up to each
/// of its points.
LatLng pointAlong(List<LatLng> points, List<double> along, double d) {
  if (d <= 0 || points.length < 2) return points.first;
  if (d >= along.last) return points.last;
  final i = segmentAlong(along, d);
  final size = along[i + 1] - along[i];
  final t = size == 0 ? 0.0 : (d - along[i]) / size;
  final a = points[i], b = points[i + 1];
  return LatLng(
    a.latitude + (b.latitude - a.latitude) * t,
    a.longitude + (b.longitude - a.longitude) * t,
  );
}

/// The last point that lies [d] metres or less from the start, never the end.
int segmentAlong(List<double> along, double d) {
  var low = 0, high = along.length - 2;
  while (low < high) {
    final mid = (low + high + 1) >> 1;
    if (along[mid] <= d) {
      low = mid;
    } else {
      high = mid - 1;
    }
  }
  return low;
}

/// Speed and rules that many edges share.
class _Kind {
  _Kind(int car, int bike, this._flags) : _car = car / 3.6, _bike = bike / 3.6;

  final double _car, _bike;
  final int _flags;

  /// Metres per second.
  double speed(bool car) => car ? _car : _bike;

  bool open(bool car, bool forward) =>
      _flags & ((car ? 1 : 4) << (forward ? 0 : 1)) != 0;

  /// Motorways and tunnels have no doors.
  bool canStop(bool car) => _flags & 16 == 0 && _flags & (car ? 3 : 12) != 0;
}

/// A place on an edge: after [along] metres, between two of its points.
class _Snap {
  const _Snap(this.edge, this.segment, this.along, this.x, this.y);

  final int edge, segment;
  final double along, x, y;
}

/// The houses of one street that share a postcode.
class _Street {
  _Street(this.name, this.postcode, this.town, this.first, this.size);

  final String name, postcode, town;
  final int first, size;

  late final List<String> _words = _fold(
    name,
  ).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  late final String key = _words.join();
  late final String _town = _fold(town).replaceAll(RegExp('[^a-z]'), '');

  /// How well this street fits what was typed: 0 is best, -1 not at all.
  int match(String typed) {
    if (key == typed) return 0;
    if (key.startsWith(typed)) return 1;
    if (typed.startsWith(key) && _town.startsWith(typed.substring(key.length))) {
      return 0;
    }
    var at = 0;
    for (final w in _words) {
      if (at > 0 && key.startsWith(typed, at)) return 2;
      at += w.length;
    }
    return typed.length >= 4 && key.contains(typed) ? 3 : -1;
  }
}

/// Lower case without accents. `ü`, `ue` and `u` become the same, and so do
/// `ß` and `ss`, `str.` and `strasse`, `Sankt` and `St.`
String _fold(String s) {
  const plain = {
    'ä': 'a', 'à': 'a', 'â': 'a', 'ö': 'o', 'ô': 'o', 'ü': 'u', 'û': 'u', //
    'ù': 'u', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i',
    'ç': 'c', 'ß': 'ss', 'œ': 'o',
  };
  return s
      .toLowerCase()
      .replaceAll('\u0308', 'e') // the dots of a decomposed umlaut
      .replaceAllMapped(RegExp('[^\x00-\x7f]'), (m) => plain[m[0]!] ?? ' ')
      .replaceAllMapped(RegExp('([aou])e'), (m) => m[1]!)
      .replaceAll(RegExp(r'\bsankt\b'), 'st')
      .replaceAll(RegExp(r'(?<=[a-z][ -]?)str(\.|(?=[ ,]*\d)|(?= ))'), 'strasse ')
      .trim();
}

/// The fewest slips that turn [typed] into the beginning of [name].
int _typos(String typed, String name) {
  var row = List.generate(name.length + 1, (i) => i);
  var before = row;
  for (var i = 1; i <= typed.length; i++) {
    final next = List.filled(name.length + 1, i);
    for (var j = 1; j <= name.length; j++) {
      final same = typed[i - 1] == name[j - 1];
      int v = math.min(row[j - 1] + (same ? 0 : 1), 1 + math.min(row[j], next[j - 1]));
      if (i > 1 && j > 1 && typed[i - 1] == name[j - 2] && typed[i - 2] == name[j - 1]) {
        v = math.min(v, before[j - 2] + 1); // two letters swapped
      }
      next[j] = v;
    }
    before = row;
    row = next;
  }
  return row.reduce(math.min);
}

/// A binary heap of nodes, lowest cost first.
class _Queue {
  final _cost = <double>[];
  final _node = <int>[];

  bool get isNotEmpty => _node.isNotEmpty;
  double get lowest => _cost.first;

  void add(double cost, int node) {
    _cost.add(cost);
    _node.add(node);
    var i = _node.length - 1;
    while (i > 0) {
      final up = (i - 1) >> 1;
      if (_cost[up] <= cost) break;
      _cost[i] = _cost[up];
      _node[i] = _node[up];
      i = up;
    }
    _cost[i] = cost;
    _node[i] = node;
  }

  int take() {
    final top = _node.first;
    final cost = _cost.removeLast(), node = _node.removeLast();
    final n = _node.length;
    if (n > 0) {
      var i = 0;
      while (true) {
        var down = i * 2 + 1;
        if (down >= n) break;
        if (down + 1 < n && _cost[down + 1] < _cost[down]) down++;
        if (_cost[down] >= cost) break;
        _cost[i] = _cost[down];
        _node[i] = _node[down];
        i = down;
      }
      _cost[i] = cost;
      _node[i] = node;
    }
    return top;
  }
}

/// Reads the numbers of `basel.bin` one after the other.
class _Reader {
  _Reader(ByteData data)
    : _bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes) {
    if (_bytes.length < 5 || ascii.decode(_bytes.sublist(0, 4)) != 'GRYF' || _bytes[4] != 1) {
      throw const FormatException('basel.bin is not a Gryff map file');
    }
  }

  final Uint8List _bytes;
  var _at = 5;

  /// The last position read, in millionths of a degree.
  int lat = 47528000, lng = 7545000;

  void restart() {
    lat = 47528000;
    lng = 7545000;
  }

  double get x => BaselGeo._toX(lng / 1e6);
  double get y => BaselGeo._toY(lat / 1e6);

  int count() {
    var v = 0, shift = 0;
    while (true) {
      final b = _bytes[_at++];
      v |= (b & 127) << shift;
      if (b < 128) return v;
      shift += 7;
    }
  }

  int signed() {
    final v = count();
    return v.isEven ? v >> 1 : -((v + 1) >> 1);
  }

  void move() {
    lat += signed();
    lng += signed();
  }

  String text() {
    final n = count();
    return utf8.decode(Uint8List.sublistView(_bytes, _at, _at += n));
  }
}
