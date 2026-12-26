import 'package:gryff/core/geo/basel_geo.dart';
import 'package:latlong2/latlong.dart';

/// Straight lines instead of streets, so store tests need no map data.
class FakeGeo implements BaselGeo {
  @override
  RoutePath route(LatLng from, LatLng to, {required bool car}) =>
      RoutePath(points: [from, to], meters: const Distance().as(LengthUnit.Meter, from, to), steps: const []);

  @override
  AddressHit nearestAddress(LatLng point) =>
      AddressHit(street: 'Teststrasse', number: '1', postcode: '4057', position: point);

  @override
  List<AddressHit> searchAddress(String query, {int limit = 8}) => [nearestAddress(BaselGeo.center)];

  @override
  bool inCarFreeZone(LatLng point) => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
