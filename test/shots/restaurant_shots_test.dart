import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/restaurant/restaurant_app.dart';
import 'package:gryff/features/shell/app_shell.dart';
import 'package:gryff/ui/kit.dart';

import 'harness.dart';

const _tablet = Size(1180, 820);
const _small = Size(360, 740);
const _moment = Duration(milliseconds: 500);

void main() {
  late BaselGeo geo;
  late GryffStore store;

  /// Lets the store live in the past, so that rides are under way in the picture.
  var shift = Duration.zero;

  setUpAll(() async {
    await loadAppFonts();
    geo = await BaselGeo.load(rootBundle);
  });

  setUp(() async {
    shift = const Duration(seconds: -14);
    store = GryffStore(
      restaurants: await loadCatalog(rootBundle),
      geo: geo,
      clock: () => DateTime.now().add(shift),
    )..enter(AppRole.restaurant);
    shift = Duration.zero;
  });

  List<Order> orders() => store.ordersOf(store.operatorRestaurantId);
  Order cooking() => orders().firstWhere((o) => o.kitchen == KitchenState.cooking && o.needsCourier);
  Order riding() => orders().firstWhere((o) => o.courierState == CourierState.toCustomer);
  Order fetched() => orders().firstWhere((o) => o.courierState == CourierState.toRestaurant);
  Order fresh() => orders().firstWhere((o) => o.active && o.kitchen == KitchenState.waiting);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    Size size = const Size(412, 915),
    Lang lang = Lang.en,
    double textScale = 1,
    Future<void> Function()? act,
  }) async {
    store.lang = lang;
    await shoot(
      tester,
      'restaurant_$name',
      const RestaurantApp(),
      size: size,
      lang: lang,
      textScale: textScale,
      wrap: (child) => GryffScope(store: store, child: child),
      act: act,
    );
  }

  /// Pictures, and the map tiles that load outside of the fake time.
  Future<void> settle(WidgetTester tester) async {
    await pumpFor(tester, _moment);
    await loadPictures(tester);
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    if (what.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(what.last);
      await tester.pump();
    }
    await tester.tap(what.hitTestable().first);
    await settle(tester);
  }

  Future<void> scroll(WidgetTester tester, double by, {int list = 0}) async {
    final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    await tester.drag(lists.at(list), Offset(0, -by), warnIfMissed: false);
    await settle(tester);
  }

  testWidgets('orders', (tester) async {
    await shot(tester, 'orders');
    await scroll(tester, 560);
    await snap(tester, 'restaurant_orders_2');
    await scroll(tester, 900);
    await snap(tester, 'restaurant_orders_3');
  });

  testWidgets('orders German, small, large text', (tester) async {
    await shot(tester, 'orders_de_big', size: _small, lang: Lang.de, textScale: 1.3);
    await scroll(tester, 560);
    await snap(tester, 'restaurant_orders_de_big_2');
    await scroll(tester, 700);
    await snap(tester, 'restaurant_orders_de_big_3');
  });

  testWidgets('orders German', (tester) async {
    await shot(tester, 'orders_de', lang: Lang.de);
    await scroll(tester, 620);
    await snap(tester, 'restaurant_orders_de_2');
  });

  testWidgets('orders on a tablet', (tester) async {
    await shot(tester, 'orders_tablet', size: _tablet);
  });

  testWidgets('tablet upright, German, large text', (tester) async {
    const size = Size(844, 1180);
    await shot(tester, 'orders_upright', size: size, lang: Lang.de, textScale: 1.3);
    await tap(tester, find.text(fetched().number));
    await snap(tester, 'restaurant_order_upright');
  });

  testWidgets('busy, a second order that waits, news while reading', (tester) async {
    store.spawnOrder('kiatoria', placedAt: DateTime.now().subtract(const Duration(minutes: 3)));
    await shot(tester, 'busy', lang: Lang.de, act: () => tap(tester, find.text('+10 Min.')));
    await scroll(tester, 640);
    await snap(tester, 'restaurant_busy_2');
    await scroll(tester, 900);
    store.spawnOrder('kiatoria');
    await pumpFor(tester, _moment);
    await snap(tester, 'restaurant_news');
    await pumpFor(tester, const Duration(seconds: 7));
  });

  testWidgets('orders closed, courier states', (tester) async {
    store
      ..setOpen('kiatoria', false)
      ..decline(fresh(), const Txt('x', 'x'));
    final a = cooking();
    store.request(a, store.partner('citycars')!);
    await shot(tester, 'orders_asked');
    store
      ..declineRequest(a)
      ..markReady(fetched())
      ..arriveAtRestaurant(fetched());
    a.readyDue = DateTime.now().subtract(const Duration(seconds: 10));
    await pumpFor(tester, _moment);
    await snap(tester, 'restaurant_orders_refused');
  });

  testWidgets('decline', (tester) async {
    await shot(tester, 'decline', act: () => tap(tester, find.text('Decline')));
  });

  testWidgets('accepted, toast', (tester) async {
    await shot(tester, 'accepted', act: () => tap(tester, find.textContaining('Accept, ready')));
    await pumpFor(tester, const Duration(seconds: 7));
  });

  testWidgets('alert', (tester) async {
    await shot(
      tester,
      'alert',
      act: () async {
        await tap(tester, find.text('Numbers'));
        store.spawnOrder('kiatoria');
        await pumpFor(tester, _moment);
      },
    );
  });

  testWidgets('dispatch', (tester) async {
    await shot(tester, 'dispatch', act: () => tap(tester, find.text('Who delivers?')));
    await tap(tester, find.text('Luca'));
    await snap(tester, 'restaurant_dispatch_own');
    await tap(tester, find.text('City Cars'));
    await snap(tester, 'restaurant_dispatch_partner');
  });

  testWidgets('below the demo strip', (tester) async {
    await shoot(
      tester,
      'restaurant_shell',
      const AppShell(),
      wrap: (child) => GryffScope(store: store, child: child),
    );
    await tap(tester, find.text('Who delivers?'));
    await tap(tester, find.text('City Cars'));
    await snap(tester, 'restaurant_shell_dispatch');
  });

  testWidgets('dispatch German, small, large text', (tester) async {
    cooking().declinedBy.add('rhyvelo');
    await shot(
      tester,
      'dispatch_de_big',
      size: _small,
      lang: Lang.de,
      textScale: 1.3,
      act: () => tap(tester, find.text('Wer liefert?')),
    );
    await tap(tester, find.text('City Cars'));
    await snap(tester, 'restaurant_dispatch_de_big_2');
  });

  testWidgets('dispatch into the inner city', (tester) async {
    store.operate('roesti');
    await shot(tester, 'dispatch_centre', act: () => tap(tester, find.text('Who delivers?')));
    await scroll(tester, 300, list: 1);
    await snap(tester, 'restaurant_dispatch_centre_2');
  });

  testWidgets('dispatch on a tablet', (tester) async {
    await shot(tester, 'dispatch_tablet', size: _tablet, act: () => tap(tester, find.text('Who delivers?')));
  });

  testWidgets('order page, on the way', (tester) async {
    await shot(tester, 'order', act: () => tap(tester, find.text(riding().number)));
    await scroll(tester, 700);
    await snap(tester, 'restaurant_order_2');
  });

  testWidgets('order page, coming to the restaurant, German', (tester) async {
    await shot(tester, 'order_de', lang: Lang.de, act: () => tap(tester, find.text(fetched().number)));
    await tap(tester, find.text('Zurückziehen'));
    await snap(tester, 'restaurant_order_de_back');
  });

  testWidgets('order page, nobody asked', (tester) async {
    await shot(tester, 'order_open', act: () => tap(tester, find.text(cooking().number)));
    await scroll(tester, 900);
    await tap(tester, find.text('Receipt with VAT'));
    await snap(tester, 'restaurant_receipt');
    await tester.tapAt(const Offset(200, 20));
    await pumpFor(tester, _moment);
    await tap(tester, find.text('Slip for the bag'));
    await snap(tester, 'restaurant_slip');
  });

  testWidgets('order page on a tablet', (tester) async {
    await shot(tester, 'order_tablet', size: _tablet, act: () => tap(tester, find.text(fetched().number)));
  });

  testWidgets('pickup order', (tester) async {
    store
      ..addToBasket(Line(dish: store.restaurant('kiatoria').dishes.first, unitPrice: 24.9))
      ..placeOrder(pickup: true);
    final o = orders().last;
    store
      ..accept(o, 10)
      ..markReady(o);
    await shot(tester, 'pickup', act: () => tap(tester, find.text(o.number)));
  });

  testWidgets('couriers', (tester) async {
    await shot(tester, 'couriers', act: () => tap(tester, find.text('Couriers')));
    await scroll(tester, 600);
    await snap(tester, 'restaurant_couriers_2');
    await tap(tester, find.text('City Cars'));
    await snap(tester, 'restaurant_partner');
  });

  testWidgets('couriers German, small, large text', (tester) async {
    await shot(
      tester,
      'couriers_de_big',
      size: _small,
      lang: Lang.de,
      textScale: 1.3,
      act: () => tap(tester, find.text('Kuriere')),
    );
    await scroll(tester, 340);
    await snap(tester, 'restaurant_couriers_de_big_2');
    await tap(tester, find.text('Rhy Velo'));
    await snap(tester, 'restaurant_partner_de_big');
  });

  testWidgets('add a courier', (tester) async {
    await shot(
      tester,
      'courier_add',
      act: () async {
        await tap(tester, find.text('Couriers'));
        await tap(tester, find.text('Add'));
        await tap(tester, find.text('Add and invite'));
      },
    );
    await tester.enterText(find.byType(EditableText).first, 'Tim');
    await tester.enterText(find.byType(EditableText).last, '+41 79 000 00 01');
    await tap(tester, find.text('Add and invite'));
    await snap(tester, 'restaurant_courier_code');
  });

  testWidgets('couriers on a tablet', (tester) async {
    await shot(tester, 'couriers_tablet', size: _tablet, act: () => tap(tester, find.text('Couriers')));
  });

  testWidgets('menu', (tester) async {
    store.setSoldOut('kiatoria_burger_garnelen', true);
    await shot(tester, 'menu', act: () => tap(tester, find.text('Menu')));
    await tap(tester, find.text('Sushi burger with salmon and mango'));
    await snap(tester, 'restaurant_dish');
    await tap(tester, find.text('Enter allergens and origin'));
    await tap(tester, find.text('Fish'));
    await snap(tester, 'restaurant_facts');
  });

  testWidgets('menu preview', (tester) async {
    await shot(
      tester,
      'preview',
      act: () async {
        await tap(tester, find.text('Menu'));
        await tap(tester, find.text('Preview'));
      },
    );
    await tap(tester, find.text('Sushi burger with salmon and mango'));
    await snap(tester, 'restaurant_preview_dish');
  });

  testWidgets('menu German, small, large text', (tester) async {
    await shot(
      tester,
      'menu_de_big',
      size: _small,
      lang: Lang.de,
      textScale: 1.3,
      act: () => tap(tester, find.text('Speisekarte')),
    );
    await scroll(tester, 480);
    await snap(tester, 'restaurant_menu_de_big_2');
  });

  testWidgets('menu on a tablet', (tester) async {
    await shot(tester, 'menu_tablet', size: _tablet, act: () => tap(tester, find.text('Menu')));
  });

  testWidgets('numbers', (tester) async {
    await shot(tester, 'numbers', act: () => tap(tester, find.text('Numbers')));
    await scroll(tester, 700);
    await snap(tester, 'restaurant_numbers_2');
  });

  testWidgets('numbers German, small, large text', (tester) async {
    await shot(
      tester,
      'numbers_de_big',
      size: _small,
      lang: Lang.de,
      textScale: 1.3,
      act: () => tap(tester, find.text('Zahlen')),
    );
  });

  testWidgets('numbers on a tablet', (tester) async {
    await shot(tester, 'numbers_tablet', size: _tablet, act: () => tap(tester, find.text('Numbers')));
  });

  testWidgets('settings', (tester) async {
    await shot(tester, 'settings', act: () => tap(tester, find.byIcon(Icons.settings_outlined)));
  });

  testWidgets('settings German, small, large text', (tester) async {
    await shot(
      tester,
      'settings_de_big',
      size: _small,
      lang: Lang.de,
      textScale: 1.3,
      act: () => tap(tester, find.byIcon(Icons.settings_outlined)),
    );
  });

  testWidgets('change restaurant', (tester) async {
    await shot(tester, 'switch', act: () => tap(tester, find.text('Kiatoria')));
  });
}
