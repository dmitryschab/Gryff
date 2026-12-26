import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/geo/ride.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/client/address/map_pick_page.dart';
import 'package:gryff/features/client/basket/basket_page.dart';
import 'package:gryff/features/client/basket/checkout_page.dart';
import 'package:gryff/features/client/client_app.dart';
import 'package:gryff/features/client/orders/order_page.dart';
import 'package:gryff/features/client/orders/sample_orders.dart';
import 'package:gryff/features/client/profile/privacy_page.dart';
import 'package:gryff/features/client/restaurant/restaurant_page.dart';
import 'package:gryff/features/client/tracking/tracking_page.dart';
import 'package:gryff/ui/kit.dart';

import 'harness.dart';

late GryffStore store;

const _phone = Size(412, 868);
const _small = Size(360, 692);

void main() {
  late List<Restaurant> restaurants;
  BaselGeo? geo;

  setUpAll(() async {
    await loadAppFonts();
    restaurants = await loadCatalog(rootBundle);
  });

  Future<void> fresh(WidgetTester tester) async {
    geo ??= await tester.runAsync(() => BaselGeo.load(rootBundle));
    store = GryffStore(restaurants: restaurants, geo: geo!);
  }

  /// A page as it stands below the demo strip.
  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget page, {
    Lang lang = Lang.en,
    Size size = _phone,
    double textScale = 1,
    Future<void> Function()? act,
  }) async {
    store.lang = lang;
    await shoot(
      tester,
      'client_$name',
      page,
      lang: lang,
      size: size,
      textScale: textScale,
      safe: const EdgeInsets.only(bottom: 20),
      wrap: (child) => GryffScope(store: store, child: child),
      act: () async {
        if (act != null) await act();
        await _tiles(tester);
      },
    );
    // Stops the timers of the page.
    await tester.pumpWidget(const SizedBox());
  }

  Dish dish(String id) =>
      restaurants.expand((r) => r.dishes).firstWhere((d) => d.id == id);
  void add(String id, {int quantity = 1, List<Choice> picks = const []}) =>
      store.addToBasket(
        Line(
          dish: dish(id),
          unitPrice: dish(id).price + picks.fold(0, (s, p) => s + p.price),
          quantity: quantity,
          picks: picks,
        ),
      );

  Order order({bool pickup = false, bool alcohol = false}) {
    add('kiatoria_crazy_salmon');
    add('kiatoria_miso_soup', quantity: 2);
    if (alcohol) add('kiatoria_asahi');
    return store.placeOrder(pickup: pickup, tip: pickup ? 0 : 2);
  }

  /// The courier is this far on the way.
  void ride(Order o, double share) {
    final c = store.courierOf(o)!;
    final old = c.ride!;
    c.ride = Ride(
      route: old.route,
      startedAt: DateTime.now().subtract(old.duration * share),
      duration: old.duration,
      nominal: old.nominal,
    );
  }

  void cook(Order o, double share) {
    store.accept(o, 20);
    final all = o.readyDue!.difference(o.acceptedAt!);
    o
      ..acceptedAt = DateTime.now().subtract(all * share)
      ..readyDue = o.acceptedAt!.add(all);
  }

  void send(Order o, {String partner = 'citycars', String driver = 'p-arben'}) {
    store.request(o, store.partner(partner)!);
    store.dispatch(o, store.courier(driver)!);
    store.acceptOffer(o);
  }

  void onTheWay(Order o, double share) {
    cook(o, 1);
    send(o);
    store
      ..markReady(o)
      ..arriveAtRestaurant(o)
      ..confirmPickup(o);
    ride(o, share);
  }

  Future<void> scroll(WidgetTester tester, double by) async {
    await tester.dragFrom(const Offset(200, 560), Offset(0, -by));
    await pumpFor(tester, const Duration(milliseconds: 700));
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what.first);
    await pumpFor(tester, const Duration(milliseconds: 700));
  }

  for (final lang in Lang.values) {
    final l = lang.name;
    group(l, () {
      testWidgets('discover', (tester) async {
        await fresh(tester);
        await shot(tester, 'discover_$l', const ClientApp(), lang: lang);
        await fresh(tester);
        await shot(
          tester,
          'discover_all_$l',
          const ClientApp(),
          lang: lang,
          size: const Size(412, 3400),
        );
      });
      testWidgets('restaurant', (tester) async {
        await fresh(tester);
        add('kiatoria_crazy_salmon', quantity: 2);
        const page = RestaurantPage(restaurantId: 'kiatoria');
        await shot(tester, 'restaurant_$l', page, lang: lang);
        await shot(
          tester,
          'restaurant_menu_$l',
          page,
          lang: lang,
          act: () => scroll(tester, 700),
        );
      });
      testWidgets('dish', (tester) async {
        await fresh(tester);
        await shot(
          tester,
          'dish_$l',
          RestaurantPage(
            restaurantId: 'kiatoria',
            openDish: dish('kiatoria_burger_lachs_mango'),
          ),
          lang: lang,
        );
      });
      testWidgets('basket', (tester) async {
        await fresh(tester);
        add('kiatoria_crazy_salmon');
        add('kiatoria_miso_soup', quantity: 2);
        add('kiatoria_asahi');
        await shot(tester, 'basket_$l', const BasketPage(), lang: lang);
        await shot(
          tester,
          'checkout_$l',
          const CheckoutPage(),
          lang: lang,
          size: const Size(412, 1560),
        );
      });
      testWidgets('tracking', (tester) async {
        await fresh(tester);
        var o = order();
        await shot(
          tester,
          'track_1_$l',
          TrackingPage(orderId: o.id),
          lang: lang,
        );
        cook(o, 0.55);
        send(o);
        await shot(
          tester,
          'track_2_$l',
          TrackingPage(orderId: o.id),
          lang: lang,
        );
        await fresh(tester);
        o = order();
        onTheWay(o, 0.45);
        await shot(
          tester,
          'track_3_$l',
          TrackingPage(orderId: o.id),
          lang: lang,
        );
        store
          ..arriveAtCustomer(o)
          ..confirmDelivered(o);
        await shot(
          tester,
          'track_4_$l',
          TrackingPage(orderId: o.id),
          lang: lang,
        );
      });
      testWidgets('tabs', (tester) async {
        await fresh(tester);
        final names = lang == Lang.en
            ? ['Search', 'Orders', 'Profile']
            : ['Suche', 'Bestellungen', 'Profil'];
        for (final (i, name) in names.indexed) {
          await shot(
            tester,
            'tab_${i + 2}_$l',
            const ClientApp(),
            lang: lang,
            act: () => tap(tester, find.text(name)),
          );
        }
      });
    });
  }

  testWidgets('live card', (tester) async {
    await fresh(tester);
    final o = order();
    cook(o, 0.4);
    add('forno_ortolana');
    await shot(tester, 'live_card', const ClientApp());
    onTheWay(o, 1);
    store
      ..arriveAtCustomer(o)
      ..confirmDelivered(o)
      ..setOpen('kiatoria', false);
    await shot(tester, 'closed_and_arrived', const ClientApp());
  });

  testWidgets('search', (tester) async {
    await fresh(tester);
    Future<void> type(String text) async {
      await tap(tester, find.text('Search'));
      await tester.enterText(find.byType(TextFormField).first, text);
      await pumpFor(tester, const Duration(milliseconds: 300));
    }

    await shot(
      tester,
      'search_salmon',
      const ClientApp(),
      act: () => type('salmon'),
    );
    await shot(
      tester,
      'search_empty',
      const ClientApp(),
      act: () => type('fondue'),
    );
    await shot(
      tester,
      'search_pizza',
      const ClientApp(),
      act: () => tap(tester, find.text('Pizza')),
    );
  });

  testWidgets('address', (tester) async {
    await fresh(tester);
    await shot(
      tester,
      'address',
      const ClientApp(),
      act: () => tap(tester, find.byIcon(Icons.keyboard_arrow_down_rounded)),
    );
    await shot(
      tester,
      'address_search',
      const ClientApp(),
      act: () async {
        await tap(tester, find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.enterText(find.byType(TextFormField).last, 'gü');
        await pumpFor(tester, const Duration(milliseconds: 300));
      },
    );
    await shot(
      tester,
      'address_map',
      MapPickPage(start: store.address.position),
    );
    await shot(
      tester,
      'address_edit',
      const ClientApp(),
      act: () async {
        await tap(tester, find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tap(tester, find.byIcon(Icons.edit_outlined));
      },
    );
  });

  testWidgets('dish with options', (tester) async {
    await fresh(tester);
    final page = RestaurantPage(
      restaurantId: 'forno',
      openDish: dish('forno_margherita'),
    );
    await shot(tester, 'dish_options', page);
    await shot(
      tester,
      'dish_missing',
      page,
      act: () => tap(tester, find.text('Choose: Dough')),
    );
    await shot(
      tester,
      'dish_alcohol',
      RestaurantPage(
        restaurantId: 'kiatoria',
        openDish: dish('kiatoria_asahi'),
      ),
    );
  });

  testWidgets('restaurant states', (tester) async {
    await fresh(tester);
    store.setSoldOut('kiatoria_burger_lachs_mango', true);
    await shot(
      tester,
      'restaurant_sold_out',
      const RestaurantPage(restaurantId: 'kiatoria'),
      act: () => scroll(tester, 520),
    );
    store.setOpen('roesti', false);
    await shot(
      tester,
      'restaurant_closed',
      const RestaurantPage(restaurantId: 'roesti'),
    );
    await shot(
      tester,
      'restaurant_info',
      const RestaurantPage(restaurantId: 'zeder'),
      act: () => tap(tester, find.byIcon(Icons.info_outline_rounded)),
    );
    await shot(
      tester,
      'restaurant_alcohol',
      const RestaurantPage(restaurantId: 'kiatoria'),
      act: () async {
        await scroll(tester, 6000);
        await scroll(tester, 6000);
      },
    );
  });

  testWidgets('small order and other basket', (tester) async {
    await fresh(tester);
    add('forno_marinara');
    await shot(tester, 'basket_small', const BasketPage());
    await shot(
      tester,
      'basket_other',
      RestaurantPage(restaurantId: 'kiatoria', openDish: dish('kiatoria_bali')),
      act: () => tap(tester, find.textContaining('Add for')),
    );
    store.clearBasket();
    await shot(tester, 'basket_empty', const BasketPage());
  });

  testWidgets('tracking states', (tester) async {
    await fresh(tester);
    var o = order(pickup: true, alcohol: true);
    cook(o, 0.4);
    await shot(tester, 'track_pickup_cooking', TrackingPage(orderId: o.id));
    store.markReady(o);
    await shot(tester, 'track_pickup', TrackingPage(orderId: o.id));
    await fresh(tester);
    o = order();
    store.decline(
      o,
      const Txt('The kitchen is full right now.', 'Die Küche ist gerade voll.'),
    );
    await shot(tester, 'track_declined', TrackingPage(orderId: o.id));
    await fresh(tester);
    o = order();
    await shot(
      tester,
      'track_cancelled',
      TrackingPage(orderId: o.id),
      act: () async {
        await tap(tester, find.text('Cancel order'));
        await tap(tester, find.text('Cancel order').last);
      },
    );
    await fresh(tester);
    o = order(alcohol: true);
    onTheWay(o, 0.9);
    store.arriveAtCustomer(o);
    await shot(tester, 'track_arrived', TrackingPage(orderId: o.id));
    store
      ..keepAlcohol(o)
      ..confirmDelivered(o);
    await shot(
      tester,
      'receipt_refund',
      OrderPage(orderId: o.id),
      size: const Size(412, 1500),
    );
    await fresh(tester);
    o = order();
    onTheWay(o, 0.3);
    await shot(
      tester,
      'track_details',
      TrackingPage(orderId: o.id),
      act: () async {
        await tester.dragFrom(const Offset(200, 640), const Offset(0, -500));
        await pumpFor(tester, const Duration(milliseconds: 800));
      },
    );
  });

  testWidgets('own data', (tester) async {
    await fresh(tester);
    await shot(tester, 'privacy', const PrivacyPage());
  });

  /// The hardest cases: German, narrow, big text.
  for (final (kind, scale) in [('tight', 1.3), ('huge', 1.5)]) {
    testWidgets('small phone, text x$scale', (tester) async {
      Future<void> tight(
        String name,
        Widget page, {
        Future<void> Function()? act,
      }) => shot(
        tester,
        '${kind}_$name',
        page,
        lang: Lang.de,
        size: _small,
        textScale: scale,
        act: act,
      );
      await fresh(tester);
      addSampleOrders(store);
      await tight('discover', const ClientApp());
      await tight(
        'discover_2',
        const ClientApp(),
        act: () async {
          await scroll(tester, 500);
          await scroll(tester, 400);
        },
      );
      await tight(
        'search',
        const ClientApp(),
        act: () => tap(tester, find.text('Suche')),
      );
      await tight(
        'orders',
        const ClientApp(),
        act: () => tap(tester, find.text('Bestellungen')),
      );
      add('kiatoria_philadelphia_grill');
      add('kiatoria_asahi');
      const page = RestaurantPage(restaurantId: 'kiatoria');
      await tight('restaurant', page);
      await tight('restaurant_2', page, act: () => scroll(tester, 520));
      await tight(
        'dish',
        RestaurantPage(
          restaurantId: 'kiatoria',
          openDish: dish('kiatoria_burger_lachs_mango'),
        ),
        act: () async {
          await tester.dragFrom(const Offset(180, 400), const Offset(0, -260));
          await pumpFor(tester, const Duration(milliseconds: 500));
        },
      );
      await tight('basket', const BasketPage());
      await tight('checkout', const CheckoutPage());
      final o = order();
      await tight('track_1', TrackingPage(orderId: o.id));
      onTheWay(o, 0.5);
      await tight('track_3', TrackingPage(orderId: o.id));
      store
        ..arriveAtCustomer(o)
        ..confirmDelivered(o);
      await tight('track_4', TrackingPage(orderId: o.id));
      await tight('receipt', OrderPage(orderId: o.id));
    });
  }
}

/// Map pictures come from the disk outside of the fake time of the test.
Future<void> _tiles(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}
