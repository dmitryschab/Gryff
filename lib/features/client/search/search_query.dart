import 'package:flutter/foundation.dart';

import '../../../core/models.dart';
import '../../../core/store.dart';
import '../common/labels.dart';

/// What the customer is looking for. Lives as long as the app is open, so the
/// search is still there after a look at a restaurant.
class SearchQuery extends ChangeNotifier {
  String text = '';
  String? category;
  bool quick = false;
  bool vegetarian = false;
  bool vegan = false;
  bool openNow = false;

  bool get isEmpty => text.trim().isEmpty && category == null && !filtered;
  bool get filtered => quick || vegetarian || vegan || openNow;

  void change(VoidCallback edit) {
    edit();
    notifyListeners();
  }

  void clear() => change(() {
    text = '';
    category = null;
    quick = vegetarian = vegan = openNow = false;
  });

  /// Restaurants and dishes that match, the best ones first.
  ({List<Restaurant> restaurants, List<Dish> dishes}) run(GryffStore store) {
    final words = fold(text).split(' ').where((w) => w.isNotEmpty).toList();
    bool matches(String haystack) => words.every(haystack.contains);
    bool tagged(Dish d) =>
        (!vegetarian || d.tags.contains('vegetarian')) &&
        (!vegan || d.tags.contains('vegan'));

    final near = store.restaurants
        .where(
          (r) =>
              (category == null || r.categories.contains(category)) &&
              (!openNow || store.isOpen(r.id)) &&
              (!quick || store.quote(r).range.$2 <= 30),
        )
        .toList();

    final found = near.where((r) {
      // A place with a single green side dish is no place for vegetarians.
      if ((vegetarian || vegan) && r.dishes.where(tagged).length < 3) {
        return false;
      }
      if (words.isEmpty) return true;
      return matches(
        fold(
          [
            r.name, r.cuisine.en, r.cuisine.de, r.district, //
            for (final c in r.categories) ...[
              c,
              categories[c]?.en ?? '',
              categories[c]?.de ?? '',
            ],
          ].join(' '),
        ),
      );
    }).toList()..sort((a, b) => b.rating.compareTo(a.rating));

    final dishes = <(int, Dish)>[];
    if (words.isNotEmpty || vegetarian || vegan) {
      for (final d in near.expand((r) => r.dishes)) {
        if (!tagged(d)) continue;
        // The id knows everyday words such as "doener" for "Kebab in bread".
        final name = fold('${d.name.en} ${d.name.de} ${d.id}');
        final all = '$name ${fold('${d.desc.en} ${d.desc.de}')}';
        if (!matches(all)) continue;
        final rank =
            (matches(name) ? 0 : 4) +
            (d.image != null ? 0 : 1) +
            (store.soldOut.contains(d.id) ? 8 : 0) +
            (d.popular ? 0 : 1);
        dishes.add((rank, d));
      }
      dishes.sort((a, b) => a.$1.compareTo(b.$1));
    }
    return (
      restaurants: found,
      dishes: [for (final (_, d) in dishes.take(30)) d],
    );
  }

  /// "Rösti" is found with "rosti" and "roesti".
  static String fold(String s) {
    final out = StringBuffer();
    for (final c in s.toLowerCase().split('')) {
      out.write(switch (c) {
        'ä' || 'à' || 'â' => 'a',
        'ö' || 'ô' => 'o',
        'ü' || 'û' => 'u',
        'é' || 'è' || 'ê' => 'e',
        'ç' => 'c',
        'ñ' => 'n',
        _ => c,
      });
    }
    return out
        .toString()
        .replaceAll('oe', 'o')
        .replaceAll('ae', 'a')
        .replaceAll('ue', 'u');
  }
}
