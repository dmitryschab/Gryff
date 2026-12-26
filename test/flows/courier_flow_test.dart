import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/demo_director.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/courier/courier_app.dart';
import 'package:gryff/features/courier/parts/words.dart';
import 'package:gryff/features/shell/app_shell.dart';
import 'package:gryff/main.dart';
import 'package:gryff/ui/kit.dart';

import '../shots/harness.dart';

void main() {
  late List<Restaurant> restaurants;
  late BaselGeo geo;
  late GryffStore store;
  late Duration later;

  setUpAll(() async {
    await loadAppFonts();
    restaurants = await loadCatalog(rootBundle);
    geo = await BaselGeo.load(rootBundle);
  });

  setUp(() {
    later = Duration.zero;
    store = GryffStore(restaurants: restaurants, geo: geo, clock: () => DateTime.now().add(later))
      ..role = AppRole.courier
      ..autopilot = false;
  });

  test('German street names bend after "zur" and "zum"', () {
    expect(zurStrasse('Clarastrasse'), 'zur Clarastrasse');
    expect(zurStrasse('Mittlere Strasse'), 'zur Mittleren Strasse');
    expect(zurStrasse('Lange Gasse'), 'zur Langen Gasse');
    expect(zurStrasse('Freie Strasse'), 'zur Freien Strasse');
    expect(zurStrasse('Unterer Rheinweg'), 'zum Unteren Rheinweg');
    expect(zurStrasse('Hohe Winde-Strasse'), 'zur Hohe Winde-Strasse');
    expect(zurStrasse('Am Krayenrain'), 'Richtung Am Krayenrain');
    expect(zurStrasse('An der hohlen Gasse'), 'Richtung An der hohlen Gasse');
  });

  Future<void> settle(WidgetTester tester) => pumpFor(tester, const Duration(milliseconds: 600));

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GryffScope(
        store: store,
        child: MaterialApp(theme: gryffTheme(dark: true), home: const CourierApp()),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  /// A Kiatoria order in the oven, paid by TWINT, tip CHF 2.
  Order cooking({bool beer = false}) {
    final dishes = store.restaurant('kiatoria').dishes;
    store.addToBasket(Line(dish: dishes.firstWhere((d) => d.alcohol == 0), unitPrice: 20));
    if (beer) store.addToBasket(Line(dish: dishes.firstWhere((d) => d.alcohol > 0), unitPrice: 8));
    final order = store.placeOrder(tip: 2);
    store.accept(order, 12);
    return order;
  }

  Order offered({bool beer = false}) {
    final order = cooking(beer: beer);
    if (store.me.isPartner) {
      store.request(order, store.partner(store.me.partnerId)!);
      expect(store.dispatch(order, store.me), isTrue);
    } else {
      expect(store.offer(order, store.me), isTrue);
    }
    return order;
  }

  void toDoor(Order order) => store
    ..acceptOffer(order)
    ..arriveAtRestaurant(order)
    ..markReady(order)
    ..confirmPickup(order)
    ..arriveAtCustomer(order);

  testWidgets('duty on and off', (tester) async {
    await open(tester);
    await tap(tester, 'Go off duty');
    expect(store.me.online, isFalse);
    expect(find.text('Your position is not shared.'), findsOneWidget);
    await tap(tester, 'Go on duty');
    expect(store.me.online, isTrue);
    expect(find.text('Only City Cars sees where you are.'), findsOneWidget);
  });

  testWidgets('a whole delivery, one step at a time', (tester) async {
    await open(tester);
    final order = offered();
    await settle(tester);
    expect(find.text('City Cars has a delivery for you'), findsOneWidget);
    expect(find.textContaining(order.customer), findsNothing, reason: 'no name before accepting');
    expect(
      find.textContaining(order.place.line.split(',').first),
      findsNothing,
      reason: 'no house number either',
    );
    expect(find.text('Position shared'), findsNothing);

    await tap(tester, 'Accept');
    expect(order.courierState, CourierState.toRestaurant);
    expect(find.text('Position shared'), findsOneWidget);
    await tap(tester, 'I am here');
    expect(find.text(order.number), findsOneWidget);
    await tap(tester, 'Picked up');
    expect(order.courierState, CourierState.atRestaurant, reason: 'the kitchen is not ready');
    store.markReady(order);
    await settle(tester);
    await tap(tester, 'Picked up');
    expect(order.courierState, CourierState.toCustomer);
    await tap(tester, 'I am here');
    expect(find.text(order.customer), findsOneWidget);

    await tester.drag(find.byType(SwipeAction), const Offset(330, 0));
    await settle(tester);
    expect(order.phase, OrderPhase.delivered);
    expect(find.text('Thank you, Arben'), findsOneWidget);
    expect(find.text('CHF 2.00'), findsOneWidget);
    expect(find.textContaining(order.customer), findsNothing, reason: 'the name goes with the drop-off');
    expect(find.text('Position shared'), findsNothing);
    await tap(tester, 'Back to the map');
    expect(find.text('Waiting for a delivery'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('declining leaves no trace, running out says a kind word', (tester) async {
    await open(tester);
    final first = offered();
    await settle(tester);
    await tap(tester, 'Decline');
    expect(first.courierId, isNull);
    expect(find.text('Waiting for a delivery'), findsOneWidget);
    expect(find.textContaining('ran out'), findsNothing);

    final second = offered();
    await settle(tester);
    later = GryffStore.offerTime + const Duration(seconds: 1);
    store.tick();
    await settle(tester);
    expect(second.partnerId, 'citycars', reason: 'the question is back at the company');
    expect(find.textContaining('No problem, another one will come.'), findsOneWidget);
  });

  testWidgets('an own courier gives an accepted job back', (tester) async {
    store.meId = 'o-luca';
    await open(tester);
    final order = offered();
    await settle(tester);
    await tap(tester, 'Accept');
    await tap(tester, 'Problem?');
    await tap(tester, 'Give the delivery back');
    await tap(tester, 'Give the delivery back');
    expect(order.needsCourier, isTrue);
    expect(store.me.free, isTrue);
    expect(find.text('Waiting for a delivery'), findsOneWidget);
    expect(find.textContaining('no longer needed'), findsNothing);
  });

  testWidgets('floor and bell are in German on the ride, in the help and at the door', (tester) async {
    store.lang = Lang.de;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GryffApp(store: store));
    await settle(tester);
    final order = offered();
    store
      ..acceptOffer(order)
      ..arriveAtRestaurant(order)
      ..markReady(order)
      ..confirmPickup(order);
    await settle(tester);
    final german = find.textContaining('3. Stock, Klingel «Meier»');
    final english = find.textContaining('3rd floor');
    expect(english, findsNothing, reason: 'on the ride');
    expect(german, findsOneWidget);
    await tap(tester, 'Problem?');
    await tap(tester, 'Ich finde die Adresse nicht');
    expect(english, findsNothing, reason: 'in the help');
    expect(german, findsNWidgets(2));
    await tap(tester, 'Weitermachen');
    store.arriveAtCustomer(order);
    await settle(tester);
    expect(english, findsNothing, reason: 'at the door');
    expect(german, findsOneWidget);
  });

  testWidgets('without an ID the alcohol goes back', (tester) async {
    await open(tester);
    final order = offered(beer: true);
    toDoor(order);
    await settle(tester);
    expect(find.byType(SwipeAction), findsNothing, reason: 'first the ID');
    await tap(tester, 'No ID or too young');
    expect(order.alcoholKept, isTrue);
    expect(find.textContaining('gets CHF 8.00 back'), findsOneWidget);
    expect(find.byType(SwipeAction), findsOneWidget);
  });

  testWidgets('old enough goes on to the handover', (tester) async {
    await open(tester);
    final order = offered(beer: true);
    toDoor(order);
    await settle(tester);
    await tap(tester, 'Old enough');
    expect(order.alcoholKept, isFalse);
    expect(find.text('Hand it over in person'), findsOneWidget);
  });

  testWidgets('the desk accepts, sends a driver, and declines', (tester) async {
    store.beDispatcher('citycars');
    await open(tester);
    final order = cooking();
    store.request(order, store.partner('citycars')!);
    await settle(tester);
    await tap(tester, 'Accept, choose a driver');
    await tap(tester, 'Selin');
    await tap(tester, 'Send Selin');
    expect(order.courierId, 'p-selin');
    expect(find.textContaining('Has not answered yet'), findsOneWidget);

    final other = cooking();
    store.request(other, store.partner('citycars')!);
    await settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await settle(tester);
    await tap(tester, 'Decline');
    expect(other.needsCourier, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await settle(tester);
    expect(find.textContaining('Nothing open'), findsOneWidget);
  });

  testWidgets('a request can run out while the desk looks at the list', (tester) async {
    store.beDispatcher('rhyvelo');
    await open(tester);
    store.request(cooking(), store.partner('rhyvelo')!);
    await settle(tester);
    await tap(tester, 'Accept, choose a driver');
    later = GryffStore.offerTime + const Duration(seconds: 1);
    store.tick();
    await settle(tester);
    expect(find.textContaining('ran out'), findsOneWidget);
    await tap(tester, 'Close');
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await settle(tester);
    expect(find.textContaining('Nothing open'), findsOneWidget);
  });

  testWidgets('when nobody can go, the reasons stay readable', (tester) async {
    store.beDispatcher('citycars');
    await open(tester);
    final drivers = store.driversOf('citycars');
    for (final driver in drivers) {
      store.setOnline(driver, false);
    }
    final order = cooking();
    store.request(order, store.partner('citycars')!);
    await settle(tester);
    await tap(tester, 'Accept, choose a driver');
    final reasons = find.descendant(of: find.byType(BottomSheet), matching: find.text('Off duty'));
    expect(reasons, findsNWidgets(drivers.length));

    final dimmed = find.ancestor(of: reasons.first, matching: find.byType(Opacity)).evaluate();
    final opacity = dimmed.fold(1.0, (all, e) => all * (e.widget as Opacity).opacity);
    final ground = GPalette.dark.surface;
    final ink = Color.lerp(ground, tester.widget<Text>(reasons.first).style!.color, opacity)!;
    final contrast = (ink.computeLuminance() + 0.05) / (ground.computeLuminance() + 0.05);
    expect(contrast, greaterThanOrEqualTo(4.5), reason: 'small text that says why');

    await tap(tester, 'Close');
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the demo brings work by itself, for couriers and for the desk', (tester) async {
    store.autopilot = true;
    final director = DemoDirector(store);
    Future<void> run(int seconds) async {
      for (var i = 0; i < seconds; i++) {
        later += const Duration(seconds: 1);
        director.step();
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    for (final id in ['p-arben', 'p-timo', 'o-luca']) {
      store.beCourier(id);
      await open(tester);
      await run(20);
      expect(find.text('Accept'), findsOneWidget, reason: '$id gets an offer');
      await tap(tester, 'Decline');
    }
    store.beDispatcher('rhyvelo');
    await run(14);
    expect(find.text('Accept, choose a driver'), findsWidgets);
  });

  testWidgets('switch person and language in the profile', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Profile of Arben'));
    await settle(tester);
    expect(find.text('Arben works for City Cars'), findsOneWidget);
    await tap(tester, 'DE');
    expect(store.lang.name, 'de');
    await tap(tester, 'Demo: be somebody else');
    await tap(tester, 'Mina');
    expect(store.meId, 'o-mina');
    expect(find.text('On duty for Kiatoria'), findsOneWidget);
  });

  testWidgets('from the first screen through a whole day, with the demo playing the others', (tester) async {
    store
      ..role = null
      ..autopilot = true;
    final director = DemoDirector(store);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GryffScope(
        store: store,
        child: MaterialApp(theme: gryffTheme(), home: const AppShell()),
      ),
    );
    await settle(tester);

    /// One second at a time until [text] is on screen.
    Future<void> until(String text, {int seconds = 120}) async {
      for (var i = 0; i < seconds && find.text(text).evaluate().isEmpty; i++) {
        later += const Duration(seconds: 1);
        director.step();
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(text), findsOneWidget, reason: 'waited $seconds seconds for "$text"');
      await settle(tester);
    }

    await tap(tester, 'Deliver');
    expect(find.text('On duty for City Cars'), findsOneWidget);
    for (var round = 0; round < 2; round++) {
      await until('Accept');
      final order = store.jobOf(store.me)!;
      await tap(tester, 'Accept');
      // Nobody taps: the ride itself arrives.
      await until('Order number');
      expect(order.courierState, CourierState.atRestaurant);
      await until('The food is ready');
      await tap(tester, 'Picked up');
      await until(order.customer);
      if (order.minAge > 0) await tap(tester, 'Old enough');

      // A look at the other side and back does not lose the step.
      await tap(tester, 'Restaurant');
      expect(store.role, AppRole.restaurant);
      await tester.tap(find.text('Courier').first);
      await settle(tester);
      expect(store.jobOf(store.me)?.id, order.id);
      expect(find.text(order.customer), findsOneWidget);
      if (order.minAge > 0 && find.text('Old enough').evaluate().isNotEmpty) await tap(tester, 'Old enough');
      await tester.drag(find.byType(SwipeAction), const Offset(330, 0));
      await settle(tester);
      expect(order.phase, OrderPhase.delivered);
      expect(find.text('Thank you, Arben'), findsOneWidget);
      // The next offer comes without going back to the map first.
    }
    await until('Accept');
    await tap(tester, 'Decline');
    expect(find.text('Waiting for a delivery'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('at a control the employer card is two taps away, also on a delivery', (tester) async {
    await open(tester);
    final order = offered();
    store.acceptOffer(order);
    await settle(tester);
    await tap(tester, 'Problem?');
    await tap(tester, 'Police or other check');
    expect(find.text('works for City Cars'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester);
    expect(find.text('I am here'), findsOneWidget);
  });

  testWidgets('kept alcohol is still mentioned after the drop-off', (tester) async {
    await open(tester);
    final order = offered(beer: true);
    toDoor(order);
    await settle(tester);
    await tap(tester, 'No ID or too young');
    await tester.drag(find.byType(SwipeAction), const Offset(330, 0));
    await settle(tester);
    expect(find.text('Now bring the alcohol back to Kiatoria.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('nobody waits in the Rhine', (tester) async {
    await open(tester);
    final elena = store.courier('p-elena')!;
    final house = geo.nearestAddress(elena.position).position;
    expect(store.metersBetween(elena.position, house), lessThan(80));
  });
}
