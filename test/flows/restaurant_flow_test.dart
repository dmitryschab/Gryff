import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/demo_director.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/restaurant/couriers/courier_form.dart';
import 'package:gryff/features/restaurant/couriers/partner_sheet.dart';
import 'package:gryff/features/restaurant/dispatch/dispatch_sheet.dart';
import 'package:gryff/features/restaurant/menu/dish_sheet.dart';
import 'package:gryff/features/restaurant/menu/facts_sheet.dart';
import 'package:gryff/features/restaurant/menu/menu_preview.dart';
import 'package:gryff/features/restaurant/orders/decline_sheet.dart';
import 'package:gryff/features/restaurant/orders/new_order_alert.dart';
import 'package:gryff/features/restaurant/orders/order_items.dart';
import 'package:gryff/features/restaurant/orders/order_page.dart';
import 'package:gryff/features/restaurant/orders/order_papers.dart';
import 'package:gryff/features/restaurant/restaurant_app.dart';
import 'package:gryff/features/restaurant/restaurant_header.dart';
import 'package:gryff/features/restaurant/settings/settings_page.dart';
import 'package:gryff/features/shell/app_shell.dart';
import 'package:gryff/ui/kit.dart';

import '../shots/harness.dart';

/// Walks through the restaurant role like an operator does.
void main() {
  late BaselGeo geo;
  late GryffStore store;

  setUpAll(() async {
    await loadAppFonts();
    geo = await BaselGeo.load(rootBundle);
  });

  setUp(() async {
    store = GryffStore(restaurants: await loadCatalog(rootBundle), geo: geo)..enter(AppRole.restaurant);
  });

  List<Order> orders() => store.ordersOf('kiatoria');
  Order waiting() => orders().firstWhere((o) => o.active && o.kitchen == KitchenState.waiting);

  Future<void> open(WidgetTester tester) => shoot(
    tester,
    'restaurant_flow',
    const RestaurantApp(),
    wrap: (child) => GryffScope(store: store, child: child),
  );

  Future<void> tap(WidgetTester tester, Finder what) async {
    if (what.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(what.last);
      await tester.pump();
    }
    await tester.tap(what.hitTestable().first);
    await pumpFor(tester, const Duration(milliseconds: 500));
  }

  testWidgets('accept, ask the own courier, take back, book a company, ready', (tester) async {
    await open(tester);
    final order = waiting();
    await tap(tester, find.text('15'));
    await tap(tester, find.textContaining('Accept, ready in 15'));
    expect(order.kitchen, KitchenState.cooking);
    expect(order.prepMinutes, 15);

    // The toast leads straight to the choice.
    await tap(tester, find.text('Who delivers?').hitTestable());
    expect(find.text('Choose who delivers'), findsOneWidget);
    await tap(tester, find.text('Luca'));
    await tap(tester, find.text('Ask Luca'));
    final asked = orders().firstWhere((o) => o.courierState == CourierState.offered);
    expect(asked.courierId, 'o-luca');
    expect(find.text('Waiting for Luca'), findsOneWidget);

    await tap(tester, find.text('Take back'));
    expect(asked.courierState, CourierState.none);

    // Let the toast go first.
    await pumpFor(tester, const Duration(seconds: 6));
    await tap(tester, find.text('Who delivers?'));
    await tap(tester, find.text('City Cars'));
    await tap(tester, find.text('Request delivery from City Cars'));
    final booked = orders().firstWhere(
      (o) => o.partnerId == 'citycars' && o.courierState == CourierState.offered,
    );
    expect(find.text('Waiting for City Cars'), findsOneWidget);

    // The company has picked a driver, but the driver has not confirmed yet: no name.
    final driver = store.driversFor(booked, 'citycars').first.courier!;
    store.dispatch(booked, driver);
    await tester.pump();
    expect(find.text('Waiting for City Cars'), findsOneWidget);
    expect(find.textContaining(driver.name), findsNothing);
    store.acceptOffer(booked);
    await tester.pump();
    expect(find.text('${driver.name} from City Cars'), findsOneWidget);

    store.releaseCourier(booked);
    store.request(booked, store.partner('citycars')!);
    store.declineRequest(booked);
    await tester.pump();
    expect(find.text('City Cars has declined. Choose someone else.'), findsOneWidget);
  });

  testWidgets('one order from the first tap to the numbers, others play their part', (tester) async {
    store = GryffStore(
      restaurants: await tester.runAsync(() => loadCatalog(rootBundle)) ?? const [],
      geo: geo,
      clock: tester.binding.clock.now,
    );
    final director = DemoDirector(store);
    await shoot(
      tester,
      'restaurant_flow',
      const AppShell(),
      wrap: (child) => GryffScope(store: store, child: child),
    );
    Future<void> live(int seconds) async {
      for (var i = 0; i < seconds * 2; i++) {
        director.step();
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    /// Lets the demo run until [done], but not for ever.
    Future<void> until(bool Function() done, String what) async {
      for (var i = 0; i < 240 && !done(); i++) {
        await live(1);
      }
      expect(done(), isTrue, reason: what);
    }

    await tap(tester, find.text('Run a restaurant'));
    final order = waiting();
    await tap(tester, find.text('10'));
    await tap(tester, find.textContaining('Accept, ready in 10'));
    // Straight from the message into the choice.
    await tap(tester, find.byType(GTextAction).hitTestable().last);
    expect(find.text('Who delivers?'), findsWidgets);
    await tap(tester, find.text('Rhy Velo').hitTestable());
    await tap(tester, find.text('Request delivery from Rhy Velo'));
    expect((order.partnerId, order.courierState), ('rhyvelo', CourierState.offered));

    await until(() => order.courierState == CourierState.toRestaurant, 'the company sends somebody');
    final rider = store.courierOf(order)!;
    // The page of the order: open it, warn the courier about the time, then finish cooking.
    await tap(tester, find.text(order.number));
    await live(1);
    expect(find.text('${rider.name} from Rhy Velo').hitTestable(), findsOneWidget);
    await tap(tester, find.text('5 minutes more'));
    expect(order.prepMinutes, 15);
    await until(() => order.courierState == CourierState.atRestaurant, 'the courier arrives');
    await tester.pump();
    expect(find.text('Is here and waits for the food'), findsOneWidget);
    await tap(tester, find.text('Ready'));
    await until(() => order.courierState == CourierState.toCustomer, 'the courier takes the bag');
    await tester.pump();
    expect(find.text('Take back'), findsNothing);
    await until(() => order.phase == OrderPhase.delivered, 'the customer gets the food');
    expect(find.text('Delivered'), findsWidgets);

    // Five from the start, the one that was on the way, and this one.
    expect(store.week('kiatoria').last.orders, 7);
    await tester.tap(find.bySemanticsLabel('Back'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tap(tester, find.text('Numbers'));
    if (find.text('Later').evaluate().isNotEmpty) await tap(tester, find.text('Later'));
    expect(find.text('Rhy Velo'), findsOneWidget);
    expect(find.text('7'), findsWidgets);
  });

  testWidgets('a new order is announced to somebody who reads further down', (tester) async {
    await open(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump();
    final order = store.spawnOrder('kiatoria');
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('New order'), findsNothing);
    expect(find.textContaining('New order from'), findsOneWidget);
    await tap(tester, find.text('Show'));
    expect(find.text(order.customer).hitTestable(), findsWidgets);
  });

  testWidgets('every restaurant and every tab fit on a small phone with very large text', (tester) async {
    store.lang = Lang.de;
    await shoot(
      tester,
      'restaurant_flow',
      const RestaurantApp(),
      size: const Size(360, 740),
      textScale: 1.5,
      lang: Lang.de,
      wrap: (child) => GryffScope(store: store, child: child),
    );
    for (final r in store.restaurants) {
      store.operate(r.id);
      for (final tab in ['Kuriere', 'Speisekarte', 'Zahlen', 'Bestellungen']) {
        await tester.tap(find.text(tab).hitTestable().last);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -500), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull, reason: '${r.name}, $tab');
      }
      final open = store.ordersOf(r.id).firstWhere((o) => o.needsCourier && o.kitchen != KitchenState.waiting);
      showDispatch(tester.element(find.byType(RestaurantHeader)), open);
      await pumpFor(tester, const Duration(milliseconds: 400));
      expect(find.text('Wer liefert?'), findsWidgets);
      expect(tester.takeException(), isNull, reason: r.name);
      Navigator.of(tester.element(find.byType(RestaurantHeader))).pop();
      await pumpFor(tester, const Duration(milliseconds: 400));
    }
  });

  testWidgets('every page and sheet fits on a small phone with very large text', (tester) async {
    final beer = store.restaurant('kiatoria').dishes.firstWhere((d) => d.alcohol == 16);
    store
      ..lang = Lang.de
      ..addToBasket(Line(dish: beer, unitPrice: beer.price))
      ..placeOrder(tip: 2, kitchenNote: 'Bitte ohne Zwiebeln und mit viel Sauce', courierNote: 'Zweimal klingeln');
    await shoot(
      tester,
      'restaurant_flow',
      const RestaurantApp(),
      size: const Size(360, 740),
      textScale: 1.5,
      lang: Lang.de,
      wrap: (child) => GryffScope(store: store, child: child),
    );
    final context = tester.element(find.byType(RestaurantHeader));
    final sheets = <String, VoidCallback>{
      for (final o in orders()) ...{
        'order ${o.number}': () => openOrder(context, o),
        'receipt ${o.number}': () => showReceipt(context, o),
        'slip ${o.number}': () => showSlip(context, o),
      },
      'alert': () => showNewOrderAlert(context, waiting(), onShow: () {}),
      'decline': () => showDecline(context, waiting()),
      for (final p in store.partners) p.name: () => showPartner(context, p),
      for (final c in store.team('kiatoria')) c.name: () => showCourier(context, c),
      'new courier': () => showCourierForm(context),
      'dish': () => showDish(context, beer),
      'details': () => showFacts(context, beer),
      'preview': () => openMenuPreview(context, store.restaurant('kiatoria')),
      'settings': () =>
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
    };
    for (final MapEntry(key: name, value: show) in sheets.entries) {
      show();
      await pumpFor(tester, const Duration(milliseconds: 500));
      for (var i = 0; i < 4; i++) {
        await tester.dragFrom(const Offset(180, 560), const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: name);
      Navigator.of(context).popUntil((route) => route.isFirst);
      await pumpFor(tester, const Duration(milliseconds: 500));
    }
  });

  testWidgets('decline needs a reason', (tester) async {
    await open(tester);
    final order = waiting();
    await tap(tester, find.text('Decline'));
    await tap(tester, find.text('Decline order'));
    expect(order.active, isTrue);
    await tap(tester, find.text('We close soon'));
    await tap(tester, find.text('Decline order'));
    expect(order.end, OrderEnd.declined);
    expect(order.endReason?.de, 'Wir schliessen bald');
  });

  testWidgets('a new order fills the screen on another tab and leaves when it is cancelled', (tester) async {
    await open(tester);
    await tap(tester, find.text('Numbers'));
    final order = store.spawnOrder('kiatoria');
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('New order'), findsOneWidget);
    store.cancel(order);
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('New order'), findsNothing);

    store.spawnOrder('kiatoria');
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tap(tester, find.text('Show order'));
    expect(find.textContaining('Accept, ready in'), findsWidgets);
  });

  /// Two beers and [more] other dishes, ordered by the customer.
  Order beerAnd(int more) {
    final dishes = store.restaurant('kiatoria').dishes.toList();
    final beer = dishes.firstWhere((d) => d.alcohol == 16);
    store.addToBasket(Line(dish: beer, unitPrice: beer.price, quantity: 2));
    for (final d in dishes.where((d) => d.alcohol == 0).take(more)) {
      store.addToBasket(Line(dish: d, unitPrice: d.price));
    }
    return store.placeOrder();
  }

  testWidgets('the plate of the new order alert never lies behind the dishes', (tester) async {
    final order = beerAnd(6);
    for (final (size, scale) in [(const Size(412, 915), 1.0), (const Size(360, 640), 1.3)]) {
      await shoot(
        tester,
        'restaurant_flow',
        const RestaurantApp(),
        size: size,
        textScale: scale,
        lang: Lang.de,
        wrap: (child) => GryffScope(store: store, child: child),
      );
      final context = tester.element(find.byType(RestaurantHeader));
      showNewOrderAlert(context, order, onShow: () {});
      await pumpFor(tester, const Duration(milliseconds: 500));
      final dishes = tester.getRect(find.byType(OrderItems));
      // Without any room left there is no plate.
      final plates = find.byType(PlateImage);
      if (scale == 1) expect(tester.getRect(plates).height, greaterThan(250));
      for (var i = 0; i < plates.evaluate().length; i++) {
        final plate = tester.getRect(plates.at(i));
        expect(plate.overlaps(dishes), isFalse, reason: '$size: plate $plate, dishes $dishes');
      }
      // As dark as the dishes, because grey is hard to read on the colour.
      expect(tester.widget<Text>(find.text('und noch 3')).style?.color, isNot(GColors.slate));
      Navigator.of(context).pop();
      await pumpFor(tester, const Duration(milliseconds: 500));
    }
  });

  testWidgets('floor and bell are in German on the page of an order and on its slip', (tester) async {
    final order = beerAnd(1);
    await shoot(
      tester,
      'restaurant_flow',
      const RestaurantApp(),
      lang: Lang.de,
      wrap: (child) => GryffScope(store: store, child: child),
    );
    openOrder(tester.element(find.byType(RestaurantHeader)), order);
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('3. Stock, Klingel «Meier»'), findsOneWidget);
    await tester.drag(find.byType(OrderPage), const Offset(0, -900));
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tap(tester, find.text('Zettel für die Tasche'));
    expect(find.text('3. Stock, Klingel «Meier»').hitTestable(), findsOneWidget);
    expect(find.textContaining('3rd floor'), findsNothing);
  });

  testWidgets('a declined order tells that the money goes back and has no receipt', (tester) async {
    final order = beerAnd(1);
    store.decline(order, const Txt('We close soon', 'Wir schliessen bald'));
    await open(tester);
    openOrder(tester.element(find.byType(RestaurantHeader)), order);
    await pumpFor(tester, const Duration(milliseconds: 500));
    Finder onPage(Finder what) => find.descendant(of: find.byType(OrderPage), matching: what);
    expect(onPage(find.text('Goes back to the customer')), findsOneWidget);
    expect(onPage(find.textContaining('Paid with')), findsNothing);
    await tester.drag(find.byType(OrderPage), const Offset(0, -900));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(onPage(find.text('You declined: We close soon')).hitTestable(), findsOneWidget);
    expect(onPage(find.text('Receipt with VAT')), findsNothing);
  });

  testWidgets('the page of an order shows the total without the alcohol that came back', (tester) async {
    final order = beerAnd(1);
    store
      ..accept(order, 10)
      ..offer(order, store.courier('o-luca')!)
      ..acceptOffer(order)
      ..arriveAtRestaurant(order)
      ..markReady(order)
      ..confirmPickup(order)
      ..arriveAtCustomer(order)
      ..keepAlcohol(order)
      ..confirmDelivered(order);
    await open(tester);
    openOrder(tester.element(find.byType(RestaurantHeader)), order);
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(order.refund, greaterThan(0));
    Finder onPage(double amount) =>
        find.descendant(of: find.byType(OrderPage), matching: find.text(chf(amount)));
    expect(onPage(order.total - order.refund), findsOneWidget);
    expect(onPage(order.total), findsNothing);
    expect(onPage(-order.refund), findsOneWidget);
  });

  testWidgets('a pickup order with beer is handed over after the ID check', (tester) async {
    final beer = store.restaurant('kiatoria').dishes.firstWhere((d) => d.alcohol == 16);
    store.addToBasket(Line(dish: beer, unitPrice: beer.price));
    final order = store.placeOrder(pickup: true);
    store
      ..accept(order, 10)
      ..markReady(order);
    await open(tester);
    await tap(tester, find.text('Hand over to Sam M.'));
    expect(order.active, isTrue);
    await tap(tester, find.text('ID checked, hand over'));
    expect(order.phase, OrderPhase.pickedUp);
  });

  testWidgets('add, change and remove somebody of the own team', (tester) async {
    await open(tester);
    await tap(tester, find.text('Couriers'));
    await tap(tester, find.text('Add'));
    await tap(tester, find.text('Add and invite'));
    expect(find.text('Enter a first name.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'Tim');
    await tester.enterText(find.byType(EditableText).last, '+41 79 000 00 01');
    await tap(tester, find.text('Cargo bike'));
    await tap(tester, find.text('Add and invite'));
    final tim = store.team('kiatoria').last;
    expect((tim.name, tim.vehicle), ('Tim', Vehicle.cargo));
    await tester.tapAt(const Offset(200, 40));
    await pumpFor(tester, const Duration(milliseconds: 500));

    await tap(tester, find.text('Tim'));
    await tester.enterText(find.byType(EditableText).first, 'Timo');
    await tap(tester, find.text('Save'));
    expect(tim.name, 'Timo');
    await tap(tester, find.text('Timo'));
    await tap(tester, find.text('Remove from the team'));
    await tap(tester, find.text('Remove'));
    expect(store.team('kiatoria'), isNot(contains(tim)));
  });

  testWidgets('sold out, new price, allergens and origin, and the reset brings the catalog back', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Menu'));
    const name = 'Sushi burger with salmon and mango';
    Dish dish() => store.restaurant('kiatoria').dishes.firstWhere((d) => d.name.en == name);
    await tap(tester, find.text(name));
    await tester.enterText(find.byType(EditableText).last, '26,50');
    await tester.pump();
    await tap(tester, find.text('Save'));
    expect(store.priceOf(dish()), 26.5);
    await tap(tester, find.text('Available'));
    expect(store.soldOut, contains(dish().id));

    await pumpFor(tester, const Duration(seconds: 4));
    await tap(tester, find.text('Enter allergens and origin'));
    await tap(tester, find.text('Fish'));
    await tap(tester, find.text('Milk'));
    await tester.enterText(find.byType(EditableText).last, 'Salmon: Norway');
    await tester.pump();
    await tap(tester, find.text('Confirm'));
    expect(dish().allergens, ['fish', 'milk']);
    expect(dish().origin?.en, 'Salmon: Norway');
    expect(find.text('Fish, Milk'), findsOneWidget);
    store.reset();
    expect(dish().allergens, isNull);
  });

  testWidgets('closed, busy, another restaurant', (tester) async {
    await open(tester);
    await tap(tester, find.bySemanticsLabel('Accept orders'));
    expect(store.isOpen('kiatoria'), isFalse);
    await tap(tester, find.text('+20 min'));
    expect(store.busyMinutes['kiatoria'], 20);
    await tap(tester, find.text('Kiatoria'));
    await tap(tester, find.text('Forno Dodici'));
    expect(store.operatorRestaurantId, 'forno');
    expect(find.text('Forno Dodici'), findsOneWidget);
    // Nobody is shown an alert for the orders that fill the new board.
    expect(find.text('New order'), findsNothing);
  });

  testWidgets('two minutes of the living demo, then an order from the customer side', (tester) async {
    store = GryffStore(
      restaurants: await tester.runAsync(() => loadCatalog(rootBundle)) ?? const [],
      geo: geo,
      clock: tester.binding.clock.now,
    )..enter(AppRole.restaurant);
    final director = DemoDirector(store);
    await shoot(
      tester,
      'restaurant_flow',
      const AppShell(),
      wrap: (child) => GryffScope(store: store, child: child),
    );
    Future<void> live(int seconds) async {
      for (var i = 0; i < seconds * 2; i++) {
        director.step();
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    final riding = orders().firstWhere((o) => o.courierState == CourierState.toCustomer);
    await tap(tester, find.text(riding.number));
    await live(50);
    expect(riding.phase, OrderPhase.delivered);
    await tester.tap(find.bySemanticsLabel('Back'));
    await live(10);

    await tap(tester, find.text('Couriers').hitTestable());
    final job = orders().firstWhere((o) => o.needsCourier && o.kitchen != KitchenState.waiting);
    store.offer(job, store.courier('o-luca')!);
    await live(50);
    if (find.text('Later').evaluate().isNotEmpty) await tap(tester, find.text('Later'));

    store.enter(AppRole.customer);
    await live(1);
    final dish = store.restaurant('kiatoria').dishes.first;
    store
      ..addToBasket(Line(dish: dish, unitPrice: dish.price))
      ..placeOrder();
    store.enter(AppRole.restaurant);
    await live(1);
    expect(find.text('New order'), findsOneWidget);
    expect(find.textContaining('Sam M.'), findsWidgets);
  });

  test('the words never treat a partner as own staff', () {
    final banned = RegExp(
      r"\b(assign\w*|shifts?|our couriers|your driver|must accept|freelanc\w*|be your own boss|zuweis\w*|schicht\w*|unsere kuriere|dein fahrer)\b",
      caseSensitive: false,
    );
    for (final file in Directory('lib/features/restaurant').listSync(recursive: true).whereType<File>()) {
      final text = file.readAsStringSync();
      expect(banned.firstMatch(text)?.group(0), isNull, reason: file.path);
      expect(text, isNot(contains('\u00DF')), reason: file.path);
    }
  });
}
