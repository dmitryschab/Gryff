import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/catalog.dart';
import 'package:gryff/core/geo/basel_geo.dart';
import 'package:gryff/core/models.dart';
import 'package:gryff/core/store.dart';
import 'package:gryff/features/courier/profile/employer_card.dart';
import 'package:gryff/features/courier/ride/duty_panel.dart';
import 'package:gryff/features/client/tracking/live_card.dart';
import 'package:gryff/features/client/tracking/tracking_page.dart';
import 'package:gryff/main.dart';
import 'package:gryff/ui/kit.dart';
import 'package:gryff/ui/map/gryff_map.dart';

import '../shots/harness.dart';

/// The whole app with all three roles open: what runs where nobody looks, and
/// what happens to open sheets when an order goes on without them.
void main() {
  late BaselGeo geo;
  late GryffStore store;

  setUpAll(() async {
    await loadAppFonts();
    geo = await BaselGeo.load(rootBundle);
  });

  setUp(() async {
    store = GryffStore(restaurants: await loadCatalog(rootBundle), geo: geo)..autopilot = false;
  });

  Future<void> settle(WidgetTester tester) => pumpFor(tester, const Duration(milliseconds: 700));

  Future<void> start(WidgetTester tester, AppRole role) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GryffApp(store: store));
    store.enter(role);
    await settle(tester);
  }

  /// Changes sides with the strip.
  Future<void> go(WidgetTester tester, String role) async {
    await tester.tap(find.text(role).hitTestable().first);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).hitTestable().last);
    await settle(tester);
  }

  Order place() {
    final dish = store.restaurant('kiatoria').dishes.firstWhere((d) => d.alcohol == 0);
    store.addToBasket(Line(dish: dish, unitPrice: dish.price));
    return store.placeOrder();
  }

  /// An order that [me] rides for.
  Order riding(String me) {
    final order = place();
    store
      ..accept(order, 20)
      ..beCourier(me)
      ..offer(order, store.me)
      ..acceptOffer(order);
    expect(order.courierState, CourierState.toRestaurant);
    return order;
  }

  testWidgets('a role nobody looks at does not build with every frame', (tester) async {
    await start(tester, AppRole.restaurant);
    store.enter(AppRole.courier);
    riding('o-luca');
    await settle(tester);
    store.enter(AppRole.customer);
    await settle(tester);

    final hidden = <String>[];
    debugOnRebuildDirtyWidget = (element, _) {
      var off = false;
      element.visitAncestorElements((a) {
        off = a.widget is Offstage && (a.widget as Offstage).offstage;
        return !off;
      });
      if (off) hidden.add('${element.widget.runtimeType}');
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await pumpFor(tester, const Duration(seconds: 2));
    debugOnRebuildDirtyWidget = null;
    expect(hidden.where((w) => w == 'RideLayer' || w == 'TileLayer' || w == 'AnimatedBuilder'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the phone does not shake for a courier who is not on screen', (tester) async {
    final shakes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') shakes.add(call.arguments);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await start(tester, AppRole.courier);
    store.beCourier('o-luca');
    await settle(tester);
    await go(tester, 'Customer');

    final order = place();
    store.accept(order, 20);
    expect(store.offer(order, store.me), isTrue);
    await settle(tester);
    expect(shakes, isEmpty);

    store.releaseCourier(order);
    await go(tester, 'Courier');
    store.offer(order, store.me);
    await settle(tester);
    expect(shakes, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Who delivers?" tells when somebody is asked already', (tester) async {
    await start(tester, AppRole.restaurant);
    final order = place();
    store.accept(order, 20);
    await settle(tester);
    await tap(tester, 'Who delivers?');
    expect(find.text('Choose who delivers'), findsOneWidget);

    // Meanwhile the demo plays the restaurant.
    await go(tester, 'Customer');
    store.offer(order, store.courier('o-luca')!);
    await go(tester, 'Restaurant');
    expect(find.text('Choose who delivers'), findsNothing);
    await tap(tester, 'Close');
    expect(find.text('Who delivers?').hitTestable(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('declining an order that is in the kitchen already', (tester) async {
    await start(tester, AppRole.restaurant);
    final order = store.ordersOf('kiatoria').last;
    expect(order.kitchen, KitchenState.waiting);
    await tap(tester, 'Decline');
    expect(find.text('Decline order'), findsOneWidget);

    await go(tester, 'Customer');
    store.accept(order, 20);
    await go(tester, 'Restaurant');
    expect(find.text('Decline order'), findsNothing);
    await tap(tester, 'Close');
    expect(find.text('Why not this time?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('help for a delivery goes away with the delivery', (tester) async {
    await start(tester, AppRole.courier);
    final order = riding('o-luca');
    await settle(tester);
    await tap(tester, 'Problem?');
    await tap(tester, 'Breakdown or accident');
    expect(find.text('Give the delivery back'), findsOneWidget);

    // The restaurant takes the job back and gives it to somebody else.
    store.releaseCourier(order);
    expect(store.offer(order, store.courier('o-mina')!), isTrue);
    store.acceptOffer(order);
    await settle(tester);
    expect(find.text('Give the delivery back'), findsNothing);
    expect(find.byType(DutyPanel), findsOneWidget);
    expect(find.text('That delivery is no longer needed from you.'), findsOneWidget);
    expect(order.courierId, 'o-mina');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('another courier does not inherit the open help sheet', (tester) async {
    await start(tester, AppRole.courier);
    riding('o-luca');
    await settle(tester);
    await tap(tester, 'Problem?');
    await tap(tester, 'I cannot find the restaurant');
    expect(find.text('Call Kiatoria'), findsOneWidget);

    await go(tester, 'Customer');
    final next = place();
    store
      ..accept(next, 20)
      ..offer(next, store.courier('o-mina')!);
    await go(tester, 'Courier');
    expect(store.meId, 'o-mina');
    expect(find.text('Call Kiatoria'), findsNothing);
    expect(find.text('Accept'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an offer leaves the open profile readable', (tester) async {
    await start(tester, AppRole.courier);
    store.beCourier('o-luca');
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Profile of')));
    await settle(tester);

    final order = place();
    store
      ..accept(order, 20)
      ..offer(order, store.me);
    await settle(tester);
    expect(find.text('Your profile').hitTestable(), findsOneWidget);
    expect(tester.getSize(find.widgetWithText(GButton, 'Look at the offer')).height, 64);

    await tap(tester, 'Look at the offer');
    expect(find.text('Accept').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Reduce Motion" of an iPhone counts', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      reduceMotion: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(tester, AppRole.customer);
    expect(MediaQuery.disableAnimationsOf(tester.element(find.text('Discover'))), isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the card for a control has dark signs in the status bar', (tester) async {
    tester.view
      ..padding = const FakeViewPadding(top: 47, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    store.stripVisible = false;
    await start(tester, AppRole.courier);
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.light);
    await tester.tap(find.bySemanticsLabel(RegExp('^Profile of')));
    await settle(tester);
    await tester.tap(find.byType(EmployerCard));
    await settle(tester);
    expect(find.byType(ControlPage), findsOneWidget);
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.dark);
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('a tap next to the field puts the keyboard away', (tester) async {
    await start(tester, AppRole.customer);
    await tap(tester, 'Search');
    await tester.tap(find.byType(EditableText).hitTestable());
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tapAt(const Offset(206, 700));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('swipe back inside a role, over a menu and over the live map', (tester) async {
    Future<void> swipe() async {
      final finger = await tester.startGesture(const Offset(4, 300));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(25, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await settle(tester);
    }

    await start(tester, AppRole.customer);
    await tap(tester, 'Kiatoria');
    expect(find.text('Popular'), findsOneWidget);
    await swipe();
    expect(find.text('Popular'), findsNothing);

    place();
    await settle(tester);
    await tester.tap(find.byType(LiveCard).hitTestable());
    await settle(tester);
    expect(find.byType(TrackingPage), findsOneWidget);
    await swipe();
    expect(find.byType(TrackingPage), findsNothing);
    expect(store.role, AppRole.customer);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('"Follow again" works at once, while the map still drifts after a swipe', (tester) async {
    await start(tester, AppRole.customer);
    place();
    await settle(tester);
    await tester.tap(find.byType(LiveCard).hitTestable());
    await settle(tester);
    LatLng middle() => tester.widget<GryffMap>(find.byType(GryffMap).last).controller!.camera.center;
    final before = middle();

    await tester.flingFrom(const Offset(120, 250), const Offset(160, 120), 1500);
    await tester.pump(const Duration(milliseconds: 100));
    final left = middle();
    await tester.pump(const Duration(milliseconds: 50));
    expect(middle(), isNot(left), reason: 'the map drifts');
    final again = find.bySemanticsLabel('Follow again');
    await tester.tap(again);
    await pumpFor(tester, const Duration(seconds: 2));
    expect(again, findsNothing);
    expect(middle().latitude, closeTo(before.latitude, 1e-4));
    expect(middle().longitude, closeTo(before.longitude, 1e-4));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with reduced motion the vehicle and the map move together', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      reduceMotion: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(tester, AppRole.courier);
    final order = riding('o-luca');
    store
      ..arriveAtRestaurant(order)
      ..markReady(order)
      ..confirmPickup(order);
    await settle(tester);

    final vehicle = find.descendant(of: find.byType(RideLayer).last, matching: find.byType(Image));
    var most = 0.0;
    for (var i = 0; i < 24; i++) {
      // The ride runs in real time.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      if (i < 11) continue;
      // It stays where the camera keeps it, left and right in the middle.
      most = math.max(most, (tester.getCenter(vehicle).dx - 206).abs());
    }
    expect(most, lessThan(10));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a sheet that closes after the choice does not say that it is too late', (tester) async {
    await start(tester, AppRole.restaurant);
    final order = place();
    store.accept(order, 20);
    await settle(tester);
    await tap(tester, 'Who delivers?');
    await tap(tester, 'Luca');
    await tester.tap(find.text('Ask Luca'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(order.courierId, 'o-luca');
    expect(find.textContaining('has been asked'), findsNothing);
    await settle(tester);
    await tap(tester, 'Decline');
    await tap(tester, 'We close soon');
    await tester.tap(find.text('Decline order'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('already'), findsNothing);
    await settle(tester);

    store
      ..beDispatcher('citycars')
      ..releaseCourier(order)
      ..request(order, store.partner('citycars')!);
    await go(tester, 'Courier');
    await tap(tester, 'Accept, choose a driver');
    await tap(tester, 'Arben');
    await tester.tap(find.text('Send Arben'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(order.courierId, 'p-arben');
    expect(find.textContaining('ran out'), findsNothing);
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the customer's orders of last week are not on the board of today", (tester) async {
    await start(tester, AppRole.customer);
    store.enter(AppRole.restaurant);
    for (final id in ['forno', 'ramen']) {
      store.operate(id);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(store.ordersOf(id).where((o) => o.mine), isEmpty);
      expect(store.week(id).last.orders, 5, reason: 'the samples of today');
    }
    expect(store.myOrders, hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a reset closes everything', (tester) async {
    await start(tester, AppRole.restaurant);
    await tap(tester, 'Decline');
    await go(tester, 'Customer');
    place();
    await settle(tester);
    await tester.tap(find.byType(LiveCard).hitTestable());
    await settle(tester);
    expect(find.byType(TrackingPage), findsOneWidget);
    await go(tester, 'Courier');
    await tester.tap(find.byIcon(Icons.tune_rounded).hitTestable());
    await settle(tester);
    await tap(tester, 'Reset the demo');
    await tap(tester, 'Reset the demo');
    expect(find.text('Order food'), findsOneWidget);
    expect(store.orders, isEmpty);

    // Every role starts from its first page again.
    store.enter(AppRole.customer);
    await settle(tester);
    expect(find.byType(TrackingPage), findsNothing);
    store.enter(AppRole.restaurant);
    await settle(tester);
    expect(find.text('Decline order'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
