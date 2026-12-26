import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

/// A dish as a square block of its restaurant's colour with a big plate that
/// the edges cut. For the rows on Discover and the popular dishes.
class DishTile extends StatelessWidget {
  const DishTile({
    super.key,
    required this.dish,
    required this.onTap,
    this.width = 172,
    this.showRestaurant = false,
    this.priceText,
  });

  final Dish dish;
  final VoidCallback onTap;
  final double width;
  final bool showRestaurant;

  /// Instead of the plain price.
  final String? priceText;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(dish.restaurantId);
    final soldOut = store.soldOut.contains(dish.id);
    return GTap(
      onTap: onTap,
      focusRadius: GRadius.cardAll,
      builder: (context, pressed) => SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: GRadius.cardAll,
              child: Container(
                width: width,
                height: width * 0.86,
                color: pressedShade(r.color, pressed),
                child: Stack(
                  children: [
                    Positioned(
                      left: width * 0.13,
                      top: width * 0.1,
                      child: Opacity(
                        opacity: soldOut ? 0.45 : 1,
                        child: PlateImage(dish.image, size: width * 0.98),
                      ),
                    ),
                    if (soldOut)
                      Positioned(
                        left: 10,
                        top: 10,
                        child: StatusTag(
                          context.tr('Sold out', 'Ausverkauft'),
                          tone: GTone.strong,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              dish.name.of(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GText.bodyStrong.copyWith(height: 1.25),
            ),
            if (showRestaurant)
              Text(
                r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GText.small.secondary(context),
              ),
            const SizedBox(height: 2),
            Text(
              priceText ?? chf(store.priceOf(dish)),
              style: GText.number.copyWith(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row that scrolls sideways and starts at the side margin.
class SideScroll extends StatelessWidget {
  const SideScroll({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: GSpace.page,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) SizedBox(width: gap),
          child,
        ],
      ],
    ),
  );
}
