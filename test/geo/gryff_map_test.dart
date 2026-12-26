import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/geo/ride.dart';
import 'package:gryff/ui/kit.dart';
import 'package:gryff/ui/map/gryff_map.dart';

import '../shots/harness.dart';
import 'disk_bundle.dart';

/// Tiles are no Image widgets, so give the decoder real time.
Future<void> loadTiles(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 30));
  }
}

void main() {
  late BaselGeo geo;
  setUpAll(() async {
    await loadAppFonts();
    geo = await BaselGeo.load(DiskBundle());
  });

  const kiatoria = LatLng(47.56894, 7.60171), home = LatLng(47.5546, 7.5896);

  Ride ride({bool car = false}) => Ride(
    route: geo.route(kiatoria, home, car: car),
    startedAt: DateTime.now().subtract(const Duration(minutes: 4)),
    duration: const Duration(minutes: 10),
    nominal: const Duration(minutes: 10),
  );

  Widget dot(Color color) => DecoratedBox(
    decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
  );

  for (final dark in [false, true]) {
    testWidgets('a ride on the ${dark ? 'dark' : 'light'} map', (tester) async {
      final r = ride(car: dark);
      await shoot(
        tester,
        'map_ride_${dark ? 'dark' : 'light'}',
        GryffMap(
          dark: dark,
          fit: r.route.points,
          fitPadding: const EdgeInsets.fromLTRB(48, 100, 48, 260),
          attributionPadding: const EdgeInsets.only(bottom: 20),
          layers: [
            RouteLayer(points: geo.route(const LatLng(47.5720, 7.6085), kiatoria, car: false).points, dark: dark, faded: true),
            PinLayer(
              pins: [
                MapPin(point: kiatoria, size: const Size(36, 36), alignment: Alignment.center, child: dot(GColors.salmon)),
                MapPin(point: home, size: const Size(36, 36), child: dot(GColors.ink)),
              ],
            ),
            RideLayer(ride: r, vehicleAsset: 'assets/sprites/none.webp', dark: dark),
          ],
        ),
        dark: dark,
        act: () => loadTiles(tester),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the credit names everyone', (tester) async {
    await shoot(
      tester,
      'map_credit_de',
      const GryffMap(zoom: 16),
      lang: Lang.de,
      act: () async {
        await loadTiles(tester);
        await tester.tap(find.text('© OpenStreetMap'));
        await pumpFor(tester, const Duration(milliseconds: 500));
      },
    );
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
    expect(find.textContaining('OpenMapTiles'), findsOneWidget);
    expect(find.text('OpenFreeMap'), findsOneWidget);
  });

  testWidgets('stays in Basel, between zoom 12 and 18, and survives a new size', (tester) async {
    final map = MapController();
    addTearDown(map.dispose);
    final moves = <(LatLng, bool)>[];
    var ready = 0;
    LatLng? tapped;
    Widget app(double height) => MaterialApp(
      home: Align(
        child: SizedBox(
          width: 390,
          height: height,
          child: GryffMap(
            controller: map,
            onReady: () => ready++,
            onTap: (p) => tapped = p,
            onMove: (c, byHand) => moves.add((c, byHand)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(300));
    await tester.pump();
    expect(ready, 1);

    map.move(const LatLng(47.40, 7.30), 15);
    expect(map.camera.center.latitude, inInclusiveRange(47.52, 47.54));
    expect(map.camera.center.longitude, inInclusiveRange(7.54, 7.56));
    await tester.pumpWidget(app(560));
    await tester.pump();
    await tester.pumpWidget(app(200));
    await tester.pump();
    map.move(BaselGeo.center, 3);
    expect(map.camera.zoom, 12);
    map.move(BaselGeo.center, 30);
    expect(map.camera.zoom, 18);

    map.move(BaselGeo.center, 15);
    moves.clear();
    await tester.drag(find.byType(GryffMap), const Offset(-80, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(moves.first.$2, isTrue);
    expect(map.camera.center.longitude, greaterThan(BaselGeo.center.longitude));
    await tester.tap(find.byType(GryffMap));
    await tester.pump(const Duration(seconds: 1));
    expect(tapped, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one point, no room and missing tiles do no harm', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 90,
            height: 70,
            child: DefaultAssetBundle(
              bundle: DiskBundle(),
              child: const GryffMap(fit: [LatLng(47.5279, 7.5449)], layers: [RouteLayer(points: [])]),
            ),
          ),
        ),
      ),
    );
    await loadTiles(tester);
    expect(tester.takeException(), isNull);
  });

  test('every tile that the map may ask for is there', () {
    for (final theme in ['light', 'dark']) {
      final names = Directory('assets/map/$theme').listSync().map((f) => f.uri.pathSegments.last).where((n) => n.endsWith('.webp')).toSet();
      expect(names, hasLength(705));
      for (final name in ['12_2131_1428', '13_4271_2865', '14_8540_5728', '16_34140_22890', '16_34159_22910']) {
        expect(names, contains('$name.webp'));
      }
    }
  });
}
