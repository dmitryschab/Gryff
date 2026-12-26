import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../address/address_sheet.dart';
import '../common/dish_tile.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../common/restaurant_card.dart';
import 'partner_stage.dart';
import 'picks.dart';

/// The first tab: where to, what kind, and who is good at it.
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({
    super.key,
    required this.onSearch,
    required this.onCategory,
    required this.bottomInset,
  });

  final VoidCallback onSearch;
  final ValueChanged<String> onCategory;

  /// Room for the bars that float over the end of the list.
  final double bottomInset;

  static const _partner = 'kiatoria';

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final cheap = allInUnder(store, 20);
    final green = vegetarian(store);
    final partner = store.restaurants
        .where((r) => r.id == _partner)
        .firstOrNull;
    final loved = store.restaurants
        .where((r) => store.favourites.contains(r.id))
        .toList();
    final others = store.restaurants.where((r) => r.id != _partner).toList()
      ..sort((a, b) {
        if (store.isOpen(a.id) != store.isOpen(b.id)) {
          return store.isOpen(a.id) ? -1 : 1;
        }
        return b.rating.compareTo(a.rating);
      });

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverList.list(
            children: [
              const _AddressLine(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: GField(
                  hint: context.tr(
                    'Restaurant or dish',
                    'Restaurant oder Gericht',
                  ),
                  icon: Icons.search_rounded,
                  readOnly: true,
                  onTap: onSearch,
                ),
              ),
              _Categories(onCategory: onCategory),
              if (partner != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: PartnerStage(
                    restaurant: partner,
                    onTap: () => openRestaurant(context, partner),
                  ),
                ),
              if (loved.isNotEmpty) ...[
                SectionHeader(
                  context.tr('Your favourites', 'Deine Favoriten'),
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
                ),
                SideScroll(
                  children: [
                    for (final r in loved)
                      RestaurantCard(
                        restaurant: r,
                        width: 264,
                        onTap: () => openRestaurant(context, r),
                      ),
                  ],
                ),
              ],
              SectionHeader(
                context.tr('Quick to your door', 'Schnell bei dir'),
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
              ),
              SideScroll(
                children: [
                  for (final r in quickest(store).take(6))
                    RestaurantCard(
                      restaurant: r,
                      width: 264,
                      onTap: () => openRestaurant(context, r),
                    ),
                ],
              ),
              if (cheap.isNotEmpty) ...[
                SectionHeader(
                  context.tr(
                    'Orders under CHF\u00A020',
                    'Bestellen für unter CHF\u00A020',
                  ),
                  subtitle: context.tr(
                    'With delivery and all fees',
                    'Mit Lieferung und allen Gebühren',
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
                ),
                SideScroll(
                  children: [
                    for (final (dish, total) in cheap)
                      DishTile(
                        dish: dish,
                        showRestaurant: true,
                        priceText: context.tr(
                          '${chf(total)} in total',
                          'Total ${chf(total)}',
                        ),
                        onTap: () => openRestaurant(
                          context,
                          store.restaurant(dish.restaurantId),
                          dish: dish,
                        ),
                      ),
                  ],
                ),
              ],
              if (green.isNotEmpty) ...[
                SectionHeader(
                  context.tr('Vegetarian', 'Vegetarisch'),
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
                ),
                SideScroll(
                  children: [
                    for (final dish in green)
                      DishTile(
                        dish: dish,
                        showRestaurant: true,
                        onTap: () => openRestaurant(
                          context,
                          store.restaurant(dish.restaurantId),
                          dish: dish,
                        ),
                      ),
                  ],
                ),
              ],
              SectionHeader(
                context.tr('More in Basel', 'Mehr in Basel'),
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + bottomInset),
          sliver: SliverList.separated(
            itemCount: others.length,
            separatorBuilder: (_, _) => const SizedBox(height: 28),
            itemBuilder: (context, i) => RestaurantCard(
              restaurant: others[i],
              layout: i.isEven ? PlateLayout.row : PlateLayout.scattered,
              onTap: () => openRestaurant(context, others[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// The address is the headline: everything below depends on it.
class _AddressLine extends StatelessWidget {
  const _AddressLine();

  @override
  Widget build(BuildContext context) {
    final place = GryffScope.of(context).address;
    final label = place.label?.of(context);
    return GTap(
      onTap: () => chooseAddress(context),
      label: context.tr(
        'Deliver to ${place.line}. Change address',
        'Liefern an ${place.line}. Adresse ändern',
      ),
      builder: (context, pressed) => Opacity(
        opacity: pressed ? 0.6 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label ?? context.tr('Deliver to', 'Liefern an'),
                style: GText.small.secondary(context),
              ),
              Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        streetOf(place),
                        maxLines: 1,
                        style: GText.title,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.onCategory});

  final ValueChanged<String> onCategory;

  @override
  Widget build(BuildContext context) {
    return SideScroll(
      gap: 8,
      children: [
        for (final (id, dish, _) in categoryPlates(GryffScope.of(context)))
          GTap(
            onTap: () => onCategory(id),
            builder: (context, pressed) => SizedBox(
              width: 84,
              child: Column(
                children: [
                  AnimatedScale(
                    scale: pressed ? 0.94 : 1,
                    duration: const Duration(milliseconds: 90),
                    child: PlateImage(dish.image, size: 80),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      categories[id]!.of(context),
                      maxLines: 1,
                      style: GText.label,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
