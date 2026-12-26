import '../../../core/models.dart';
import '../../../core/store.dart';
import '../common/labels.dart';

/// What Discover shows, worked out from the catalog. No paid places.

/// One plate per food category. Every restaurant that can lend its picture
/// does so once before a second one is taken.
List<(String, Dish, Restaurant)> categoryPlates(GryffStore store) {
  final used = <String>{};
  final result = <(String, Dish, Restaurant)>[];
  for (final id in categories.keys) {
    final there = store.restaurants.where((r) => r.categories.contains(id));
    final best = [...there.where((r) => r.categories.first == id), ...there];
    final dish = best
        .expand((r) => [...r.dishes.where((d) => d.popular), ...r.dishes])
        .where((d) => d.image != null && !used.contains(d.id))
        .firstOrNull;
    if (dish == null) continue;
    used.add(dish.id);
    result.add((id, dish, store.restaurant(dish.restaurantId)));
  }
  return result;
}

List<Restaurant> quickest(GryffStore store) =>
    store.restaurants.where((r) => store.isOpen(r.id)).toList()..sort(
      (a, b) => store.quote(a).minutes.compareTo(store.quote(b).minutes),
    );

Iterable<Dish> _pictured(GryffStore store) => store.restaurants
    .where((r) => store.isOpen(r.id))
    .expand((r) => r.menu)
    .where((s) => s.id != 'drinks')
    .expand((s) => s.dishes)
    .where(
      (d) => d.image != null && d.alcohol == 0 && !store.soldOut.contains(d.id),
    );

/// Takes at most [perRestaurant] of each, so that nobody fills the row.
List<T> _mixed<T>(
  Iterable<T> all,
  String Function(T) owner,
  int perRestaurant,
) {
  final count = <String, int>{};
  return [
    for (final item in all)
      if ((count[owner(item)] = (count[owner(item)] ?? 0) + 1) <= perRestaurant)
        item,
  ];
}

/// Dishes that cost less than [limit] with delivery and every fee.
List<(Dish, double)> allInUnder(GryffStore store, double limit) {
  final all = [
    for (final d in _pictured(store))
      (
        d,
        store
            .quote(store.restaurant(d.restaurantId), subtotal: store.priceOf(d))
            .total,
      ),
  ]..removeWhere((e) => e.$2 >= limit);
  all.sort((a, b) => b.$2.compareTo(a.$2));
  return _mixed(all, (e) => e.$1.restaurantId, 2).take(10).toList();
}

List<Dish> vegetarian(GryffStore store) {
  final all =
      _pictured(store).where((d) => d.tags.contains('vegetarian')).toList()
        ..sort((a, b) => (b.popular ? 1 : 0) - (a.popular ? 1 : 0));
  return _mixed(all, (d) => d.restaurantId, 1).take(10).toList();
}
