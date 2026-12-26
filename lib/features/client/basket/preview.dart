import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';

/// The basket as the order it would become, so that sums and VAT come from
/// the same place as on the receipt.
Order previewOrder(GryffStore store) {
  final r = store.restaurant(store.basketRestaurantId!);
  final draft = store.draft;
  final q = store.quote(
    r,
    subtotal: store.basketSubtotal,
    pickup: draft.pickup,
  );
  return Order(
    id: 'preview',
    number: '',
    restaurantId: r.id,
    lines: store.basket,
    customer: '',
    place: store.address,
    placedAt: store.now(),
    prepMinutes: q.minutes,
    rideGuess: Duration.zero,
    meters: q.meters,
    pickup: draft.pickup,
    deliveryFee: q.deliveryFee,
    smallOrderFee: q.smallOrderFee,
    tip: draft.pickup ? 0 : draft.tip,
    pay: store.payWith,
  );
}

/// Dishes in the basket that the restaurant has run out of since.
List<Line> soldOutLines(GryffStore store) =>
    store.basket.where((l) => store.soldOut.contains(l.dish.id)).toList();

/// VAT that is left in an order after alcohol went back.
Map<double, double> vatOf(Order order) => {
  for (final MapEntry(key: rate, value: amount) in order.vatIncluded.entries)
    rate: rate == Pricing.vatStandard
        ? amount - order.refund * rate / (1 + rate)
        : amount,
};
