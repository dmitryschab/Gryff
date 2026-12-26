import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/demo_director.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/client/basket/basket_bar.dart';
import 'package:gryff/features/client/basket/checkout_page.dart';
import 'package:gryff/features/client/client_app.dart';
import 'package:gryff/features/client/common/labels.dart';
import 'package:gryff/features/client/restaurant/menu_tabs.dart';
import 'package:gryff/features/client/restaurant/restaurant_page.dart';
import 'package:gryff/features/client/search/search_query.dart';
import 'package:gryff/features/client/tracking/tracking_page.dart';
import 'package:gryff/ui/kit.dart';

import '../core/fake_geo.dart';
import '../shots/harness.dart';

/// The customer's way through the app with real taps, while the demo plays
/// the restaurant and the courier.
void main() {
  late List<Restaurant> restaurants;
  late GryffStore store;
  late DateTime time;

  setUpAll(() async {
    await loadAppFonts();
    restaurants = await loadCatalog(rootBundle);
  });

  setUp(() {
    time = DateTime(2026, 12, 26, 19);
    store = GryffStore(
      restaurants: restaurants,
      geo: FakeGeo(),
      clock: () => time,
    )..role = AppRole.customer;
  });

  Future<void> pass(WidgetTester tester, Duration duration) async {
    const step = Duration(milliseconds: 250);
    for (var left = duration; left > Duration.zero; left -= step) {
      time = time.add(step);
      await tester.pump(step);
    }
  }

  /// The app in the language of the store, which the profile can change.
  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(412, 915),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      GryffScope(
        store: store,
        child: Builder(
          builder: (context) => LangScope(
            lang: GryffScope.of(context).lang,
            child: MaterialApp(theme: gryffTheme(), home: const ClientApp()),
          ),
        ),
      ),
    );
    await pass(tester, const Duration(milliseconds: 500));
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    if (what.evaluate().isEmpty) {
      // Below the fold of the page in front.
      final page = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(what, 200, scrollable: page.last);
    }
    await tester.ensureVisible(what.first);
    await tester.pump();
    await tester.tap(what.first);
    await pass(tester, const Duration(milliseconds: 1000));
  }

  /// Amounts on buttons do not break after "CHF".
  Finder button(String words, num sum) => find.text('$words ${amount(sum)}');

  /// The demo plays on until the order has reached this phase.
  Future<void> until(WidgetTester tester, Order order, OrderPhase phase) async {
    final director = DemoDirector(store);
    for (var i = 0; i < 400 && order.phase != phase; i++) {
      director.step();
      await pass(tester, const Duration(milliseconds: 500));
    }
    expect(order.phase, phase);
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  void add(String id, {int quantity = 1}) {
    final dish = restaurants
        .expand((r) => r.dishes)
        .firstWhere((d) => d.id == id);
    store.addToBasket(
      Line(dish: dish, unitPrice: dish.price, quantity: quantity),
    );
  }

  testWidgets('order, follow, rate and order again', (tester) async {
    final director = DemoDirector(store);
    await start(tester);

    await tap(tester, find.text('Kiatoria'));
    await tap(tester, find.text('Sushi burger with salmon and mango'));
    expect(find.text('Kiatoria has not confirmed them yet.'), findsOneWidget);
    await tap(tester, find.byIcon(Icons.add_rounded).last);
    await tap(tester, button('Add for', 49.80));
    await pass(tester, const Duration(seconds: 1));
    expect(store.basketCount, 2);

    await tap(tester, find.byType(BasketBar));
    await tap(tester, find.text('Go to checkout'));
    // Nothing is preselected that costs money.
    expect(store.draft.tip, 0);
    await tap(tester, find.text('CHF 2.00'));
    final total =
        store
            .quote(store.restaurant('kiatoria'), subtotal: store.basketSubtotal)
            .total +
        2;
    await tap(tester, button('Order and pay', total));
    await pass(tester, const Duration(seconds: 1));

    final order = store.myLiveOrder!;
    expect(order.total, closeTo(total, 0.001));
    expect(order.tip, 2);
    expect(store.basket, isEmpty);
    expect(find.text('Sent to Kiatoria'), findsOneWidget);

    var vehicleTooEarly = false;
    for (var i = 0; i < 400 && order.active; i++) {
      director.step();
      await pass(tester, const Duration(milliseconds: 500));
      if (order.phase == OrderPhase.preparing &&
          find.bySemanticsLabel(RegExp('^Call ')).evaluate().isNotEmpty) {
        vehicleTooEarly = true;
      }
    }
    expect(order.phase, OrderPhase.delivered);
    expect(vehicleTooEarly, isFalse);
    await pass(tester, const Duration(seconds: 4));
    expect(find.text('Enjoy your meal!'), findsOneWidget);
    await tap(tester, find.byIcon(Icons.star_outline_rounded).at(3));
    expect(order.foodStars, 4);
    await tap(tester, find.text('Done'));

    await tap(tester, find.text('Orders'));
    await tap(tester, find.text('Order again'));
    expect(store.basketCount, 2);
    expect(find.text('Go to checkout'), findsOneWidget);
    await close(tester);
  });

  testWidgets('cancel before the restaurant answers', (tester) async {
    add('kiatoria_bali');
    final order = store.placeOrder();
    await start(tester);
    await tap(tester, find.text('Sent to Kiatoria'));
    await tap(tester, find.text('Cancel order'));
    await tap(tester, find.text('Cancel order').last);
    expect(order.phase, OrderPhase.cancelled);
    expect(find.text('Cancelled'), findsOneWidget);
    await tap(tester, find.text('Order it again'));
    expect(store.basketCount, 1);
    await close(tester);
  });

  testWidgets('a basket from another restaurant is only emptied after a yes', (
    tester,
  ) async {
    add('forno_ortolana');
    await start(tester);
    await tap(tester, find.text('Kiatoria'));
    await tap(tester, find.text('Bali Roll'));
    await tap(tester, button('Add for', 19.90));
    await tap(tester, find.text('Keep my basket'));
    expect(store.basketRestaurantId, 'forno');
    await tap(tester, find.text('Bali Roll'));
    await tap(tester, button('Add for', 19.90));
    await tap(tester, find.text('Empty and continue'));
    await pass(tester, const Duration(seconds: 1));
    expect(store.basketRestaurantId, 'kiatoria');
    await close(tester);
  });

  testWidgets('order again keeps the basket when everything is sold out', (
    tester,
  ) async {
    add('kiatoria_bali');
    await start(tester);
    final old = store.myOrders.first;
    for (final line in old.lines) {
      store.setSoldOut(line.dish.id, true);
    }
    await tap(tester, find.text('Orders'));
    await tap(tester, find.text('Order again'));
    expect(find.text('Start a new basket?'), findsNothing);
    expect(find.byType(RestaurantPage), findsOneWidget);
    expect(store.basketRestaurantId, 'kiatoria');
    await close(tester);
  });

  testWidgets('required options and the limit of extras', (tester) async {
    await start(tester);
    await tap(tester, find.text('Search'));
    await tester.enterText(find.byType(TextFormField).last, 'doner');
    await pass(tester, const Duration(milliseconds: 500));
    final doener = restaurants
        .expand((r) => r.dishes)
        .firstWhere((d) => d.id == 'kebab_doener');
    await tap(tester, find.text(doener.name.en));
    await tap(tester, find.text('Choose: Meat'));
    expect(store.basket, isEmpty);
    await tap(tester, find.text('Veal'));
    await tap(tester, find.text('Choose: Sauce'));
    await tap(tester, find.text('Garlic'));
    await tap(tester, find.text('Yoghurt and herbs'));
    // Two sauces are the most, the third stays off.
    await tap(tester, find.text('Hot chilli'));
    await tap(tester, button('Add for', 14.00));
    await pass(tester, const Duration(seconds: 1));
    final line = store.basket.single;
    expect(line.unitPrice, 14);
    expect(line.picks.map((c) => c.id), isNot(contains('chilli')));
    await close(tester);
  });

  testWidgets('alcohol is handed over in person', (tester) async {
    add('kiatoria_asahi');
    store.draft.leaveAtDoor = true;
    await start(tester);
    await tap(tester, find.byType(BasketBar));
    await tap(tester, find.text('Go to checkout'));
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(find.text('Alcohol, 16+'), findsOneWidget);
    await tap(tester, find.textContaining('Order and pay'));
    await pass(tester, const Duration(seconds: 1));
    expect(store.myLiveOrder!.leaveAtDoor, isFalse);
    await close(tester);
  });

  testWidgets('a closed restaurant takes no orders', (tester) async {
    store.setOpen('kiatoria', false);
    await start(tester);
    await tap(tester, find.text('Kiatoria'));
    await tap(tester, find.text('Bali Roll'));
    final button = tester.widget<GButton>(
      find.widgetWithText(GButton, 'Closed right now'),
    );
    expect(button.onPressed, isNull);
    await close(tester);
  });

  testWidgets('pickup has no delivery fee and no courier', (tester) async {
    add('kiatoria_bali');
    store.draft.pickup = true;
    final director = DemoDirector(store);
    await start(tester);
    await tap(tester, find.byType(BasketBar));
    await tap(tester, find.text('Go to checkout'));
    await tap(tester, button('Order and pay', 19.90));
    await pass(tester, const Duration(seconds: 1));
    final order = store.myLiveOrder!;
    for (var i = 0; i < 300 && order.active; i++) {
      director.step();
      await pass(tester, const Duration(milliseconds: 500));
    }
    expect(order.phase, OrderPhase.pickedUp);
    expect(order.courierId, isNull);
    await close(tester);
  });

  testWidgets('the thank-you waits for a customer who was elsewhere', (
    tester,
  ) async {
    add('kiatoria_bali');
    final order = store.placeOrder();
    await start(tester);
    expect(find.text('Sent to Kiatoria'), findsOneWidget);
    await until(tester, order, OrderPhase.delivered);
    await tap(tester, find.text('Enjoy your meal! How was it?'));
    expect(find.text('How was the food?'), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(find.text('Enjoy your meal! How was it?'), findsNothing);
    await close(tester);
  });

  testWidgets('the Räppli wait while another role is on screen', (
    tester,
  ) async {
    add('kiatoria_bali');
    final order = store.placeOrder()..deliveredAt = time;
    Widget app({required bool visible}) => GryffScope(
      store: store,
      child: TickerMode(
        enabled: visible,
        child: MaterialApp(
          theme: gryffTheme(),
          home: TrackingPage(orderId: order.id),
        ),
      ),
    );
    await tester.pumpWidget(app(visible: false));
    await pass(tester, const Duration(seconds: 5));
    expect(find.byType(RaeppliBurst), findsNothing);
    await tester.pumpWidget(app(visible: true));
    await tester.pump();
    expect(find.byType(RaeppliBurst), findsOneWidget);
    await close(tester);
  });

  testWidgets('no ID at the door: the beer goes back', (tester) async {
    add('kiatoria_bali');
    add('kiatoria_asahi');
    final order = store.placeOrder();
    await start(tester);
    await tap(tester, find.text('Sent to Kiatoria'));
    await until(tester, order, OrderPhase.arrived);
    expect(find.text('Please show your ID for the alcohol.'), findsOneWidget);
    store.keepAlcohol(order);
    await pass(tester, const Duration(seconds: 1));
    expect(find.textContaining('The alcohol goes back.'), findsOneWidget);
    store.confirmDelivered(order);
    await pass(tester, const Duration(seconds: 4));
    await tap(tester, find.text('Show the receipt'));
    expect(find.text('Home delivery without service'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('You paid in the end'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(chf(order.total - 8.5)), findsOneWidget);
    await close(tester);
  });

  testWidgets('the restaurant declines and another one is a tap away', (
    tester,
  ) async {
    add('kiatoria_bali');
    final order = store.placeOrder();
    await start(tester);
    await tap(tester, find.text('Sent to Kiatoria'));
    store.decline(order, const Txt('The kitchen is full.', 'Voll.'));
    await pass(tester, const Duration(seconds: 1));
    expect(find.text('The kitchen is full.'), findsOneWidget);
    await tap(tester, find.textContaining('Try '));
    expect(find.text('Popular'), findsWidgets);
    await close(tester);
  });

  testWidgets('a dish that sells out during the checkout is not ordered', (
    tester,
  ) async {
    add('kiatoria_bali');
    await start(tester);
    await tap(tester, find.byType(BasketBar));
    await tap(tester, find.text('Go to checkout'));
    store.setSoldOut('kiatoria_bali', true);
    await pass(tester, const Duration(milliseconds: 500));
    expect(find.textContaining('Just sold out'), findsOneWidget);
    await tester.tap(find.textContaining('Order and pay'));
    await pass(tester, const Duration(seconds: 2));
    expect(store.myLiveOrder, isNull);
    await close(tester);
  });

  testWidgets('tabs of the menu, and the plate that rolls into the basket', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Kiatoria'));
    int tab() => tester
        .widgetList<SliverPersistentHeader>(find.byType(SliverPersistentHeader))
        .map((h) => h.delegate)
        .whereType<MenuTabs>()
        .single
        .index;
    expect(tab(), 0);
    final menu = store.restaurant('kiatoria').menu;
    await tap(tester, find.text(menu[1].name.en).first);
    expect(tab(), 2);
    expect(
      tester.getTopLeft(find.text(menu[1].dishes.first.name.en).first).dy,
      inInclusiveRange(110, 260),
    );
    // Scrolling back by hand moves the tab along.
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 400));
    await pass(tester, const Duration(seconds: 1));
    expect(tab(), 1);

    await tap(tester, find.text('Sushi burger with salmon and mango').last);
    await tester.tap(button('Add for', 24.9));
    await pass(tester, const Duration(milliseconds: 500));
    expect(find.byType(FlyingPlate), findsOneWidget);
    expect(store.basketCount, 0);
    await pass(tester, const Duration(seconds: 1));
    expect(find.byType(FlyingPlate), findsNothing);
    expect(store.basketCount, 1);
    await close(tester);
  });

  testWidgets('a new address by search and one from the map', (tester) async {
    await start(tester);
    await tap(tester, find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.enterText(find.byType(TextFormField).last, 'test');
    await pass(tester, const Duration(milliseconds: 500));
    await tap(tester, find.text('4057 Basel'));
    await tester.enterText(find.byType(TextFormField).last, 'Code 77');
    await tap(tester, find.text('Deliver here'));
    expect(store.address.hint, 'Code 77');
    await tap(tester, find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tap(tester, find.text('Pick on the map'));
    await tester.drag(find.byType(Scaffold).last, const Offset(80, 60));
    await pass(tester, const Duration(seconds: 1));
    await tap(tester, find.text('Use this address'));
    expect(find.text('Deliver here'), findsOneWidget);
    await close(tester);
  });

  testWidgets('back goes to the first tab', (tester) async {
    await start(tester);
    await tap(tester, find.text('Profile'));
    expect(find.text('Sam Meier'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pass(tester, const Duration(milliseconds: 500));
    expect(find.text('Sam Meier'), findsNothing);
    await close(tester);
  });

  testWidgets('every row of the profile leads somewhere, German and tight', (
    tester,
  ) async {
    await start(tester, size: const Size(360, 692), textScale: 1.3);
    await tap(tester, find.text('Profile'));
    await tap(tester, find.text('Deutsch'));
    Future<void> visit(String row, String expected) async {
      await tap(tester, find.text(row));
      expect(find.textContaining(expected), findsWidgets, reason: row);
      await tester.binding.handlePopRoute();
      await pass(tester, const Duration(seconds: 1));
    }

    await visit('Deine Angaben', 'Für Belege');
    await visit('Adressen', 'Gespeicherte Orte');
    await visit('Zahlung', 'Wie zahlst du?');
    await visit('AGB', 'Platzhalter');
    await visit('Impressum', 'Platzhalter');
    await visit('Demo-Einstellungen', 'Demo');
    await tap(tester, find.text('Deine Daten'));
    await tap(tester, find.text('Neuigkeiten per Mail'));
    expect(store.marketing, isTrue);
    await tap(tester, find.text('Meine Daten herunterladen'));
    await tap(tester, find.text('Datei holen'));
    await tap(tester, find.text('Schliessen'));
    await tap(tester, find.text('Mein Konto löschen'));
    await tap(tester, find.text('Behalten'));
    expect(find.text('Mein Konto löschen'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the whole order once more, German and tight', (tester) async {
    store.lang = Lang.de;
    await start(tester, size: const Size(360, 692), textScale: 1.3);
    await tap(tester, find.text('Kiatoria'));
    await tap(tester, find.byIcon(Icons.info_outline_rounded));
    await tap(tester, find.text('Restaurant fragen'));
    await tap(tester, find.text('Anrufen'));
    for (var i = 0; i < 3; i++) {
      await tester.binding.handlePopRoute();
      await pass(tester, const Duration(milliseconds: 600));
    }
    await tap(tester, find.text('Bali Roll'));
    await tap(tester, find.text('Hinzufügen für ${amount(19.9)}'));
    await pass(tester, const Duration(seconds: 1));
    await tap(tester, find.byType(BasketBar));
    await tap(tester, find.text('Zur Kasse'));
    await tap(tester, find.text('Vor die Tür stellen'));
    await tap(tester, find.text('TWINT'));
    await tap(tester, find.text('Bar'));
    expect(store.payWith, PayWith.cash);
    await tap(tester, find.textContaining('Bestellen und'));
    await pass(tester, const Duration(seconds: 1));
    final order = store.myLiveOrder!;
    // Cash has to go from hand to hand.
    expect(order.leaveAtDoor, isFalse);
    await until(tester, order, OrderPhase.onTheWay);
    final name = store.courierOf(order)!.name;
    expect(find.text('$name ist auf dem Weg zu dir'), findsOneWidget);
    await until(tester, order, OrderPhase.delivered);
    await pass(tester, const Duration(seconds: 4));
    await tap(tester, find.text('Beleg zeigen'));
    await tap(tester, find.text('Beleg per Mail senden'));
    await tap(tester, find.text('Schliessen'));
    expect(find.text('Bar bezahlt'), findsOneWidget);
    await close(tester);
  });

  test('search forgives spelling and respects filters', () {
    List<String> names(SearchQuery q) => [
      for (final r in q.run(store).restaurants) r.name,
    ];
    expect(names(SearchQuery()..text = 'rosti'), contains('Rösti Rebell'));
    expect(names(SearchQuery()..text = 'thailandische'), ['Soi 061']);
    expect(names(SearchQuery()..category = 'pizza'), ['Forno Dodici']);
    expect(
      SearchQuery().run(store).restaurants.length,
      store.restaurants.length,
    );
    store.setOpen('forno', false);
    expect(
      names(
        SearchQuery()
          ..category = 'pizza'
          ..openNow = true,
      ),
      isEmpty,
    );
    final vegan = SearchQuery()..vegan = true;
    expect(
      vegan.run(store).dishes.every((d) => d.tags.contains('vegan')),
      isTrue,
    );
  });
}
