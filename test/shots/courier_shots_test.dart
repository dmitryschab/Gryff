import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/geo/ride.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/courier/courier_app.dart';
import 'package:gryff/features/shell/widgets/demo_strip.dart';
import 'package:gryff/features/shell/widgets/shell_role.dart';
import 'package:gryff/ui/kit.dart';

import 'harness.dart';

const _small = Size(360, 740);

late List<Restaurant> _restaurants;
late BaselGeo _geo;

GryffStore _store({Lang lang = Lang.en, String me = 'p-arben'}) =>
    GryffStore(restaurants: _restaurants, geo: _geo)
      ..role = AppRole.courier
      ..lang = lang
      ..meId = me;

/// An order at Kiatoria that is cooking.
Order _order(
  GryffStore store, {
  bool beer = false,
  PayWith pay = PayWith.twint,
  double tip = 2,
  bool leave = false,
  String note = '',
  Place? to,
}) {
  final dishes = store.restaurant('kiatoria').dishes.where((d) => d.alcohol == 0).toList();
  final drinks = store.restaurant('kiatoria').dishes.where((d) => d.alcohol > 0);
  Line line(Dish d, int n) {
    final picks = [for (final g in d.options.where((g) => g.required)) g.choices.first];
    return Line(dish: d, unitPrice: d.price, picks: picks, quantity: n);
  }

  store
    ..setAddress(to ?? store.places.first)
    ..payWith = pay
    ..addToBasket(line(dishes[0], 1))
    ..addToBasket(line(dishes[6], 2))
    ..addToBasket(line(dishes[12], 1));
  if (beer) store.addToBasket(line(drinks.first, 2));
  final order = store.placeOrder(tip: tip, leaveAtDoor: leave, courierNote: note);
  store.accept(order, 12);
  return order;
}

/// Asks the company or the own courier, like the restaurant and the desk do.
void _ask(GryffStore store, Order order) {
  final me = store.me;
  if (me.isPartner) {
    store.request(order, store.partner(me.partnerId)!);
    expect(store.dispatch(order, me), isTrue);
  } else {
    expect(store.offer(order, me), isTrue);
  }
}

/// Moves a ride forward: [share] of the way is done.
void _along(Courier c, double share) {
  final r = c.ride!;
  const wall = Duration(minutes: 5);
  c.ride = Ride(
    route: r.route,
    startedAt: DateTime.now().subtract(wall * share),
    duration: wall,
    nominal: r.nominal,
  );
}

void _toDoor(GryffStore store, Order order) {
  _ask(store, order);
  store
    ..acceptOffer(order)
    ..arriveAtRestaurant(order)
    ..markReady(order)
    ..confirmPickup(order)
    ..arriveAtCustomer(order);
}

Future<void> _shoot(
  WidgetTester tester,
  String name,
  GryffStore store, {
  Size size = const Size(412, 915),
  double textScale = 1,
  bool strip = true,
  Duration settle = const Duration(milliseconds: 2500),
  Future<void> Function()? act,
}) => shoot(
  tester,
  'courier_$name',
  DemoStrip(
    key: UniqueKey(),
    role: ShellRole.courier,
    visible: strip,
    onRole: (_) {},
    onSettings: () {},
    child: Theme(
      data: gryffTheme(dark: true),
      child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const CourierApp())),
    ),
  ),
  size: size,
  textScale: textScale,
  settle: settle,
  act: () async {
    await _tiles(tester);
    await act?.call();
  },
  wrap: (child) => GryffScope(
    store: store,
    child: Builder(
      builder: (context) => LangScope(lang: GryffScope.of(context).lang, child: child),
    ),
  ),
);

