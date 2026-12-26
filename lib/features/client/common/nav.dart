import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../basket/basket_page.dart';
import '../orders/order_page.dart';
import '../restaurant/restaurant_page.dart';
import '../tracking/tracking_page.dart';

Future<void> openRestaurant(BuildContext context, Restaurant r, {Dish? dish}) =>
    _push(
      context,
      RestaurantPage(restaurantId: r.id, openDish: dish),
      name: restaurantRoute(r.id),
    );

/// Name of the page of a restaurant, to find it again below other pages.
String restaurantRoute(String restaurantId) => 'restaurant/$restaurantId';

Future<void> openBasket(BuildContext context) =>
    _push(context, const BasketPage());

/// An order that arrived while the customer was somewhere else in the app.
Order? justArrived(GryffStore store) => store.myOrders
    .where(
      (o) =>
          o.deliveredAt != null &&
          o.foodStars == null &&
          !store.thanked.contains(o.id),
    )
    .firstOrNull;

/// Running orders open the map, one that just arrived the thank-you, all
/// others the receipt. `true` when the customer asked for all restaurants.
Future<bool> openOrder(BuildContext context, Order order) async {
  // Decided once: the page stays the same when the order arrives below it.
  final live = order.active || order == justArrived(GryffScope.read(context));
  final all = await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) =>
          live ? TrackingPage(orderId: order.id) : OrderPage(orderId: order.id),
    ),
  );
  return all ?? false;
}

Future<void> _push(BuildContext context, Widget page, {String? name}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => page,
        settings: RouteSettings(name: name),
      ),
    );

/// Asks before dishes from another restaurant are thrown away. `true` when
/// dishes of [restaurantId] may go into the basket.
Future<bool> mayFillBasket(BuildContext context, String restaurantId) async {
  final store = GryffScope.read(context);
  if (store.basketFits(restaurantId)) return true;
  final old = store.restaurant(store.basketRestaurantId!).name;
  final fresh = store.restaurant(restaurantId).name;
  final yes = await showGDialog(
    context,
    title: context.tr('Start a new basket?', 'Neuen Warenkorb beginnen?'),
    message: context.tr(
      'Your basket has dishes from $old. One order goes to one restaurant, so they are removed when you order at $fresh.',
      'In deinem Warenkorb liegen Gerichte von $old. Eine Bestellung geht an ein Restaurant, darum werden sie entfernt, wenn du bei $fresh bestellst.',
    ),
    confirmLabel: context.tr('Empty and continue', 'Leeren und weiter'),
    cancelLabel: context.tr('Keep my basket', 'Warenkorb behalten'),
  );
  if (yes) {
    store.clearBasket();
    forgetNotes(store);
  }
  return yes;
}

/// Notes belong to one basket, not to the next one.
void forgetNotes(GryffStore store) => store.update(() {
  store.draft
    ..kitchenNote = ''
    ..courierNote = ''
    ..tip = 0;
});

/// Puts the dishes of a past order into the basket and opens it.
Future<void> orderAgain(BuildContext context, Order order) async {
  final store = GryffScope.read(context);
  final r = store.restaurant(order.restaurantId);
  if (!store.isOpen(r.id)) {
    GToast.show(
      context,
      context.tr(
        '${r.name} is closed right now.',
        '${r.name} hat gerade geschlossen.',
      ),
      icon: Icons.schedule_rounded,
    );
    return;
  }
  final there = order.lines.where((l) => !store.soldOut.contains(l.dish.id));
  if (there.isEmpty) return openRestaurant(context, r);
  if (!await mayFillBasket(context, r.id)) return;
  for (final line in there) {
    store.addToBasket(
      Line(
        dish: line.dish,
        // Prices may have changed since then.
        unitPrice:
            store.priceOf(line.dish) +
            line.picks.fold<double>(0, (sum, p) => sum + p.price),
        picks: line.picks,
        quantity: line.quantity,
        note: line.note,
      ),
    );
  }
  if (!context.mounted) return;
  if (there.length < order.lines.length) {
    GToast.show(
      context,
      context.tr(
        'Some dishes are sold out today and were left out.',
        'Einige Gerichte sind heute ausverkauft und fehlen darum.',
      ),
    );
  }
  await openBasket(context);
}
