import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/nav.dart';

/// Number of dishes and sum, floating over the menu. Leads to the basket.
class BasketBar extends StatelessWidget {
  const BasketBar({super.key, this.showRestaurant = false});

  /// Names the restaurant instead of the action, for screens that are not
  /// about one restaurant.
  final bool showRestaurant;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.basketRestaurantId;
    if (id == null) return const SizedBox.shrink();
    final count = store.basketCount;
    final sum = chf(store.basketSubtotal);
    final name = store.restaurant(id).name;
    return GTap(
      onTap: () => openBasket(context),
      shrink: true,
      label: context.tr(
        'Basket, $count from $name, $sum',
        'Warenkorb, $count von $name, $sum',
      ),
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.fromLTRB(12, 8, 18, 8),
        decoration: BoxDecoration(
          color: pressedShade(GColors.cobalt, pressed),
          borderRadius: GRadius.cardAll,
          boxShadow: GShadow.float,
        ),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: GColors.paper,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$count',
                textScaler: TextScaler.noScaling,
                style: GText.number.copyWith(
                  color: GColors.cobalt,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: GSpace.m),
            Expanded(
              child: showRestaurant
                  ? Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GText.subheading.onInk,
                    )
                  : FitWords(
                      child: Text(
                        context.tr('Basket', 'Warenkorb'),
                        style: GText.subheading.onInk,
                      ),
                    ),
            ),
            const SizedBox(width: GSpace.s),
            Text(sum, style: GText.number.onInk),
          ],
        ),
      ),
    );
  }
}