/// Map tiles are decoded outside of the time of the test.
Future<void> _tiles(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await pumpFor(tester, const Duration(milliseconds: 700));
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    _restaurants = await loadCatalog(rootBundle);
    _geo = await BaselGeo.load(rootBundle);
  });

  testWidgets('duty', (tester) async {
    final store = _store();
    await _shoot(tester, 'waiting', store);
    store.setOnline(store.me, false);
    await pumpFor(tester, const Duration(seconds: 1));
    await snap(tester, 'courier_off');
    final own = _store(lang: Lang.de, me: 'o-luca');
    await _shoot(tester, 'waiting_own_de', own);
    await _shoot(tester, 'waiting_de_small', _store(lang: Lang.de), size: _small, textScale: 1.3);
  });

  testWidgets('offer', (tester) async {
    for (final (name, lang, me, size, scale) in [
      ('offer', Lang.en, 'p-arben', const Size(412, 915), 1.0),
      ('offer_own_de', Lang.de, 'o-luca', const Size(412, 915), 1.0),
      ('offer_de_small', Lang.de, 'p-arben', _small, 1.3),
    ]) {
      final store = _store(lang: lang, me: me);
      _ask(store, _order(store, beer: name != 'offer', pay: name == 'offer' ? PayWith.twint : PayWith.cash));
      await _shoot(tester, name, store, size: size, textScale: scale);
    }
    final store = _store();
    final order = _order(store);
    _ask(store, order);
    await _shoot(tester, 'offer_en2', store);
    store.declineOffer(order);
    await pumpFor(tester, const Duration(seconds: 1));
    await snap(tester, 'courier_ran_out');
  });

  testWidgets('ride', (tester) async {
    for (final (name, lang, size, scale) in [
      ('ride_out', Lang.en, const Size(412, 915), 1.0),
      ('ride_out_de_small', Lang.de, _small, 1.3),
    ]) {
      final store = _store(lang: lang);
      final order = _order(store, note: 'Please call, the bell is broken');
      _ask(store, order);
      store.acceptOffer(order);
      _along(store.me, 0.4);
      await _shoot(tester, name, store, size: size, textScale: scale);
      store
        ..arriveAtRestaurant(order)
        ..markReady(order)
        ..confirmPickup(order);
      _along(store.me, 0.35);
      await pumpFor(tester, const Duration(seconds: 2));
      await _tiles(tester);
      await snap(tester, 'courier_${name.replaceFirst('out', 'home')}');
      // Over a bridge without a name, straight on.
      store.update(() => _along(store.me, 0.5));
      await pumpFor(tester, const Duration(seconds: 2));
      await _tiles(tester);
      await snap(tester, 'courier_${name.replaceFirst('out', 'bridge')}');
    }
  });

  testWidgets('pickup', (tester) async {
    for (final (name, lang, size, scale) in [
      ('pickup', Lang.en, const Size(412, 915), 1.0),
      ('pickup_de_small', Lang.de, _small, 1.3),
    ]) {
      final store = _store(lang: lang);
      final order = _order(store, beer: true);
      _ask(store, order);
      store
        ..acceptOffer(order)
        ..arriveAtRestaurant(order);
      await _shoot(tester, name, store, size: size, textScale: scale);
      store.markReady(order);
      await _tap(tester, find.text('1x').first);
      await snap(tester, 'courier_${name}_ready');
      await _tap(tester, find.text('Problem?'));
      await snap(tester, 'courier_${name}_problem');
      await _tap(tester, find.text(lang == Lang.en ? 'Breakdown or accident' : 'Panne oder Unfall'));
      await snap(tester, 'courier_${name}_help');
    }
  });

  testWidgets('door', (tester) async {
    final store = _store();
    final order = _order(store, leave: true, note: 'Second courtyard');
    _toDoor(store, order);
    await _shoot(tester, 'door', store);
    await tester.drag(find.byType(SwipeAction), const Offset(330, 0));
    await pumpFor(tester, const Duration(milliseconds: 900));
    await snap(tester, 'courier_done');

    for (final (name, lang, size, scale) in [
      ('id', Lang.en, const Size(412, 915), 1.0),
      ('id_de_small', Lang.de, _small, 1.3),
    ]) {
      final store = _store(lang: lang);
      _toDoor(store, _order(store, beer: true, pay: PayWith.cash));
      await _shoot(tester, name, store, size: size, textScale: scale);
      await _tap(tester, find.text(lang == Lang.en ? 'No ID or too young' : 'Kein Ausweis oder zu jung'));
      await pumpFor(tester, const Duration(milliseconds: 500));
      await snap(tester, 'courier_${name}_kept');
      await tester.drag(find.byType(SwipeAction), const Offset(330, 0));
      await pumpFor(tester, const Duration(milliseconds: 1500));
      await snap(tester, 'courier_${name}_done');
    }
  });

  testWidgets('pages', (tester) async {
    for (final (name, lang, me, size, scale) in [
      ('en', Lang.en, 'p-arben', const Size(412, 915), 1.0),
      ('de_small', Lang.de, 'p-arben', _small, 1.3),
      ('own', Lang.de, 'o-mina', const Size(412, 915), 1.0),
    ]) {
      final store = _store(lang: lang, me: me);
      final person = store.me.name;
      await _shoot(tester, 'home_$name', store, size: size, textScale: scale);
      await _tap(tester, find.byIcon(Icons.schedule_rounded));
      await snap(tester, 'courier_hours_$name');
      await _tap(tester, find.text(lang == Lang.en ? 'Last 7 days' : 'Letzte 7 Tage'));
      await snap(tester, 'courier_week_$name');
      await _tap(tester, find.byIcon(Icons.arrow_back_rounded));
      await _tap(tester, find.bySemanticsLabel(RegExp(lang == Lang.en ? 'Profile of' : 'Profil von')));
      await snap(tester, 'courier_profile_$name');
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await pumpFor(tester, const Duration(milliseconds: 500));
      await snap(tester, 'courier_profile2_$name');
      await _tap(tester, find.byIcon(Icons.visibility_outlined));
      await snap(tester, 'courier_visible_$name');
      await _tap(tester, find.byIcon(Icons.arrow_back_rounded).last);
      await _tap(tester, find.byIcon(Icons.switch_account_outlined));
      await snap(tester, 'courier_who_$name');
      await _tap(tester, find.byIcon(Icons.arrow_back_rounded).last);
      await tester.drag(find.byType(ListView).last, const Offset(0, 900));
      await pumpFor(tester, const Duration(milliseconds: 500));
      await _tap(
        tester,
        find.text(
          lang == Lang.en
              ? '$person works for City Cars'
              : '$person arbeitet für ${store.employerOf(store.me)}',
        ),
      );
      await snap(tester, 'courier_control_$name');
    }
  });

  testWidgets('desk', (tester) async {
    for (final (name, lang, size, scale) in [
      ('desk', Lang.en, const Size(412, 915), 1.0),
      ('desk_de_small', Lang.de, _small, 1.3),
      ('desk_wide', Lang.en, const Size(1280, 800), 1.0),
    ]) {
      final store = _store(lang: lang)..beDispatcher('citycars');
      final running = _order(store, to: store.places[1]);
      store.request(running, store.partner('citycars')!);
      store.dispatch(running, store.courier('p-arben')!);
      store.acceptOffer(running);
      _along(store.me, 0.4);
      final other = _order(store, to: store.places[2]);
      store.request(other, store.partner('citycars')!);
      store.dispatch(other, store.courier('p-selin')!);
      store
        ..acceptOffer(other)
        ..arriveAtRestaurant(other)
        ..markReady(other)
        ..confirmPickup(other);
      _along(store.courier('p-selin')!, 0.5);
      final open = _order(store);
      store.request(open, store.partner('citycars')!);
      await _shoot(tester, name, store, size: size, textScale: scale);
      final wide = size.width > 800;
      if (!wide) {
        await tester.drag(find.byType(ListView), const Offset(0, -620));
        await pumpFor(tester, const Duration(milliseconds: 500));
        await loadPictures(tester);
        await snap(tester, 'courier_${name}_2');
        await tester.drag(find.byType(ListView), const Offset(0, -700));
        await pumpFor(tester, const Duration(milliseconds: 500));
        await snap(tester, 'courier_${name}_3');
        await tester.drag(find.byType(ListView), const Offset(0, 2000));
        await pumpFor(tester, const Duration(milliseconds: 500));
      }
      await _tap(
        tester,
        find.text(lang == Lang.en ? 'Accept, choose a driver' : 'Annehmen und Person wählen'),
      );
      await _tap(tester, find.text('Marco').last);
      await snap(tester, 'courier_${name}_choose');
    }
  });

  testWidgets('desk with an address in the car-free inner city', (tester) async {
    for (final (name, lang) in [('desk_centre', Lang.en), ('desk_centre_de', Lang.de)]) {
      final hit = _geo.searchAddress('Marktgasse 14').first;
      final to = Place(line: hit.line, postcode: hit.postcode, position: hit.position);
      expect(_geo.inCarFreeZone(to.position), isTrue);
      final store = _store(lang: lang)..beDispatcher('rhyvelo');
      store.request(_order(store, to: to), store.partner('rhyvelo')!);
      await _shoot(tester, name, store);
      await _tap(
        tester,
        find.text(lang == Lang.en ? 'Accept, choose a driver' : 'Annehmen und Person wählen'),
      );
      await snap(tester, 'courier_${name}_choose');
    }
  });

  testWidgets('nothing breaks at 360 x 640 with the largest text', (tester) async {
    Future<void> look(String name, GryffStore store) =>
        _shoot(tester, 'tight_$name', store, size: const Size(360, 640), textScale: 1.5);

    final store = _store(lang: Lang.de);
    final order = _order(store, beer: true, pay: PayWith.cash, note: 'Please call, the bell is broken');
    _ask(store, order);
    await look('offer', store);
    store.acceptOffer(order);
    _along(store.me, 0.3);
    await look('ride', store);
    store.arriveAtRestaurant(order);
    await look('pickup', store);
    store
      ..markReady(order)
      ..confirmPickup(order)
      ..arriveAtCustomer(order);
    await look('id', store);
    store.keepAlcohol(order);
    await look('door', store);
    await tester.drag(find.byType(SwipeAction), const Offset(300, 0));
    await pumpFor(tester, const Duration(milliseconds: 900));
    await snap(tester, 'courier_tight_done');

    final desk = _store(lang: Lang.de)..beDispatcher('rhyvelo');
    final asked = _order(desk);
    desk.request(asked, desk.partner('rhyvelo')!);
    await look('desk', desk);
  });

  testWidgets('tablet', (tester) async {
    final store = _store();
    _ask(store, _order(store));
    const lying = Size(1180, 820);
    await _shoot(tester, 'tablet_home', _store(), size: lying);
    await _shoot(tester, 'tablet_offer', store, size: lying);
    store.acceptOffer(store.orders.single);
    _along(store.me, 0.3);
    await _shoot(tester, 'tablet_ride', store, size: lying);

    final desk = _store(lang: Lang.de)..beDispatcher('rhyvelo');
    desk.request(_order(desk, to: desk.places[2]), desk.partner('rhyvelo')!);
    await _shoot(tester, 'tablet_desk_upright', desk, size: const Size(820, 1180));
  });
}
