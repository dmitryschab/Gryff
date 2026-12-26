import '../../../core/models.dart';
import '../../../core/store.dart';

/// Two finished orders from last week, so that the customer's history is not
/// empty in the demo. Not from Kiatoria: its numbers of today stay its own.
void addSampleOrders(GryffStore store) {
  if (store.orders.any((o) => o.mine)) return;
  _add(store, 'forno', '397', daysAgo: 6, picks: 2);
  _add(store, 'ramen', '405', daysAgo: 3, picks: 2);
}

void _add(
  GryffStore store,
  String restaurantId,
  String number, {
  required int daysAgo,
  required int picks,
}) {
  final r = store.restaurants.where((r) => r.id == restaurantId).firstOrNull;
  if (r == null) return;
  final now = store.now();
  final at = DateTime(now.year, now.month, now.day - daysAgo, 19, 24);
  final quote = store.quote(r, to: store.places.first);
  final order =
      Order(
          id: 'sample-$number',
          number: number,
          restaurantId: r.id,
          lines: [
            for (final d in r.dishes.where((d) => d.popular).take(picks))
              Line(
                dish: d,
                picks: [
                  for (final g in d.options.where((g) => g.required))
                    g.choices.first,
                ],
                unitPrice: d.price,
              ),
          ],
          customer: 'Sam Meier',
          place: store.places.first,
          placedAt: at,
          prepMinutes: r.prepMinutes,
          rideGuess: const Duration(minutes: 8),
          meters: quote.meters,
          mine: true,
          deliveryFee: quote.deliveryFee,
        )
        ..kitchen = KitchenState.handedOver
        ..courierState = CourierState.delivered
        ..deliveredAt = at.add(const Duration(minutes: 31))
        ..foodStars = 5
        ..deliveryStars = 5;
  // In front: everything that happens in the demo is newer.
  store.orders.insert(store.orders.where((o) => o.mine).length, order);
}
